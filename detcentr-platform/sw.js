/* Service worker: Web Push (заявки на телефон) + installability */
self.addEventListener('install', function () { self.skipWaiting(); });
self.addEventListener('activate', function (e) { e.waitUntil(self.clients.claim()); });
self.addEventListener('fetch', function () { /* network passthrough */ });

self.addEventListener('push', function (e) {
  var data = {};
  try { data = e.data ? e.data.json() : {}; }
  catch (err) { data = { title: 'Аина · Воронеж', body: e.data ? e.data.text() : '' }; }
  var title = data.title || 'Аина · Воронеж';
  e.waitUntil(self.registration.showNotification(title, {
    body: data.body || 'Новая заявка с сайта',
    icon: '/icon-192.png',
    badge: '/icon-192.png',
    tag: 'aina-lead',
    renotify: true,
    data: { url: data.url || '/' }
  }));
});

self.addEventListener('notificationclick', function (e) {
  e.notification.close();
  var url = (e.notification.data && e.notification.data.url) || '/';
  e.waitUntil(clients.matchAll({ type: 'window', includeUncontrolled: true }).then(function (list) {
    for (var i = 0; i < list.length; i++) {
      if ('focus' in list[i]) { list[i].navigate(url); return list[i].focus(); }
    }
    if (clients.openWindow) return clients.openWindow(url);
  }));
});
