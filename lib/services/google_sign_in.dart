import 'package:flutter/foundation.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

import '../cloud/auth.dart';
import '../logic/language.dart';
import 'browser.dart';

/// Asks Google who the user is.
class GoogleAccounts {
  Future<void>? _ready;

  /// Not set up for the iPhone app from the App Store, which doesn't exist yet.
  bool get available =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  /// Returns a token that proves who the user is, or null when they cancel.
  ///
  /// In a browser this leaves the page for Google and never returns. When
  /// Google sends the user back, [answer] has the token.
  Future<String?> ask(String clientId) async {
    if (kIsWeb) {
      openGoogleSignIn(clientId);
      return null;
    }
    final google = GoogleSignInPlatform.instance;
    await (_ready ??= google.init(InitParameters(serverClientId: clientId)));
    try {
      final result = await google.authenticate(const AuthenticateParameters());
      return result.authenticationTokens.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw CloudException(
        tr(
          'Google sign-in did not work. Try again.',
          'Google দিয়ে সাইন ইন হয়নি। আবার চেষ্টা করুন।',
        ),
      );
    }
  }

  /// The token Google sent back to the page, once.
  String? answer() => takeGoogleAnswer();

  /// Lets the user pick another Google account next time.
  Future<void> forget() async {
    if (!kIsWeb && _ready != null) {
      await GoogleSignInPlatform.instance.signOut(const SignOutParams());
    }
  }
}
