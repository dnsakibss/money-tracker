// Saves the whole app on the phone so it opens without internet.
// tool/build_web.sh fills in the version, the file lists and Flutter's own check
// for WebAssembly. Flutter runs that faster build in Chrome and Edge only, so each
// browser saves just the build it uses.
const CACHE = 'money-tracker-__VERSION__';
const usesWasm = /Chrome\/|Edg\//.test(navigator.userAgent) && (__CAN_RUN_WASM__);
const FILES = [...__FILES__, ...(usesWasm ? __WASM_FILES__ : __JS_FILES__)];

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
