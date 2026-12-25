/// The few things that only matter when the app runs in a browser.
library;

export 'browser_stub.dart' if (dart.library.js_interop) 'browser_web.dart';
