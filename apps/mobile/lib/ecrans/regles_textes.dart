/// Textes des conditions d'utilisation et de la politique de confidentialité.
///
/// Ils décrivent ce que l'application fait vraiment : si une donnée collectée, un prestataire ou une
/// durée change dans le code, corriger ces textes puis augmenter `versionConditions` (et
/// `VERSION_CONDITIONS` côté serveur) pour redemander l'accord de chacun.
library;

/// Une section : titre, puis paragraphes.
typedef SectionRegle = (String titre, List<String> paragraphes);

/// Qui exploite l'application, fourni au build (`--dart-define=EXPLOITANT_NOM=…`).
/// Vide : la ligne correspondante n'apparaît pas.
class Exploitant {
  const Exploitant({
    this.nom = const String.fromEnvironment('EXPLOITANT_NOM'),
    this.adresse = const String.fromEnvironment('EXPLOITANT_ADRESSE'),
    this.email = const String.fromEnvironment('SUPPORT_EMAIL'),
    this.whatsapp = const String.fromEnvironment('SUPPORT_WHATSAPP'),
  });
  final String nom;
  final String adresse;
  final String email;
  final String whatsapp;

  /// « nom, adresse », ou `null` si rien n'est renseigné.
  String? get identite => _joindre([nom, adresse], ', ');

  /// « e-mail · WhatsApp … », ou `null` si rien n'est renseigné.
  String? get contact => _joindre([email, if (whatsapp.isNotEmpty) 'WhatsApp $whatsapp'], ' · ');

  static String? _joindre(List<String> parties, String separateur) {
    final p = parties.where((x) => x.isNotEmpty);
    return p.isEmpty ? null : p.join(separateur);
  }
}

List<SectionRegle> conditionsUtilisation(String langue, Exploitant e) =>
    langue == 'en' ? _conditionsEn(e) : _conditionsFr(e);

List<SectionRegle> politiqueConfidentialite(String langue, Exploitant e) =>
    langue == 'en' ? _confidentialiteEn(e) : _confidentialiteFr(e);

