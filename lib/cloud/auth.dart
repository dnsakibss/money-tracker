import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';

/// A problem that is explained to the user as it is.
class CloudException implements Exception {
  const CloudException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The sign-in is no longer valid, for example after a password change.
class SignInExpired extends CloudException {
  const SignInExpired() : super('Sign in again to keep syncing.');
}

class NoConnection extends CloudException {
  const NoConnection() : super('No internet connection.');
}

/// Who is signed in. [refreshToken] keeps them signed in on this device.
class Account {
  const Account({
    required this.userId,
    required this.email,
    required this.refreshToken,
  });

  static Account? decode(String? text) {
    if (text == null) return null;
    final json = jsonDecode(text) as Map<String, Object?>;
    return Account(
      userId: json['userId']! as String,
      email: json['email']! as String,
      refreshToken: json['refreshToken']! as String,
    );
  }

  final String userId;
  final String email;
  final String refreshToken;

  String encode() => jsonEncode({
    'userId': userId,
    'email': email,
    'refreshToken': refreshToken,
  });
}

/// Runs a request and turns every kind of lost connection into one error.
Future<http.Response> online(Future<http.Response> Function() send) async {
  try {
    return await send().timeout(const Duration(seconds: 30));
  } on http.ClientException {
    throw const NoConnection();
  } on TimeoutException {
    throw const NoConnection();
  }
}

/// Sign-in through the Firebase Authentication REST API.
class AuthApi {
  AuthApi(this._config, this._client);

  final CloudConfig _config;
  final http.Client _client;

  String? _token;
  String? _tokenOwner;
  DateTime _tokenEnds = DateTime(0);

  Future<Account> signUp(String email, String password) => _signIn('signUp', {
    'email': email,
    'password': password,
    'returnSecureToken': true,
  });

  Future<Account> signIn(String email, String password) => _signIn(
    'signInWithPassword',
    {'email': email, 'password': password, 'returnSecureToken': true},
  );

  /// [idToken] is what Google gives the app after the user picks an account.
  Future<Account> signInWithGoogle(String idToken) => _signIn('signInWithIdp', {
    'postBody': Uri(
      queryParameters: {'id_token': idToken, 'providerId': 'google.com'},
    ).query,
    'requestUri': 'http://localhost',
    'returnSecureToken': true,
  });

  Future<void> sendPasswordReset(String email) => _post(
    _config.account('sendOobCode'),
    {'requestType': 'PASSWORD_RESET', 'email': email},
  );

  Future<void> deleteAccount(Account account) async =>
      _post(_config.account('delete'), {'idToken': await token(account)});

  /// A token for requests in the name of [account]. It lasts an hour.
  Future<String> token(Account account) async {
    if (_tokenOwner == account.userId &&
        _token != null &&
        DateTime.now().isBefore(_tokenEnds)) {
      return _token!;
    }
    final json = await _post(_config.token, {
      'grant_type': 'refresh_token',
      'refresh_token': account.refreshToken,
    });
    return _keep(
      account.userId,
      json['id_token']! as String,
      json['expires_in']! as String,
    );
  }

  /// Makes the next request get a new token.
  void forgetToken() => _token = null;

  Future<Account> _signIn(String method, Map<String, Object?> body) async {
    final json = await _post(_config.account(method), body);
    if (json case {
      'localId': final String userId,
      'idToken': final String token,
      'refreshToken': final String refreshToken,
      'expiresIn': final String expiresIn,
    }) {
      _keep(userId, token, expiresIn);
      return Account(
        userId: userId,
        email: json['email'] as String? ?? '',
        refreshToken: refreshToken,
      );
    }
    throw const CloudException('Sign-in did not work. Try again.');
  }

  String _keep(String userId, String token, String seconds) {
    _token = token;
    _tokenOwner = userId;
    // Renewed five minutes early, so it can't run out during a request.
    _tokenEnds = DateTime.now().add(
      Duration(seconds: (int.tryParse(seconds) ?? 3600) - 300),
    );
    return token;
  }

  Future<Map<String, Object?>> _post(Uri uri, Map<String, Object?> body) async {
    final response = await online(
      () => _client.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ),
    );
    final json = jsonObject(response.bodyBytes);
    if (response.statusCode == 200) return json;
    final error = json['error'];
    final code = error is Map ? '${error['message']}' : '';
    // Some codes come with an explanation, such as "WEAK_PASSWORD : ...".
    throw switch (code.split(' ').first) {
      'EMAIL_EXISTS' => const CloudException(
        'This email already has an account. Sign in instead.',
      ),
      'INVALID_LOGIN_CREDENTIALS' ||
      'EMAIL_NOT_FOUND' ||
      'INVALID_PASSWORD' => const CloudException(
        'The email or password is wrong. If you used Google before, '
        'continue with Google.',
      ),
      'INVALID_EMAIL' ||
      'MISSING_EMAIL' => const CloudException('Check the email address.'),
      'WEAK_PASSWORD' ||
      'PASSWORD_DOES_NOT_MEET_REQUIREMENTS' => const CloudException(
        'Use a longer password, with 8 characters or more.',
      ),
      'TOO_MANY_ATTEMPTS_TRY_LATER' => const CloudException(
        'Too many tries. Wait a few minutes and try again.',
      ),
      'CREDENTIAL_TOO_OLD_LOGIN_AGAIN' => const CloudException(
        'For safety, sign out, sign in again, and then delete the account.',
      ),
      'OPERATION_NOT_ALLOWED' || 'CONFIGURATION_NOT_FOUND' =>
        const CloudException('This way to sign in is not turned on yet.'),
      'TOKEN_EXPIRED' ||
      'INVALID_REFRESH_TOKEN' ||
      'INVALID_ID_TOKEN' ||
      'USER_DISABLED' ||
      'USER_NOT_FOUND' => const SignInExpired(),
      _ => const CloudException('Sign-in did not work. Try again later.'),
    };
  }
}
