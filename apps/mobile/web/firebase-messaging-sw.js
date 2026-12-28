// Service worker des notifications push web (Firebase Cloud Messaging).
// La configuration vient de firebase-config.js, généré à partir de config.json par
//   dart run tool/config_firebase_web.dart
// (fichier ignoré par git). Sans lui, ce service worker ne fait rien et l'app tourne sans push web.
try {
  importScripts('firebase-config.js');
} catch (_) {
  self.FIREBASE_CONFIG = undefined;
}

// Clic sur une alerte : ouvre l'app sur l'écran concerné. Enregistré avant le SDK, qui sinon ne ferait
// rien (il n'ouvre une page que si le message porte un lien absolu).
self.addEventListener('notificationclick', (evenement) => {
  const message = evenement.notification.data && evenement.notification.data.FCM_MSG;
  if (!message) return;
  evenement.stopImmediatePropagation();
  evenement.notification.close();
  const donnees = message.data || {};
  evenement.waitUntil(
    (async () => {
      const base = new URL('./', self.location.href).href;
      const onglets = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
      const onglet = onglets.find((o) => o.url.startsWith(base));
      if (onglet) {
        onglet.postMessage({ source: 'notification-cliquee', donnees });
        return onglet.focus();
      }
      const cible = new URL(base);
      cible.search = new URLSearchParams({ ...donnees, notif: '1' }).toString();
      return self.clients.openWindow(cible.href);
    })(),
  );
});

if (self.FIREBASE_CONFIG && self.FIREBASE_CONFIG.apiKey) {
  importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js');
  importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js');
  firebase.initializeApp(self.FIREBASE_CONFIG);
  // Les messages avec un bloc `notification` (envoyés par le service Notifications) sont
  // affichés automatiquement par le SDK quand l'app n'est pas au premier plan.
  firebase.messaging();
}
