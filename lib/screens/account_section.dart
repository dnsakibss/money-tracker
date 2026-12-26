import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../cloud/auth.dart';
import '../logic/language.dart';
import '../state/cloud.dart';
import '../widgets/common.dart';
import 'sign_in_screen.dart';

/// Sign-in and sync state, shown in Settings. Empty until Firebase is set up.
class AccountSection extends ConsumerWidget {
  const AccountSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(cloudConfigProvider) == null) return const SizedBox.shrink();
    final cloud = ref.watch(cloudProvider);
    final account = cloud.account;

    void openSignIn() => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const SignInScreen()),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(tr('Account', 'অ্যাকাউন্ট')),
        if (account == null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              cloud.problem ??
                  tr(
                    'Sign in to keep your entries online and see them on all '
                        'your phones.',
                    'এন্ট্রি অনলাইনে রাখতে ও সব ফোনে দেখতে সাইন ইন করুন।',
                  ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: openSignIn,
            icon: const Icon(Icons.cloud_outlined),
            label: Text(tr('Sign in', 'সাইন ইন')),
          ),
        ] else ...[
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Icon(
              cloud.problem == null
                  ? Icons.cloud_done_outlined
                  : Icons.cloud_off_outlined,
            ),
            title: Text(account.email),
            subtitle: Text(
              cloud.syncing
                  ? tr('Syncing', 'সিঙ্ক হচ্ছে')
                  : cloud.problem ??
                        (cloud.syncedAt == null
                            ? tr('Signed in', 'সাইন ইন করা আছে')
                            : tr(
                                'Synced at ${TimeOfDay.fromDateTime(cloud.syncedAt!).format(context)}',
                                'সিঙ্ক হয়েছে ${TimeOfDay.fromDateTime(cloud.syncedAt!).format(context)}',
                              )),
            ),
            trailing: cloud.expired
                ? TextButton(
                    onPressed: openSignIn,
                    child: Text(tr('Sign in', 'সাইন ইন')),
                  )
                : IconButton(
                    tooltip: tr('Sync now', 'এখনই সিঙ্ক করুন'),
                    icon: const Icon(Icons.sync),
                    onPressed: cloud.syncing
                        ? null
                        : ref.read(cloudProvider.notifier).sync,
                  ),
          ),
          Wrap(
            children: [
              TextButton(
                onPressed: () => _signOut(context, ref),
                child: Text(tr('Sign out', 'সাইন আউট')),
              ),
              TextButton(
                onPressed: () => _deleteAccount(context, ref),
                child: Text(tr('Delete account', 'অ্যাকাউন্ট মুছুন')),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final cloud = ref.read(cloudProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final sure = await _confirm(
      context,
      title: tr('Sign out?', 'সাইন আউট করবেন?'),
      body: tr(
        'Your entries stay in your account and are removed from this phone. '
            'Sign in again to get them back.',
        'এন্ট্রি আপনার অ্যাকাউন্টে থাকবে, এই ফোন থেকে সরে যাবে। ফিরে পেতে আবার সাইন ইন করুন।',
      ),
      action: tr('Sign out', 'সাইন আউট'),
    );
    if (!sure) return;
    try {
      await cloud.signOut();
    } on CloudException catch (e) {
      if (!context.mounted) return;
      final lose = await _confirm(
        context,
        title: tr('Not everything is online', 'সবকিছু এখনো অনলাইনে যায়নি'),
        body: tr(
          '${e.message}\n\nIf you sign out now, changes that are not online '
              'yet are lost.',
          '${e.message}\n\nএখন সাইন আউট করলে যেসব পরিবর্তন অনলাইনে যায়নি সেগুলো হারিয়ে যাবে।',
        ),
        action: tr('Sign out anyway', 'তবুও সাইন আউট'),
      );
      if (!lose) return;
      await cloud.signOut(loseChanges: true);
    }
    _say(messenger, tr('Signed out', 'সাইন আউট হয়েছে'));
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final cloud = ref.read(cloudProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final sure = await _confirm(
      context,
      title: tr('Delete your account?', 'অ্যাকাউন্ট মুছে ফেলবেন?'),
      body: tr(
        'This deletes the account and everything saved online. It cannot be '
            'undone. The entries on this phone stay.',
        'এতে অ্যাকাউন্ট ও অনলাইনে সেভ করা সবকিছু মুছে যাবে। এটি আর ফেরানো যাবে না। এই ফোনের এন্ট্রি থাকবে।',
      ),
      action: tr('Delete account', 'অ্যাকাউন্ট মুছুন'),
    );
    if (!sure) return;
    try {
      await cloud.deleteAccount();
      _say(messenger, tr('Account deleted', 'অ্যাকাউন্ট মুছে ফেলা হয়েছে'));
    } on CloudException catch (e) {
      _say(messenger, e.message);
    }
  }

  static void _say(ScaffoldMessengerState messenger, String text) => messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));

  static Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr('Cancel', 'বাতিল')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}
