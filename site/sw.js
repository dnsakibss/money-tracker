// Saves the whole app on the phone so it opens without internet.
// tool/build_web.sh fills in the version and the file list.
const CACHE = 'money-tracker-b659e2abe41a';
const FILES = ["./", "assets/AssetManifest.bin", "assets/AssetManifest.bin.json", "assets/FontManifest.json", "assets/NOTICES", "assets/assets/fonts/Geist-400.ttf", "assets/assets/fonts/Geist-500.ttf", "assets/assets/fonts/Geist-700.ttf", "assets/assets/fonts/Geist-OFL.txt", "assets/assets/fonts/GeistMono-400.ttf", "assets/assets/fonts/GeistMono-600.ttf", "assets/assets/fonts/NotoSansBengali.ttf", "assets/fonts/MaterialIcons-Regular.otf", "assets/fonts/fallback/Roboto-Regular.ttf", "assets/packages/cupertino_icons/assets/CupertinoIcons.ttf", "assets/packages/flutter_local_notifications_web/web/notifications_service_worker.js", "assets/packages/material_ui/shaders/ink_sparkle.frag", "assets/shaders/ink_sparkle.frag", "assets/shaders/stretch_effect.frag", "canvaskit/canvaskit.js", "canvaskit/canvaskit.wasm", "drift_worker.js", "favicon.png", "flutter.js", "flutter_bootstrap.js", "icons/Icon-192.png", "icons/Icon-512.png", "icons/Icon-maskable-192.png", "icons/Icon-maskable-512.png", "icons/apple-touch-icon.png", "main.dart.js", "manifest.json", "sqlite3.wasm", "version.json"];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE)
      .then((cache) => cache.addAll(FILES.map((f) => new Request(f, { cache: 'reload' }))))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(
        keys.filter((k) => k.startsWith('money-tracker-') && k !== CACHE).map((k) => caches.delete(k)),
      ))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET' || !request.url.startsWith(self.registration.scope)) return;
  event.respondWith(
    caches.open(CACHE).then(async (cache) => {
      const key = request.mode === 'navigate' ? './' : request;
      const saved = await cache.match(key, { ignoreSearch: true });
      if (saved) return saved;
      const response = await fetch(request);
      if (response.ok) await cache.put(key, response.clone());
      return response;
    }),
  );
});
