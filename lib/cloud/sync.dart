import '../data/database.dart';
import '../logic/language.dart';
import 'auth.dart';
import 'store.dart';

/// Keeps the entries on this phone and the online copy the same.
///
/// The phone's own database stays the one the app reads and writes, so the app
/// works without internet. A sync first takes over what other phones changed,
/// then uploads what this phone changed. For each record the newest change wins.
class Sync {
  Sync(this._db, this._store);

  static const _cursorKey = 'sync_cursor';
  static const _batchSize = 200;

  final AppDatabase _db;
  final CloudStore _store;

  Future<void> run(Account account) async {
    // Another phone can upload between the two steps. The server then refuses
    // the older change, and a second round takes over the newer one.
    for (var round = 0; round < 4; round++) {
      await _download(account);
      try {
        await _upload(account);
        return;
      } on NewerOnline {
        continue;
      }
    }
    throw CloudException(
      tr(
        'Some changes could not be saved online. Try again later.',
        'কিছু পরিবর্তন অনলাইনে সেভ হয়নি। পরে আবার চেষ্টা করুন।',
      ),
    );
  }

  /// Makes the next sync start from the beginning and upload everything.
  static Future<void> startOver(AppDatabase db) => db.transaction(() async {
    await db.removeSetting(_cursorKey);
    await db.markAllPending();
  });

  Future<void> _download(Account account) async {
    final saved = await _db.getSetting(_cursorKey);
    var cursor = saved;
    while (true) {
      final page = await _store.changes(account, cursor);
      cursor = page.cursor;
      await _db.transaction(() async {
        await _db.applyRemote(page.records, first: saved == null);
        if (!page.more && cursor != null && cursor != saved) {
          await _db.setSetting(_cursorKey, cursor);
        }
      });
      if (!page.more) return;
    }
  }

  Future<void> _upload(Account account) async {
    while (true) {
      final changes = await _db.pendingChanges(_batchSize);
      if (changes.isEmpty) return;
      await _store.upload(account, changes);
      await _db.markUploaded(changes);
    }
  }
}
