import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../cloud/auth.dart';
import '../cloud/config.dart';
import '../cloud/store.dart';
import '../cloud/sync.dart';
import '../data/database.dart';
import '../logic/language.dart';
import '../services/google_sign_in.dart';
import 'providers.dart';

/// Null when the app has no Firebase project. Accounts are then hidden.
final cloudConfigProvider = Provider<CloudConfig?>((ref) => CloudConfig.app);

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final googleProvider = Provider<GoogleAccounts>((ref) => GoogleAccounts());

final cloudProvider = NotifierProvider<Cloud, CloudState>(Cloud.new);

class CloudState {
  const CloudState({
    this.account,
    this.syncing = false,
    this.expired = false,
    this.problem,
    this.syncedAt,
  });

  final Account? account;
  final bool syncing;

  /// The user has to sign in again. Their entries are still here.
  final bool expired;

  /// Why the last sync did not finish.
  final String? problem;
  final DateTime? syncedAt;
}

/// The signed-in account, and when to sync it.
class Cloud extends Notifier<CloudState> {
  late AppDatabase _db;
  late AuthApi _auth;
  late CloudStore _store;

  Timer? _soon;
  Future<void>? _running;

  @override
  CloudState build() {
    final config = ref.watch(cloudConfigProvider);
    if (config == null) return const CloudState();
    final client = ref.watch(httpClientProvider);
    _db = ref.watch(databaseProvider);
    _auth = AuthApi(config, client);
    _store = FirestoreStore(config, _auth, client);

    // Upload shortly after a change, so that several go together.
    final changes = _db.watchPendingCount().listen((count) {
      if (count > 0) _syncIn(const Duration(seconds: 2));
    });
    // Fetch what other phones changed while this one stays open.
    final regular = Timer.periodic(const Duration(minutes: 5), (_) => sync());
    ref.onDispose(() {
      changes.cancel();
      regular.cancel();
      _soon?.cancel();
    });
    unawaited(_start());
    return const CloudState();
  }

  Future<void> _start() async {
    final account = Account.decode(await _db.getSetting(accountKey));
    if (!ref.mounted) return;
    if (account != null) state = CloudState(account: account);
    try {
      final token = ref.read(googleProvider).answer();
      if (token != null) {
        await _finishSignIn(() => _auth.signInWithGoogle(token));
        return;
      }
    } on CloudException catch (e) {
      if (ref.mounted) {
        state = CloudState(account: state.account, problem: e.message);
      }
      return;
    }
    await sync();
  }

  Future<void> signUp(String email, String password) =>
      _finishSignIn(() => _auth.signUp(email, password));

  Future<void> signIn(String email, String password) =>
      _finishSignIn(() => _auth.signIn(email, password));

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordReset(email);

  /// Returns false when the user cancels, or when the page is about to change.
  Future<bool> signInWithGoogle() async {
    final config = ref.read(cloudConfigProvider)!;
    final token = await ref.read(googleProvider).ask(config.googleClientId);
    if (token == null) return false;
    await _finishSignIn(() => _auth.signInWithGoogle(token));
    return true;
  }

  Future<void> _finishSignIn(Future<Account> Function() signIn) async {
    final account = await signIn();
    final before = state.account;
    if (before != null && before.userId != account.userId) {
      // Two people's entries must never be mixed.
      throw CloudException(
        tr(
          'The entries on this phone belong to ${before.email}. '
              'Sign in with that account, or sign out of it first.',
          'এই ফোনের এন্ট্রি ${before.email} অ্যাকাউন্টের। সেই অ্যাকাউন্ট দিয়ে সাইন ইন করুন, অথবা আগে সেটি থেকে সাইন আউট করুন।',
        ),
      );
    }
    // Entries made before the first sign-in go into the account.
    if (before == null) await Sync.startOver(_db);
    await _db.setSetting(accountKey, account.encode());
    await _db.setSetting(manualSeenKey, 'yes');
    if (!ref.mounted) return;
    state = CloudState(account: account);
    unawaited(sync());
  }

  void _syncIn(Duration delay) {
    _soon?.cancel();
    _soon = Timer(delay, sync);
  }

  /// Syncs now, if someone is signed in. Problems end up in the state.
  Future<void> sync() async {
    if (ref.read(cloudConfigProvider) == null) return;
    // A change made during a sync triggers another one through _syncIn.
    if (_running != null) return _running;
    final account = state.account;
    if (account == null || state.expired) return;
    state = CloudState(
      account: account,
      syncing: true,
      syncedAt: state.syncedAt,
    );
    final running = _running = _sync(account);
    await running;
  }

  Future<void> _sync(Account account) async {
    String? problem;
    var expired = false;
    try {
      await Sync(_db, _store).run(account);
    } on SignInExpired catch (e) {
      expired = true;
      problem = e.message;
    } on CloudException catch (e) {
      problem = e.message;
    } catch (_) {
      problem = tr(
        'Syncing stopped. Try again later.',
        'সিঙ্ক থেমে গেছে। পরে আবার চেষ্টা করুন।',
      );
    }
    _running = null;
    if (!ref.mounted) return;
    state = CloudState(
      account: account,
      expired: expired,
      problem: problem,
      syncedAt: problem == null ? DateTime.now() : state.syncedAt,
    );
  }

  /// Signs out and removes the entries from this phone. They stay online.
  ///
  /// Refuses while something isn't online yet, unless [loseChanges] is set.
  Future<void> signOut({bool loseChanges = false}) async {
    final account = state.account;
    if (account == null) return;
    await _running;
    if (!loseChanges) {
      await sync();
      if (state.problem case final problem?) throw CloudException(problem);
    }
    await _forget(clear: true);
  }

  /// Deletes the account and its online copy. The entries stay on this phone.
  Future<void> deleteAccount() async {
    final account = state.account;
    if (account == null) return;
    await _running;
    // The account goes first, because Firebase may refuse this step. The token
    // from before still allows the second step.
    await _auth.deleteAccount(account);
    try {
      await _store.deleteAll(account);
    } on CloudException {
      throw CloudException(
        tr(
          'The account is deleted, but some entries could not be removed from '
              'the server. Nobody can open them any more.',
          'অ্যাকাউন্ট মুছে গেছে, তবে সার্ভার থেকে কিছু এন্ট্রি সরানো যায়নি। সেগুলো আর কেউ খুলতে পারবে না।',
        ),
      );
    } finally {
      await _forget(clear: false);
    }
  }

  Future<void> _forget({required bool clear}) async {
    _soon?.cancel();
    await _db.transaction(() async {
      await _db.removeSetting(accountKey);
      await Sync.startOver(_db);
      if (clear) await _db.clearForSignOut();
    });
    _auth.forgetToken();
    await ref.read(googleProvider).forget();
    if (ref.mounted) state = const CloudState();
  }
}