List<SectionRegle> _conditionsFr(Exploitant e) => [
  (
    "L'application",
    [
      'Dschang Saveurs met en relation des clients, des restaurants et des livreurs à Dschang : commande de repas, livraison, retrait sur place et réservation de table.',
      if (e.identite != null) "L'application est exploitée par ${e.identite}.",
      if (e.contact != null) 'Contact : ${e.contact}.',
      "Les repas sont préparés et vendus par les restaurants. Chaque restaurant est responsable de sa carte, de ses prix, de l'hygiène et de la qualité de ses plats.",
    ],
  ),
  (
    'Votre compte',
    [
      "Vous devez avoir 18 ans, ou l'accord de votre parent ou tuteur. Les espaces restaurateur et livreur sont réservés aux personnes majeures.",
      'Donnez des informations exactes et tenez-les à jour. Un compte est personnel : ne partagez jamais vos codes de connexion.',
      'Vous pouvez supprimer votre compte à tout moment depuis votre profil.',
    ],
  ),
  (
    'Commander et payer',
    [
      'Le prix des plats, les frais de livraison et le total sont affichés en FCFA avant que vous validiez la commande.',
      "La vente est conclue quand le restaurant accepte la commande. Il peut la refuser, par exemple si un plat n'est plus disponible.",
      'Le paiement se fait par Mobile Money. Vous pouvez payer en espèces une fois tous les 2 achats payés en ligne et reçus.',
      "Tant que le restaurant n'a pas accepté la commande, vous pouvez l'annuler gratuitement depuis son suivi.",
      "Les repas sont préparés à la demande et périssables : une fois acceptée par le restaurant, la commande ne peut être ni annulée ni retournée, sauf erreur, problème de qualité ou grand retard.",
      "Les heures affichées sont des estimations. Si le restaurant n'a pas commencé votre commande 20 minutes après l'heure de préparation annoncée, vous pouvez l'annuler gratuitement depuis son suivi.",
      'Vérifiez votre commande à la réception et signalez tout problème le jour même.',
    ],
  ),
  (
    'Refus et remboursement',
    [
      "Si une commande payée par Mobile Money est refusée ou annulée, vous êtes remboursé en entier, livraison comprise, sur le numéro qui a payé. La demande part automatiquement ; le délai dépend ensuite de l'opérateur.",
      "Si une livraison pose un problème, signalez-le depuis le suivi de la commande. Pour le reste, écrivez à l'assistance avec le numéro de la commande.",
    ],
  ),
  (
    'Livraison',
    [
      "Indiquez une adresse ou un repère précis et restez joignable. Les délais affichés sont des estimations.",
      "Donnez le code de remise au livreur seulement quand vous avez la commande en main : ce code prouve la livraison.",
      "Si vous êtes absent ou si vous ne donnez pas le code, le livreur peut le signaler depuis votre adresse, avec une photo et sa position. Vous êtes prévenu et vous avez 10 minutes pour donner le code. Ensuite, ou tout de suite si vous avez gardé le repas sans donner le code, la commande est notée « non remise » : le repas est dû et le livreur est payé.",
      "Après 2 livraisons non remises, vous ne pouvez plus payer en espèces. Après 3, vous ne pouvez plus commander. Une commande non remise payée par Mobile Money n'est pas remboursée automatiquement.",
      "Après un grand retard, vous recevez un bon de réduction. Il se déduit d'une seule prochaine commande payée par Mobile Money, avant sa date de fin. Il n'est pas échangeable contre de l'argent. Son montant et sa date de fin sont affichés dans vos commandes.",
      "Vous pouvez contester ou signaler un problème depuis le suivi de la commande, une fois et dans les 7 jours. Un administrateur compare les deux versions et décide. S'il vous donne raison, la livraison ne compte plus contre vous et il peut rembourser un paiement Mobile Money.",
    ],
  ),
  (
    'Réserver une table',
    [
      "La réservation est payante. Le restaurant fixe le prix de chaque type de table, au moins 500 FCFA. Ce prix vaut pour toute la réservation, quel que soit le nombre de personnes, et il est affiché avant de payer. Il ne comprend pas les repas.",
      "La demande est envoyée au restaurant une fois payée par Mobile Money. Sans paiement dans les 30 minutes, elle est annulée. Elle est ferme quand le restaurant la confirme dans l'application.",
      "Votre nom, votre téléphone, l'heure, le nombre de personnes et votre demande sont transmis au restaurant.",
      "Si vous annulez la réservation, si vous supprimez votre compte ou si vous ne venez pas, la somme payée n'est pas remboursée. Annulez quand même dès que possible, pour libérer la table. Le restaurant peut noter une absence et attribuer la table à quelqu'un d'autre en cas de retard.",
      "Si le restaurant refuse, annule ou ne répond pas à une réservation payée, vous êtes remboursé en entier sur le numéro qui a payé. La demande part automatiquement ; le délai dépend ensuite de l'opérateur.",
    ],
  ),
  (
    'Restaurants',
    [
      "Le restaurant est autorisé à exercer, donne des informations exactes et respecte les règles d'hygiène, de prix et d'impôts qui s'appliquent à son activité.",
      "Chaque restaurant est vérifié par un administrateur avant d'apparaître. Il peut être refusé ou suspendu si les informations sont fausses ou si les règles ne sont pas respectées.",
      "La plateforme prend une commission de 7,5 % sur le prix des plats payés en ligne, hors livraison. Elle ne prend rien sur les commandes en espèces. Quand il refuse ou annule une commande déjà payée, le client est remboursé en entier et cette commission reste à la charge du restaurant. Si le client annule, le restaurant ne paie rien.",
      "Quand une livraison a un grand retard dû surtout à la préparation, le bon offert au client est à la charge du restaurant. Il est déduit de son net seulement quand le client l'utilise.",
      "Le restaurant choisit ses types de table, leurs prix et ses tranches horaires. La plateforme prend 200 FCFA sur chaque réservation payée, le reste revient au restaurant, même si le client annule. Quand le restaurant refuse, annule ou ne répond pas, le client est remboursé en entier et ces 200 FCFA restent à la charge du restaurant.",
      'Les coordonnées des clients servent uniquement à préparer, livrer ou accueillir. Il est interdit de les réutiliser pour de la publicité ou de les donner à quelqu\'un d\'autre.',
    ],
  ),
  (
    'Livreurs',
    [
      "Le livreur est majeur, possède les papiers exigés pour son véhicule et respecte le code de la route.",
      "Il partage sa position seulement pendant une livraison, prend soin de la commande et remet au restaurant l'argent encaissé pour lui.",
      "Il n'utilise l'adresse et le téléphone du client que pour la livraison en cours.",
      "Une livraison est confirmée seulement par le code du client. Si le client est absent ou refuse le code, le livreur le signale sur place avec une photo, attend 10 minutes, puis rapporte le repas au restaurant. Sa course est alors payée après les 7 jours laissés au client pour réclamer.",
      "Un faux signalement est interdit. Les signalements trop fréquents sont montrés au restaurant et aux administrateurs, qui peuvent retirer un gain pas encore versé ou suspendre le livreur.",
      "Le restaurant fixe le montant de la livraison et la plateforme paie le livreur, qui reçoit ce montant en entier. Il le voit avant d'accepter, avec la commande et le trajet.",
      "Commande payée par Mobile Money : le gain est envoyé sur le compte Mobile Money du livreur dès que le code du client est saisi. Commande payée en espèces : le livreur garde son gain sur l'argent reçu et remet le reste au restaurant.",
      "Un retard ne retire rien du gain du livreur. Un grand retard de son fait donne un avertissement. Des avertissements répétés limitent ses courses par jour, puis suspendent son profil jusqu'à la décision d'un administrateur. L'attente au restaurant ne compte pas, et le livreur peut donner une raison, par exemple la pluie ou une panne.",
      "Une prime peut récompenser les livraisons à l'heure. Son montant et le nombre de livraisons demandé sont affichés dans l'espace livreur et peuvent changer.",
    ],
  ),
  (
    'Avis et comportement',
    [
      "Un client peut noter un restaurant après une commande terminée, commenter un plat qu'il a commandé et parler d'une livraison qu'il a reçue. Le restaurant peut répondre. Il peut aussi noter le livreur d'une livraison terminée.",
      "Un avis, une note ou un commentaire doit parler d'une expérience réelle, sans insulte, menace, discrimination, publicité ni donnée personnelle. Il est interdit de noter son propre restaurant.",
      "Chacun peut signaler un contenu. Un administrateur peut supprimer à tout moment un avis, un commentaire ou une note qui ne respecte pas ces règles. L'auteur reçoit le motif. Un livreur peut contester une note.",
      "Sont interdits : les fausses commandes, la fraude au paiement, l'usurpation d'identité, le harcèlement et toute tentative de perturber le service.",
      "Les boissons alcoolisées ne sont pas destinées aux moins de 18 ans.",
      'Un compte qui ne respecte pas ces règles peut être suspendu.',
    ],
  ),
  (
    'Notre responsabilité',
    [
      "Nous faisons en sorte que l'application fonctionne, mais elle peut être interrompue par une panne, une maintenance ou le réseau.",
      "Nous répondons du fonctionnement de l'application. Le restaurant répond des repas et de l'accueil. Rien dans ces conditions ne retire les droits que la loi donne aux consommateurs.",
    ],
  ),
  (
    'Changements et litiges',
    [
      'Si ces conditions changent, la nouvelle version vous est présentée dans l\'application et votre accord est redemandé.',
      "Ces conditions suivent le droit camerounais. En cas de désaccord, écrivez d'abord à l'assistance pour chercher une solution amiable. À défaut, les tribunaux camerounais compétents peuvent être saisis.",
    ],
  ),
];

