import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../cloud/auth.dart';
import '../logic/language.dart';
import '../state/cloud.dart';
import '../widgets/motion.dart';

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
      _message = tr(
        'Sign-in did not work. Try again.',
        'সাইন ইন হয়নি। আবার চেষ্টা করুন।',
      );
    }
    if (mounted) setState(() => _busy = false);
  }

  void _submit() => _run(() async {
    final cloud = ref.read(cloudProvider.notifier);
    final email = _email.text.trim();
    if (!email.contains('@')) {
      throw CloudException(
        tr('Check the email address.', 'ইমেইল ঠিকানাটি দেখে নিন।'),
      );
    }
    if (_newAccount) {
      if (_password.text.length < 8) {
        throw CloudException(
          tr(
            'Use a password with 8 characters or more.',
            'কমপক্ষে ৮ অক্ষরের পাসওয়ার্ড দিন।',
          ),
        );
      }
      await cloud.signUp(email, _password.text);
    } else {
      if (_password.text.isEmpty) {
        throw CloudException(tr('Enter your password.', 'পাসওয়ার্ড লিখুন।'));
      }
      await cloud.signIn(email, _password.text);
    }
    return true;
  });

  void _forgot() => _run(() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      throw CloudException(
        tr('Enter your email above first.', 'আগে ওপরে আপনার ইমেইল লিখুন।'),
      );
    }
    await ref.read(cloudProvider.notifier).sendPasswordReset(email);
    throw CloudException(
      tr(
        'If $email has an account, a link to set a new password is on its way.',
        '$email ঠিকানায় অ্যাকাউন্ট থাকলে নতুন পাসওয়ার্ড দেওয়ার লিংক পাঠানো হয়েছে।',
      ),
    );
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final google = ref.watch(googleProvider).available;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Sign in', 'সাইন ইন'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: AutofillGroup(
            child: SmoothScroll(
              builder: (context, controller) => ListView(
                controller: controller,
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    tr('Keep your entries online', 'এন্ট্রি অনলাইনে রাখুন'),
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(
                      'Sign in to save your entries to your account and see them '
                          'on every phone you use. What is already on this phone goes '
                          'into the account.',
                      'সাইন ইন করলে এন্ট্রি আপনার অ্যাকাউন্টে সেভ হবে এবং সব ফোনে দেখা যাবে। এই ফোনে যা আছে তাও অ্যাকাউন্টে যোগ হবে।',
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (google) ...[
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _run(
                                ref
                                    .read(cloudProvider.notifier)
                                    .signInWithGoogle,
                              ),
                        child: Text(
                          tr(
                            'Continue with Google',
                            'Google দিয়ে চালিয়ে যান',
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: Text(
                          tr(
                            'or use an email and password',
                            'অথবা ইমেইল ও পাসওয়ার্ড দিন',
                          ),
                        ),
                      ),
                    ),
                  ],
                  TextField(
                    key: const Key('email'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: tr('Email', 'ইমেইল'),
                    ),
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
                      labelText: tr('Password', 'পাসওয়ার্ড'),
                      suffixIcon: IconButton(
                        tooltip: _showPassword
                            ? tr('Hide password', 'পাসওয়ার্ড লুকান')
                            : tr('Show password', 'পাসওয়ার্ড দেখান'),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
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
                          : Text(
                              _newAccount
                                  ? tr('Create account', 'অ্যাকাউন্ট খুলুন')
                                  : tr('Sign in', 'সাইন ইন'),
                            ),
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
                          ? tr(
                              'I already have an account',
                              'আমার অ্যাকাউন্ট আছে',
                            )
                          : tr('Create a new account', 'নতুন অ্যাকাউন্ট খুলুন'),
                    ),
                  ),
                  if (!_newAccount)
                    TextButton(
                      onPressed: _busy ? null : _forgot,
                      child: Text(
                        tr('Forgot password', 'পাসওয়ার্ড ভুলে গেছি'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
