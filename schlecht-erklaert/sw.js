/*
 * Service Worker: speichert das Spiel im Browser, damit „Ein Gerät“ ohne Internet läuft.
 * Strategie: erst Netzwerk, sonst Cache.
 */
const CACHE = 'schlecht-erklaert-v4';
const ASSETS = [
  './',
  'index.html',
  'manifest.webmanifest',
  'favicon.png',
  'icon-192.png',
  '../shared/ui.css',
  '../assets/games/schlecht-erklaert/card.jpg',
  'css/style.css',
  'js/filme/animation.js',
  'js/filme/action.js',
  'js/filme/komoedie.js',
  'js/filme/fantasy.js',
  'js/filme/spannung.js',
  'js/filme/drama.js',
  'js/filme/deutsch.js',
  'js/filme/klassiker.js',
  'js/filme/serien.js',
  '../shared/titles.js',
  'js/films.js',
  'js/engine.js',
  'js/controllers.js',
  'js/app.js',
  '../shared/config.js',
  '../shared/net.js',
  '../shared/room.js',
  '../shared/fx.js',
  '../shared/icons.js',
  '../shared/ui.js',
  '../shared/match.js',
  '../vendor/morphdom.min.js',
  '../vendor/peerjs.min.js',
  '../vendor/qrcode.js',
  '../vendor/fonts/inter.woff2',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(CACHE)
      .then((cache) => cache.addAll(ASSETS))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) => Promise.all(keys.filter((k) => k.startsWith('schlecht-erklaert-') && k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  const url = new URL(req.url);
  if (req.method !== 'GET' || url.origin !== self.location.origin || url.pathname.endsWith('/ws')) return;
  event.respondWith(
    fetch(req)
      .then((res) => {
        if (res.ok) {
          const copy = res.clone();
          caches.open(CACHE).then((cache) => cache.put(req, copy));
        }
        return res;
      })
      .catch(async () => {
        const hit = await caches.match(req, { ignoreSearch: true });
        if (hit) return hit;
        return (req.mode === 'navigate' && (await caches.match('index.html'))) || Response.error();
      })
  );
});