List<SectionRegle> _confidentialiteFr(Exploitant e) => [
  (
    'En bref',
    [
      'Nous demandons seulement les données utiles pour commander, livrer, réserver et payer. Nous ne les vendons pas et l\'application n\'affiche pas de publicité.',
      'Vous pouvez voir et corriger vos informations dans votre profil, et supprimer votre compte à tout moment.',
      if (e.identite != null) 'Responsable du traitement : ${e.identite}.',
      if (e.contact != null) 'Contact pour vos données : ${e.contact}.',
    ],
  ),
  (
    'Les données de tous les comptes',
    [
      "Nom, e-mail, téléphone, langue, quartier et adresse ou repère si vous les donnez, et la date à laquelle vous avez accepté ces règles.",
      'Avec Google, nous recevons votre nom et votre adresse e-mail, jamais votre mot de passe.',
      "Vos commandes, réservations (nom, téléphone, heure, nombre de personnes, demande), avis, commentaires, « J'aime », signalements, notifications, et l'identifiant technique de l'appareil si vous acceptez les notifications.",
      "Pour Mobile Money : l'opérateur, le montant et votre numéro. Nous gardons ensuite le numéro masqué. Votre code secret Mobile Money n'est jamais demandé dans l'application.",
    ],
  ),
  (
    'Les données des restaurants et des livreurs',
    [
      "Restaurant : coordonnées, position, photos, vidéo, responsable, numéro de carte d'identité, NIU, registre du commerce et numéro d'encaissement s'ils sont fournis.",
      "Livreur : téléphone, photo, carte d'identité, permis et véhicule, quartiers, numéro Mobile Money et personne à prévenir s'ils sont fournis.",
      "Ces papiers servent à vérifier le dossier. Ils sont visibles par l'intéressé et par les administrateurs, pas par les clients.",
    ],
  ),
  (
    'Votre position',
    [
      "La position est facultative et demandée par votre téléphone. Client : elle sert à trouver les restaurants proches et à placer votre adresse de livraison.",
      "Livreur : elle est partagée avec le client pendant la livraison, tant que l'application est ouverte. Elle n'est pas suivie en arrière-plan.",
      "Quand un livreur signale un problème de remise, sa position à ce moment est enregistrée avec une photo du lieu, comme preuve.",
      'Vous pouvez la refuser ou la couper dans les réglages du téléphone.',
    ],
  ),
  (
    'Pourquoi nous les utilisons',
    [
      "Pour fournir le service que vous demandez : compte, commande, livraison, réservation, paiement et assistance.",
      'Avec votre accord : position, notifications et photos.',
      "Pour la sécurité, la lutte contre la fraude, et les obligations comptables et légales.",
    ],
  ),
  (
    'Qui les reçoit',
    [
      "Le restaurant reçoit le détail de votre commande et, pour une réservation, le nom et le téléphone que vous indiquez. Le livreur reçoit votre téléphone et l'adresse de livraison. Un avis ou un commentaire est publié avec votre prénom et l'initiale de votre nom. Un signalement est vu seulement par les administrateurs. Le détail d'une note de livreur est vu par ce livreur, le restaurant qui l'a donnée et les administrateurs ; les autres restaurants voient sa moyenne.",
      "Des prestataires techniques interviennent selon les fonctions utilisées : CamPay ou NotchPay et votre opérateur pour le paiement, Google pour la connexion et les notifications, un service d'envoi pour les e-mails et les SMS, OpenStreetMap pour le fond de carte, Cloudinary pour le stockage des photos (pièces d'identité comprises) et des vidéos, et notre hébergeur.",
      "Les photos jointes à un problème de livraison sont visibles seulement par la personne qui les envoie et par les administrateurs.",
      'Certains prestataires peuvent traiter des données hors du Cameroun.',
      'Une autorité peut les obtenir quand la loi l\'exige.',
    ],
  ),
  (
    'Combien de temps',
    [
      'Vos données sont gardées tant que votre compte existe. Un code de connexion expire après quelques minutes.',
      "À la suppression du compte, votre nom, vos contacts, adresses, photos, vidéos, papiers, notifications, commentaires et textes d'avis sont effacés.",
      "Restent, sans votre nom : le montant, la date et le quartier des commandes et livraisons, la date, le nombre de personnes et le prix des réservations, les notes données et le numéro de paiement masqué. Ces lignes servent à la comptabilité.",
    ],
  ),
  (
    'Vos droits',
    [
      "Vous pouvez demander à consulter vos données, les corriger, les effacer, vous opposer à un usage ou retirer un accord. La loi camerounaise n° 2024/017 du 23 décembre 2024 encadre ces droits.",
      "Le nom se corrige dans le profil, et le compte se supprime depuis le profil ou la page « Supprimer mon compte ». Pour le reste, écrivez à l'assistance.",
      "Si notre réponse ne vous convient pas, vous pouvez saisir l'autorité camerounaise chargée de la protection des données personnelles.",
    ],
  ),
  (
    'Mineurs',
    [
      "Une personne de moins de 18 ans doit avoir l'accord de son parent ou tuteur. Celui-ci peut nous écrire pour faire supprimer le compte.",
    ],
  ),
  (
    'Sécurité',
    [
      "Les codes et les mots de passe ne sont pas enregistrés en clair, et l'accès aux données dépend du rôle de chacun.",
      "Si une fuite de données vous concerne, nous vous prévenons, ainsi que l'autorité compétente, sans tarder.",
      "Sur le web, l'application garde seulement votre session et vos préférences dans le navigateur. Elle n'utilise pas de traceur publicitaire.",
    ],
  ),
];

