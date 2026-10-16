// Push handlers for the service worker (NOTIFICATIONS_PLAN.md).
// tool/build_web.sh appends importScripts('push_sw.js') to Flutter's
// generated flutter_service_worker.js, which is rebuilt on every build.

self.addEventListener('push', function (event) {
  var data = {};
  try {
    data = event.data ? event.data.json() : {};
  } catch (_) {}
  // iPhone requires every push to show a notification.
  event.waitUntil(self.registration.showNotification(data.title || 'Al Wahat', {
    body: data.body || '',
    tag: data.tag || undefined,
    renotify: Boolean(data.tag),
    icon: 'icons/Icon-192.png',
    badge: 'icons/Icon-192.png',
    dir: 'auto',
    data: { url: data.url || '/' },
  }));
});

// Opens what the notification is about: focuses the app if it is open and
// moves it there, or opens a new window.
self.addEventListener('notificationclick', function (event) {
  event.notification.close();
  var target = new URL(
    (event.notification.data && event.notification.data.url) || '/',
    self.location.origin
  ).href;
  event.waitUntil(self.clients.matchAll({
    type: 'window',
    includeUncontrolled: true,
  }).then(function (windows) {
    for (var i = 0; i < windows.length; i++) {
      var client = windows[i];
      if (new URL(client.url).origin !== self.location.origin) continue;
      return client.focus().then(function (focused) {
        if (focused && 'navigate' in focused) return focused.navigate(target);
        return focused;
      });
    }
    return self.clients.openWindow(target);
  }));
});
