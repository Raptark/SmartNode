// service worker بسيط: بيخلّي المصمم يتسطّب كبرنامج ديسكتوب ويفتح من غير نت
const CACHE = 'sn-designer-v4';
const FILES = ['./', 'index.html', 'boards.js', 'parts.js', 'projects.js', 'engine.js', 'enclosure.js', 'sim3d.js', 'three.min.js', 'designer.js', 'icon-192.png'];
self.addEventListener('install', e => e.waitUntil(caches.open(CACHE).then(c => Promise.all(FILES.map(f => c.add(f).catch(() => 0)))).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(k => Promise.all(k.filter(x => x !== CACHE).map(x => caches.delete(x)))).then(() => self.clients.claim())));
self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET' || !e.request.url.startsWith(self.location.origin)) return;
  e.respondWith(fetch(e.request).then(r => { const c = r.clone(); caches.open(CACHE).then(x => x.put(e.request, c)); return r; }).catch(() => caches.match(e.request)));
});