List<SectionRegle> _conditionsEn(Exploitant e) => [
  (
    'The app',
    [
      'Dschang Saveurs connects customers, restaurants and couriers in Dschang: meal orders, delivery, pick-up and table booking.',
      if (e.identite != null) 'The app is operated by ${e.identite}.',
      if (e.contact != null) 'Contact: ${e.contact}.',
      'Meals are prepared and sold by the restaurants. Each restaurant is responsible for its menu, prices, hygiene and the quality of its food.',
    ],
  ),
  (
    'Your account',
    [
      "You must be 18, or have your parent's or guardian's permission. The restaurant and courier areas are for adults only.",
      'Give accurate information and keep it up to date. An account is personal: never share your sign-in codes.',
      'You can delete your account at any time from your profile.',
    ],
  ),
  (
    'Ordering and paying',
    [
      'The price of the dishes, the delivery fee and the total are shown in FCFA before you confirm the order.',
      'The sale is concluded when the restaurant accepts the order. It may decline it, for example if a dish is no longer available.',
      'You pay by Mobile Money. You can pay in cash once for every 2 purchases paid online and received.',
      'Until the restaurant has accepted the order, you can cancel it free of charge from its tracking page.',
      'Meals are made to order and perishable: once the restaurant has accepted the order, it cannot be cancelled or returned, except in case of a mistake, a quality problem or a long delay.',
      'The times shown are estimates. If the restaurant has not started your order 20 minutes after the announced preparation time, you can cancel it free of charge from its tracking page.',
      'Check your order when you receive it and report any problem the same day.',
    ],
  ),
  (
    'Declined orders and refunds',
    [
      'If an order paid by Mobile Money is declined or cancelled, you are refunded in full, delivery included, to the number that paid. The request is sent automatically; the time it takes then depends on the operator.',
      'If there is a problem with a delivery, report it from the order tracking page. For anything else, write to support with the order number.',
    ],
  ),
  (
    'Delivery',
    [
      'Give a precise address or landmark and stay reachable. The times shown are estimates.',
      'Give the handover code to the courier only once you have the order in hand: this code proves the delivery.',
      'If you are absent or do not give the code, the courier can report it from your address, with a photo and their location. You are notified and have 10 minutes to give the code. After that, or immediately if you kept the meal without giving the code, the order is recorded as "not handed over": the meal is due and the courier is paid.',
      'After 2 deliveries not handed over, you can no longer pay cash. After 3, you can no longer order. An order not handed over and paid by Mobile Money is not refunded automatically.',
      'After a long delay you get a discount voucher. It is taken off one later order paid with Mobile Money, before its end date. It cannot be exchanged for money. Its amount and end date are shown in your orders.',
      'You can dispute this or report a problem from the order tracking page, once and within 7 days. An administrator compares both accounts and decides. If they side with you, the delivery no longer counts against you and they can refund a Mobile Money payment.',
    ],
  ),
  (
    'Booking a table',
    [
      'Booking is paid. The restaurant sets the price of each table type, at least 500 FCFA. This price covers the whole booking, whatever the number of people, and is shown before you pay. It does not include the meals.',
      'The request is sent to the restaurant once it is paid by Mobile Money. If it is not paid within 30 minutes, it is cancelled. It is firm once the restaurant confirms it in the app.',
      'Your name, phone number, time, number of people and request are sent to the restaurant.',
      'If you cancel the booking, delete your account or do not come, the amount paid is not refunded. Please still cancel as soon as possible, to free the table. The restaurant may record a no-show and give the table to someone else if you are late.',
      'If the restaurant declines, cancels or does not answer a paid booking, you are refunded in full to the number that paid. The request is sent automatically; the time it takes then depends on the operator.',
    ],
  ),
  (
    'Restaurants',
    [
      'The restaurant is authorised to operate, gives accurate information and follows the hygiene, pricing and tax rules that apply to its business.',
      'Each restaurant is checked by an administrator before it appears. It may be declined or suspended if the information is false or the rules are not followed.',
      'The platform takes a 7.5% commission on the price of dishes paid online, excluding delivery. It takes nothing on cash orders. When it declines or cancels a paid order, the customer is refunded in full and this commission remains payable by the restaurant. If the customer cancels, the restaurant pays nothing.',
      'When a delivery is very late mostly because of the preparation, the restaurant pays for the voucher given to the customer. It is taken from its net only when the customer uses it.',
      'The restaurant chooses its table types, their prices and its time slots. The platform takes 200 FCFA on each paid booking and the rest goes to the restaurant, even if the customer cancels. When the restaurant declines, cancels or does not answer, the customer is refunded in full and these 200 FCFA remain payable by the restaurant.',
      "Customers' details are used only to prepare, deliver or welcome. They must not be reused for advertising or given to anyone else.",
    ],
  ),
  (
    'Couriers',
    [
      'The courier is an adult, holds the documents required for their vehicle and follows the traffic rules.',
      'They share their location only during a delivery, take care of the order and hand over to the restaurant the money collected on its behalf.',
      "They use the customer's address and phone number only for the current delivery.",
      'A delivery is confirmed only by the customer\'s code. If the customer is absent or refuses the code, the courier reports it on the spot with a photo, waits 10 minutes, then brings the meal back to the restaurant. The delivery is then paid once the 7 days the customer has to complain are over.',
      'False reports are forbidden. Overly frequent reports are shown to the restaurant and to administrators, who can withdraw pay that has not been sent yet or suspend the courier.',
      'The restaurant sets the delivery amount and the platform pays the courier, who receives it in full. They see it before accepting, along with the order and the route.',
      'Order paid by Mobile Money: the pay is sent to the courier\'s Mobile Money account as soon as the customer\'s code is entered. Order paid in cash: the courier keeps their pay from the money received and hands the rest to the restaurant.',
      "A delay takes nothing from the courier's pay. A very late delivery on their side gives a warning. Repeated warnings limit their deliveries per day, then suspend their profile until an administrator decides. Waiting at the restaurant does not count, and the courier can give a reason, such as rain or a breakdown.",
      'A bonus may reward deliveries made on time. Its amount and the number of deliveries required are shown in the courier space and may change.',
    ],
  ),
  (
    'Reviews and behaviour',
    [
      'A customer can rate a restaurant after a completed order, comment on a dish they ordered and talk about a delivery they received. The restaurant can reply. It can also rate the courier of a completed delivery.',
      'A review, rating or comment must describe a real experience, without insults, threats, discrimination, advertising or personal data. Rating your own restaurant is forbidden.',
      'Anyone can report content. An administrator can delete at any time a review, comment or rating that breaks these rules. Its author receives the reason. A courier can dispute a rating.',
      'Fake orders, payment fraud, impersonation, harassment and any attempt to disrupt the service are forbidden.',
      'Alcoholic drinks are not intended for people under 18.',
      'An account that breaks these rules may be suspended.',
    ],
  ),
  (
    'Our responsibility',
    [
      'We work to keep the app running, but it may be interrupted by a failure, maintenance or the network.',
      'We are responsible for how the app works. The restaurant is responsible for the meals and the welcome. Nothing in these terms removes the rights the law gives to consumers.',
    ],
  ),
  (
    'Changes and disputes',
    [
      'If these terms change, the new version is shown to you in the app and your agreement is asked again.',
      'These terms follow the law of Cameroon. If you disagree with us, write to support first to look for an amicable solution. Failing that, the competent courts of Cameroon may be seized.',
    ],
  ),
];

