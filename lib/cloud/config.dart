import 'dart:convert';

/// Where accounts and entries are stored: a Firebase project.
///
/// These values are not secrets. Every copy of the app contains them, and
/// firestore.rules is what keeps each account's entries private.
class CloudConfig {
  const CloudConfig({
    required this.projectId,
    required this.apiKey,
    required this.googleClientId,
    this.emulatorHost = '',
  });

  /// The settings of this app. Without a project it is null, and the app works
  /// without accounts.
  static const CloudConfig? app = _projectId == ''
      ? null
      : CloudConfig(
          projectId: _projectId,
          apiKey: _apiKey,
          googleClientId: _googleClientId,
          emulatorHost: String.fromEnvironment('FIREBASE_EMULATOR'),
        );

  static const _projectId = String.fromEnvironment(
    'FIREBASE_PROJECT',
    defaultValue: 'money-tracker-a6d01',
  );
  static const _apiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: 'AIzaSyCHVHCnBQzUu2MHD1me38iliAYO7A33ex4',
  );

  /// The "Web client" that Firebase creates when Google sign-in is turned on.
  static const _googleClientId = String.fromEnvironment(
    'FIREBASE_GOOGLE_CLIENT_ID',
    defaultValue: '222052232584-pul1joj2v99f95a6lsds1gu4e5blkcqh.apps.googleusercontent.com',
  );

  final String projectId;
  final String apiKey;
  final String googleClientId;

  /// Host of a local Firebase emulator, for tests. Empty means the real one.
  final String emulatorHost;

  Uri account(String method) => _auth('identitytoolkit', 'accounts:$method');
  Uri get token => _auth('securetoken', 'token');

  Uri _auth(String api, String path) => Uri.parse(
    '${emulatorHost.isEmpty ? 'https:/' : 'http://$emulatorHost:9099'}'
    '/$api.googleapis.com/v1/$path?key=$apiKey',
  );

  String get _documentsPath =>
      'projects/$projectId/databases/(default)/documents';

  Uri firestore(String path) => Uri.parse(
    '${emulatorHost.isEmpty ? 'https://firestore.googleapis.com' : 'http://$emulatorHost:8080'}'
    '/v1/$_documentsPath$path',
  );

  String recordName(String userId, String id) =>
      '$_documentsPath/users/$userId/records/$id';
}

/// Decodes an answer that should be a JSON object, or an empty one.
Map<String, Object?> jsonObject(List<int> bytes) {
  try {
    final json = jsonDecode(utf8.decode(bytes));
    return json is Map<String, Object?> ? json : const {};
  } on FormatException {
    return const {};
  }
}
