// Match firebase_core_web's Firebase JS SDK version.
importScripts('https://www.gstatic.com/firebasejs/13.1.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/13.1.0/firebase-messaging-compat.js');
firebase.initializeApp({
  apiKey: 'AIzaSyAjLXg8-8I5sZ7AXOqXglcxyuTU_m34etM',
  appId: '1:1042163834812:web:52939da04d0289722455b9',
  messagingSenderId: '1042163834812',
  projectId: 'medicare-d53b3',
});
self.addEventListener('notificationclick', event => {
  event.stopImmediatePropagation();
  event.notification.close();
  const app = new URL('.', self.location.href);
  event.waitUntil((async () => {
    const tabs = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const tab = tabs.find(client => new URL(client.url).pathname === app.pathname);
    if (tab) return tab.focus();
    return self.clients.openWindow(app.href);
  })());
});
firebase.messaging();
