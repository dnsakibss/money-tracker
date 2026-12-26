import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../cloud/auth.dart';
import '../cloud/config.dart';
import '../data/database.dart' show newUid;
import '../logic/language.dart';

bool get _isIos {
  final nav = web.window.navigator;
  return RegExp('iPhone|iPad|iPod').hasMatch(nav.userAgent) ||
      // iPads call themselves Macs, but Macs have no touch screen.
      (nav.userAgent.contains('Macintosh') && nav.maxTouchPoints > 1);
}

/// Whether the app is open in a tab on an iPhone or iPad. The Home Screen app
/// has its own storage, and Safari may clear what a tab has stored.
bool get needsHomeScreen =>
    _isIos && !web.window.matchMedia('(display-mode: standalone)').matches;

/// Asks the browser not to clear the entries when the phone is short of space.
Future<void> keepStorage() async {
  try {
    await web.window.navigator.storage.persist().toDart;
  } catch (_) {
    // Older browsers can't promise this. Backups cover it.
  }
}

/// On an iPhone or iPad, offers the file on the share sheet, which has "Save to
/// Files". Returns false when the user cancels, and null when the browser
/// can't share the file, so that it can be downloaded instead.
Future<bool?> shareFile(String name, String mimeType, Uint8List bytes) async {
  final nav = web.window.navigator;
  if (!_isIos || !(nav as JSObject).has('canShare')) return null;
  final file = web.File(
    [bytes.toJS].toJS,
    name,
    web.FilePropertyBag(type: mimeType),
  );
  final data = web.ShareData(files: [file].toJS);
  if (!nav.canShare(data)) return null;
  try {
    await nav.share(data).toDart;
    return true;
  } catch (error) {
    final cancelled = (error as JSObject)
        .getProperty<JSString?>('name'.toJS)
        ?.toDart;
    return cancelled == 'AbortError' ? false : null;
  }
}

const _themeKey = 'money-tracker-theme';

/// The chosen theme, kept outside the database so that the page can use it
/// before the app has loaded. web/index.html reads it too.
String? get themeAtStart => web.window.localStorage.getItem(_themeKey);

void saveThemeForStart(String theme) {
  web.window.localStorage.setItem(_themeKey, theme);
  web.document.documentElement?.setAttribute('data-theme', theme);
}

const _languageKey = 'money-tracker-language';

/// The chosen language, kept outside the database like the theme.
String? get languageAtStart => web.window.localStorage.getItem(_languageKey);

void saveLanguageForStart(String language) =>
    web.window.localStorage.setItem(_languageKey, language);

const _googleKey = 'money-tracker-google';
const _answerKey = 'money-tracker-google-answer';

/// Opens Google's sign-in page in place of the app. A pop-up would be simpler,
/// but iPhones block those for apps on the Home Screen.
void openGoogleSignIn(String clientId) {
  final state = newUid();
  final nonce = newUid();
  web.window.localStorage.setItem(_googleKey, '$state $nonce');
  web.window.location.href = Uri.https(
    'accounts.google.com',
    '/o/oauth2/v2/auth',
    {
      'client_id': clientId,
      'redirect_uri': Uri.parse(web.document.baseURI)
          .replace(query: '')
          .removeFragment()
          .toString()
          .replaceAll('?', ''),
      'response_type': 'id_token',
      'scope': 'openid email',
      'prompt': 'select_account',
      'state': state,
      'nonce': nonce,
    },
  ).toString();
}

/// Reads the answer that web/index.html took from the address. It is used only
/// if it belongs to the sign-in that this browser started.
String? takeGoogleAnswer() {
  final local = web.window.localStorage;
  final session = web.window.sessionStorage;
  final answer = session.getItem(_answerKey);
  if (answer == null) return null;
  final expected = local.getItem(_googleKey)?.split(' ');
  session.removeItem(_answerKey);
  local.removeItem(_googleKey);
  final values = Uri.splitQueryString(answer);
  if (values['error'] == 'access_denied') return null;
  final token = values['id_token'];
  if (token != null &&
      expected != null &&
      values['state'] == expected[0] &&
      _nonce(token) == expected[1]) {
    return token;
  }
  throw CloudException(
    tr(
      'Google sign-in did not work. Try again.',
      'Google দিয়ে সাইন ইন হয়নি। আবার চেষ্টা করুন।',
    ),
  );
}

Object? _nonce(String token) {
  try {
    final payload = base64Url.decode(base64Url.normalize(token.split('.')[1]));
    return jsonObject(payload)['nonce'];
  } catch (_) {
    return null;
  }
}
