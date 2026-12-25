import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../cloud/auth.dart';
import '../state/cloud.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  late final _email = TextEditingController(
    text: ref.read(cloudProvider).account?.email,
  );
  final _password = TextEditingController();
  bool _newAccount = false;
  bool _showPassword = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Runs [action] and closes the screen when it returns true.
  Future<void> _run(Future<bool> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final navigator = Navigator.of(context);
    try {
      if (await action()) {
        navigator.pop();
        return;
      }
    } on CloudException catch (e) {
      _message = e.message;
    } catch (_) {
      _message = 'Sign-in did not work. Try again.';
    }
    if (mounted) setState(() => _busy = false);
  }

  void _submit() => _run(() async {
    final cloud = ref.read(cloudProvider.notifier);
    final email = _email.text.trim();
    if (!email.contains('@')) {
      throw const CloudException('Check the email address.');
    }
    if (_newAccount) {
      if (_password.text.length < 8) {
        throw const CloudException('Use a password with 8 characters or more.');
      }
      await cloud.signUp(email, _password.text);
    } else {
      if (_password.text.isEmpty) {
        throw const CloudException('Enter your password.');
      }
      await cloud.signIn(email, _password.text);
    }
    return true;
  });

  void _forgot() => _run(() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      throw const CloudException('Enter your email above first.');
    }
    await ref.read(cloudProvider.notifier).sendPasswordReset(email);
    throw CloudException(
      'If $email has an account, a link to set a new password is on its way.',
    );
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final google = ref.watch(googleProvider).available;
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: AutofillGroup(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Keep your entries online',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sign in to save your entries to your account and see them '
                  'on every phone you use. What is already on this phone goes '
                  'into the account.',
                ),
                const SizedBox(height: 24),
                if (google) ...[
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              ref.read(cloudProvider.notifier).signInWithGoogle,
                            ),
                      child: const Text('Continue with Google'),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: Text('or use an email and password')),
                  ),
                ],
                TextField(
                  key: const Key('email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('password'),
                  controller: _password,
                  obscureText: !_showPassword,
                  autofillHints: [
                    _newAccount
                        ? AutofillHints.newPassword
                        : AutofillHints.password,
                  ],
                  decoration: InputDecoration(
                    labelText: 'Password',
                    suffixIcon: IconButton(
                      tooltip: _showPassword
                          ? 'Hide password'
                          : 'Show password',
                      icon: Icon(
                        _showPassword ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () =>
                          setState(() => _showPassword = !_showPassword),
                    ),
                  ),
                  onSubmitted: (_) => _submit(),
                ),
                if (_message case final message?)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(liveRegion: true, child: Text(message)),
                  ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_newAccount ? 'Create account' : 'Sign in'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() {
                    _newAccount = !_newAccount;
                    _message = null;
                  }),
                  child: Text(
                    _newAccount
                        ? 'I already have an account'
                        : 'Create a new account',
                  ),
                ),
                if (!_newAccount)
                  TextButton(
                    onPressed: _busy ? null : _forgot,
                    child: const Text('Forgot password'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
