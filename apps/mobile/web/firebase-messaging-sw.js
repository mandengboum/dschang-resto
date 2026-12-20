// Service worker des notifications push web (Firebase Cloud Messaging).
// La configuration vient de firebase-config.js, généré à partir de config.json par
//   dart run tool/config_firebase_web.dart
// (fichier ignoré par git). Sans lui, ce service worker ne fait rien et l'app tourne sans push web.
try {
  importScripts('firebase-config.js');
} catch (_) {
  self.FIREBASE_CONFIG = undefined;
}

if (self.FIREBASE_CONFIG && self.FIREBASE_CONFIG.apiKey) {
  importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js');
  importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js');
  firebase.initializeApp(self.FIREBASE_CONFIG);
  // Les messages avec un bloc `notification` (envoyés par le service Notifications) sont
  // affichés automatiquement par le SDK quand l'app n'est pas au premier plan.
  firebase.messaging();
}
