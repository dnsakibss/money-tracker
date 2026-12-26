import 'dart:typed_data';

/// Outside a browser there is nothing to do here.
bool get needsHomeScreen => false;

Future<void> keepStorage() async {}

Future<bool?> shareFile(String name, String mimeType, Uint8List bytes) async =>
    null;

String? get themeAtStart => null;

void saveThemeForStart(String theme) {}

void openGoogleSignIn(String clientId) => throw UnsupportedError('Web only');

String? takeGoogleAnswer() => null;

String? get languageAtStart => null;

void saveLanguageForStart(String language) {}
