// Web push for the app (NOTIFICATIONS_PLAN.md), called from Dart through
// lib/core/web/web_platform_html.dart. The service worker side is
// push_sw.js, which tool/build_web.sh imports into Flutter's worker.
(function () {
  function keyBytes(base64url) {
    var padded = base64url + '='.repeat((4 - (base64url.length % 4)) % 4);
    var raw = atob(padded.replace(/-/g, '+').replace(/_/g, '/'));
    var bytes = new Uint8Array(raw.length);
    for (var i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
    return bytes;
  }

  function supported() {
    return 'serviceWorker' in navigator && 'PushManager' in window &&
      'Notification' in window;
  }

  function registration() {
    // Flutter registers its worker after load; wait at most 10 s for it.
    return Promise.race([
      navigator.serviceWorker.ready,
      new Promise(function (_, reject) {
        setTimeout(function () { reject(new Error('no service worker')); }, 10000);
      }),
    ]);
  }

  window.awfPush = {
    supported: supported,

    // 'default' | 'granted' | 'denied' | 'unsupported'
    permission: function () {
      return supported() ? Notification.permission : 'unsupported';
    },

    // Must run straight from a tap: iPhone only asks inside a user gesture,
    // so the permission request comes first, before anything is awaited.
    // Resolves to a JSON string: {"permission": ..., "subscription": {...}}.
    subscribe: function (publicKey) {
      if (!supported()) {
        return Promise.resolve(JSON.stringify({ permission: 'unsupported' }));
      }
      return Notification.requestPermission().then(function (permission) {
        if (permission !== 'granted') {
          return JSON.stringify({ permission: permission });
        }
        return registration().then(function (reg) {
          return reg.pushManager.getSubscription().then(function (existing) {
            return existing || reg.pushManager.subscribe({
              userVisibleOnly: true,
              applicationServerKey: keyBytes(publicKey),
            });
          });
        }).then(function (subscription) {
          return JSON.stringify({
            permission: permission,
            subscription: subscription.toJSON(),
          });
        });
      });
    },

    // The current subscription as JSON, or null.
    current: function () {
      if (!supported() || Notification.permission !== 'granted') {
        return Promise.resolve(null);
      }
      return registration().then(function (reg) {
        return reg.pushManager.getSubscription();
      }).then(function (subscription) {
        return subscription ? JSON.stringify(subscription.toJSON()) : null;
      }).catch(function () { return null; });
    },

    // The number on the home-screen icon (where the browser supports it).
    setBadge: function (count) {
      try {
        if (count > 0 && navigator.setAppBadge) navigator.setAppBadge(count);
        else if (navigator.clearAppBadge) navigator.clearAppBadge();
      } catch (_) {}
    },
  };
})();
