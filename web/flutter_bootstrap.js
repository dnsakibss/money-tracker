{{flutter_js}}
{{flutter_build_config}}

// No service worker settings here: sw.js replaces the one Flutter would add.
// Every browser uses the same CanvasKit build, so it is always saved offline.
_flutter.loader.load({ config: { canvasKitVariant: 'full' } });
