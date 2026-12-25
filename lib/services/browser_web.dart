import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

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