List<SectionRegle> _confidentialiteEn(Exploitant e) => [
  (
    'In short',
    [
      'We only ask for the data needed to order, deliver, book and pay. We do not sell it and the app shows no advertising.',
      'You can see and correct your information in your profile, and delete your account at any time.',
      if (e.identite != null) 'Data controller: ${e.identite}.',
      if (e.contact != null) 'Contact about your data: ${e.contact}.',
    ],
  ),
  (
    'Data for every account',
    [
      'Name, e-mail, phone number, language, neighbourhood and address or landmark if you give them, and the date you accepted these rules.',
      'With Google, we receive your name and e-mail address, never your password.',
      'Your orders, bookings (name, phone number, time, number of people, request), reviews, comments, likes, reports, notifications, and the technical identifier of your device if you accept notifications.',
      'For Mobile Money: the operator, the amount and your number. We then keep the masked number. Your Mobile Money PIN is never asked for in the app.',
    ],
  ),
  (
    'Data for restaurants and couriers',
    [
      'Restaurant: contact details, location, photos, video, manager, identity card number, tax number, trade register and payout number if provided.',
      'Courier: phone number, photo, identity card, licence and vehicle, neighbourhoods, Mobile Money number and emergency contact if provided.',
      'These documents are used to check the application. They are visible to the person concerned and to administrators, not to customers.',
    ],
  ),
  (
    'Your location',
    [
      'Location is optional and requested by your phone. Customer: it is used to find nearby restaurants and to place your delivery address.',
      'Courier: it is shared with the customer during the delivery, while the app is open. It is not tracked in the background.',
      'When a courier reports a handover problem, their location at that moment is recorded with a photo of the place, as evidence.',
      "You can refuse it or turn it off in your phone's settings.",
    ],
  ),
  (
    'Why we use it',
    [
      'To provide the service you ask for: account, order, delivery, booking, payment and support.',
      'With your agreement: location, notifications and photos.',
      'For security, fraud prevention, and accounting and legal obligations.',
    ],
  ),
  (
    'Who receives it',
    [
      "The restaurant receives the details of your order and, for a booking, the name and phone number you give. The courier receives your phone number and the delivery address. A review or comment is published with your first name and the initial of your last name. A report is seen only by administrators. The details of a courier's rating are seen by that courier, the restaurant that gave it and administrators; other restaurants see the average.",
      'Technical providers are involved depending on the features used: CamPay or NotchPay and your operator for payment, Google for sign-in and notifications, a delivery service for e-mails and SMS, OpenStreetMap for the map background, Cloudinary for storing photos (including identity documents) and videos, and our hosting provider.',
      'Photos attached to a delivery problem are visible only to the person who sends them and to administrators.',
      'Some providers may process data outside Cameroon.',
      'An authority may obtain it when the law requires it.',
    ],
  ),
  (
    'How long',
    [
      'Your data is kept for as long as your account exists. A sign-in code expires after a few minutes.',
      'When the account is deleted, your name, contact details, addresses, photos, videos, documents, notifications, comments and review texts are erased.',
      'What remains, without your name: the amount, date and neighbourhood of orders and deliveries, the date, number of people and price of bookings, the ratings given and the masked payment number. These records are used for accounting.',
    ],
  ),
  (
    'Your rights',
    [
      'You can ask to see your data, correct it, erase it, object to a use or withdraw your agreement. Cameroonian law No. 2024/017 of 23 December 2024 governs these rights.',
      'Your name can be corrected in your profile, and the account can be deleted from your profile or from the "Delete my account" page. For anything else, write to support.',
      'If our answer does not satisfy you, you can contact the Cameroonian authority in charge of personal data protection.',
    ],
  ),
  (
    'Minors',
    [
      "A person under 18 must have their parent's or guardian's permission. The parent or guardian can write to us to have the account deleted.",
    ],
  ),
  (
    'Security',
    [
      "Codes and passwords are not stored in plain text, and access to data depends on each person's role.",
      'If a data leak concerns you, we will tell you, and the competent authority, without delay.',
      'On the web, the app only keeps your session and preferences in the browser. It uses no advertising tracker.',
    ],
  ),
];
