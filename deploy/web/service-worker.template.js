const release = '{{RELEASE}}';
const cacheName = 'jornada-web-' + release;
const scope = new URL(self.registration.scope);
const offline = new URL(release + '.offline.html', scope).href;
const builds = new Set(
  ['.wasm', '.pck'].map(extension => new URL(release + extension, scope).href)
);

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName);
    await cache.add(offline);
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.filter(key => key.startsWith('jornada-web-') && key !== cacheName)
      .map(key => caches.delete(key)));
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET' || request.headers.has('range')) return;

  const url = new URL(request.url);
  if (url.origin !== scope.origin) return;

  const entry = url.pathname === scope.pathname ||
    url.pathname === new URL('index.html', scope).pathname ||
    url.pathname === new URL(release + '.html', scope).pathname;
  if (request.mode === 'navigate' && entry) {
    event.respondWith(fetch(request).catch(async () => (await caches.match(offline)) || Response.error()));
    return;
  }

  if (builds.has(url.href)) {
    event.respondWith((async () => {
      const cache = await caches.open(cacheName).catch(() => null);
      const cached = await cache?.match(request).catch(() => null);
      if (cached) return cached;

      const response = await fetch(request);
      if (cache && response.status === 200) {
        event.waitUntil(cache.put(request, response.clone()).catch(() => {}));
      }
      return response;
    })());
  }
});
