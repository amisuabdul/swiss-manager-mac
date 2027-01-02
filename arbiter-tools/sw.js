// Keeps the page on the computer, so that it also opens without internet after the first visit.
const NAME = 'arbiter-tools-1';
self.addEventListener('install', e => e.waitUntil(caches.open(NAME).then(c => c.addAll(['./', 'index.html'])).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(k => Promise.all(k.filter(n => n.startsWith('arbiter-tools-') && n !== NAME).map(n => caches.delete(n)))).then(() => self.clients.claim())));
// The newest page when there is internet, the kept one when there is none.
self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET' || new URL(e.request.url).origin !== location.origin) return;
  e.respondWith(fetch(e.request).then(r => { if (r.ok) { const copy = r.clone(); e.waitUntil(caches.open(NAME).then(c => c.put(e.request, copy))); } return r; }).catch(() => caches.match(e.request, { ignoreSearch: true })));
});
