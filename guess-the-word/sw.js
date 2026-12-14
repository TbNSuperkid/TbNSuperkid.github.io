/*
 * Service Worker: speichert die Seite im Browser, damit der Offline-Modus
 * auch ohne Internet funktioniert. Strategie: erst Netzwerk, sonst Cache.
 */
const CACHE = 'guesstheword-v7';
const ASSETS = [
  './',
  'index.html',
  'manifest.webmanifest',
  'favicon.png',
  'icon-192.png',
  '../shared/ui.css',
  '../assets/games/guess-the-word/card.jpg',
  'css/style.css',
  'img/pixel/tile-start.png',
  'img/pixel/tile-ziel.png',
  'img/pixel/tile-erklaeren.png',
  'img/pixel/tile-zeichnen.png',
  'img/pixel/tile-pantomime.png',
  'img/pixel/pawn-rot.png',
  'img/pixel/pawn-blau.png',
  'img/pixel/pawn-gruen.png',
  'img/pixel/pawn-gelb.png',
  'img/pixel/icon-erklaeren.png',
  'img/pixel/icon-zeichnen.png',
  'img/pixel/icon-pantomime.png',
  'img/pixel/digits.png',
  'img/pixel/back-leicht.png',
  'img/pixel/back-mittel.png',
  'img/pixel/back-schwer.png',
  'img/pixel/front-leicht.png',
  'img/pixel/front-mittel.png',
  'img/pixel/front-schwer.png',
  '../shared/config.js',
  'js/words/erklaeren.js',
  'js/words/zeichnen.js',
  'js/words/pantomime.js',
  'js/words/adult.js',
  'js/deck.js',
  'js/engine.js',
  '../shared/net.js',
  '../shared/room.js',
  'js/controllers.js',
  '../shared/sketch.js',
  '../shared/fx.js',
  '../shared/icons.js',
  '../shared/ui.js',
  'js/app.js',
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
      .then((keys) => Promise.all(keys.filter((k) => (k.startsWith('guesstheword-') && k !== CACHE) || k.startsWith('activity-')).map((k) => caches.delete(k))))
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
      .catch(() => caches.match(req, { ignoreSearch: true }).then((hit) => hit || caches.match('index.html')))
  );
});
