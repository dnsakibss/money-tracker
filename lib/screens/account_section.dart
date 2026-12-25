import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../cloud/auth.dart';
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
        const SectionTitle('Account'),
        if (account == null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              cloud.problem ??
                  'Sign in to keep your entries online and see them on all '
                      'your phones.',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: openSignIn,
            icon: const Icon(Icons.cloud_outlined),
            label: const Text('Sign in'),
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
                  ? 'Syncing'
                  : cloud.problem ??
                        (cloud.syncedAt == null
                            ? 'Signed in'
                            : 'Synced at ${TimeOfDay.fromDateTime(cloud.syncedAt!).format(context)}'),
            ),
            trailing: cloud.expired
                ? TextButton(
                    onPressed: openSignIn,
                    child: const Text('Sign in'),
                  )
                : IconButton(
                    tooltip: 'Sync now',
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
                child: const Text('Sign out'),
              ),
              TextButton(
                onPressed: () => _deleteAccount(context, ref),
                child: const Text('Delete account'),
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
      title: 'Sign out?',
      body:
          'Your entries stay in your account and are removed from this phone. '
          'Sign in again to get them back.',
      action: 'Sign out',
    );
    if (!sure) return;
    try {
      await cloud.signOut();
    } on CloudException catch (e) {
      if (!context.mounted) return;
      final lose = await _confirm(
        context,
        title: 'Not everything is online',
        body:
            '${e.message}\n\nIf you sign out now, changes that are not online '
            'yet are lost.',
        action: 'Sign out anyway',
      );
      if (!lose) return;
      await cloud.signOut(loseChanges: true);
    }
    _say(messenger, 'Signed out');
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final cloud = ref.read(cloudProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final sure = await _confirm(
      context,
      title: 'Delete your account?',
      body:
          'This deletes the account and everything saved online. It cannot be '
          'undone. The entries on this phone stay.',
      action: 'Delete account',
    );
    if (!sure) return;
    try {
      await cloud.deleteAccount();
      _say(messenger, 'Account deleted');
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
              child: const Text('Cancel'),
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
