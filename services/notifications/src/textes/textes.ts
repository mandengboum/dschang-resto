import {
  FUSEAU_HORAIRE,
  SIGNALEMENTS_BLOCAGE,
  SIGNALEMENTS_SANS_ESPECES,
  type Langue,
  type MotifExcuse,
  type MotifReclamation,
  type StatutCommande,
  type StatutReservation,
  type TypeProbleme,
} from '@resto/contracts';

/** Message prêt à enregistrer dans la boîte et à pousser. */
export interface Message {
  titre: string;
  texte: string;
}

/** Tout ce qu'un type de notification peut afficher ; `restaurant` est le nom, s'il est connu. */
export type Gabarit =
  | { type: 'commande_nouvelle'; mode: string; total: number }
  | {
      type: 'commande_statut';
      restaurant?: string;
      nouveau: StatutCommande;
      motif?: string;
      /** Commande à emporter : `servie` veut dire que le client l'a retirée. */
      aEmporter?: boolean;
    }
  | { type: 'commande_annulee_client' }
  | { type: 'commande_retard'; restaurant?: string; cause: 'ajout' | 'retard'; arriveeVers: string }
  | { type: 'bon_offert'; restaurant?: string; montant: number; expireLe: string }
  | { type: 'bon_a_charge'; montant: number; minutes: number }
  | { type: 'avertissement'; minutes: number; restants?: number; coursesParJour?: number }
  | { type: 'raison_a_examiner'; motif: MotifExcuse }
  | { type: 'raison_tranchee'; annule: boolean }
  | { type: 'prime_gagnee'; montant: number; livraisons: number }
  | { type: 'paiement_reussi'; restaurant?: string }
  | { type: 'paiement_echoue'; restaurant?: string }
  | { type: 'paiement_rembourse'; restaurant?: string }
  | { type: 'commande_remboursee' }
  | {
      type: 'reservation_nouvelle';
      date: string;
      heure: string;
      personnes: number;
      typeTable?: string;
    }
  | {
      type: 'reservation_statut';
      restaurant?: string;
      nouveau: StatutReservation;
      /** Réservation payée, rendue en entier au client. */
      rembourse?: boolean;
      date?: string;
      heure?: string;
    }
  | { type: 'reservation_annulee_client'; date?: string; heure?: string }
  | { type: 'reservation_rappel'; restaurant?: string; heure: string; personnes: number }
  | { type: 'course_proposee'; restaurant?: string }
  | { type: 'plat_remis'; restaurant?: string }
  | { type: 'code_bloque' }
  | { type: 'livraison_probleme'; restaurant?: string; echeance: string }
  | { type: 'livraison_non_remise'; restaurant?: string; probleme: TypeProbleme }
  | { type: 'course_non_remise'; probleme: TypeProbleme }
  | { type: 'reclamation_ouverte'; motif: MotifReclamation }
  | { type: 'reclamation_a_trancher'; motif: MotifReclamation }
  | { type: 'reclamation_tranchee'; acceptee: boolean; remboursee: boolean; reponse?: string }
  | { type: 'course_refusee' }
  | { type: 'gain_verse'; montant: number }
  | { type: 'gain_bloque'; montant: number }
  | { type: 'prime_versee'; montant: number }
  | { type: 'prime_bloquee'; montant: number }
  | { type: 'restaurant_a_valider'; restaurant: string }
  | {
      type: 'restaurant_decide';
      restaurant?: string;
      decision: 'valide' | 'refuse' | 'suspendu';
      motif?: string;
    }
  | { type: 'livreur_a_valider' }
  | { type: 'livreur_decide'; decision: 'valide' | 'refuse' | 'suspendu' }
  | { type: 'avis_reponse'; restaurant?: string }
  | { type: 'collaboration_demandee' }
  | { type: 'collaboration_decidee'; restaurant?: string; acceptee: boolean }
  | { type: 'avis_publie'; note: number }
  /** `reponse` : dans une conversation déjà ouverte. Sans `plat`, il s'agit de la livraison. */
  | { type: 'commentaire_nouveau'; reponse: boolean; plat?: string }
  | { type: 'commentaire_reponse'; plat?: string }
  | { type: 'livreur_note'; note: number; restaurant?: string }
  | { type: 'contenu_signale' }
  | { type: 'contenu_retire'; motif: string }
  | { type: 'annonce'; titre: string; texte: string };

export type TypeNotification = Gabarit['type'];

const xaf = (montant: number, langue: Langue) =>
  `${new Intl.NumberFormat(langue === 'fr' ? 'fr-FR' : 'en-US').format(montant).replace(/\u202f|\u00a0/g, ' ')} FCFA`;

/** 2026-12-24 → « 24/12/2026 » en français, « 24 Dec 2026 » en anglais. */
export function dateLisible(date: string, langue: Langue): string {
  const [a, m, j] = date.split('-').map(Number) as [number, number, number];
  if (langue === 'fr') return `${String(j).padStart(2, '0')}/${String(m).padStart(2, '0')}/${a}`;
  const mois = 'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec'.split(' ')[m - 1];
  return `${j} ${mois} ${a}`;
}

const MODES: Record<string, { fr: string; en: string }> = {
  sur_place: { fr: 'sur place', en: 'dine-in' },
  emporter: { fr: 'à emporter', en: 'takeaway' },
  livraison: { fr: 'en livraison', en: 'delivery' },
};

const STATUTS_COMMANDE: Partial<Record<StatutCommande, { fr: string; en: string }>> = {
  acceptee: { fr: 'Votre commande a été acceptée.', en: 'Your order has been accepted.' },
  refusee: { fr: 'Votre commande a été refusée.', en: 'Your order has been declined.' },
  en_preparation: { fr: 'Votre commande est en préparation.', en: 'Your order is being prepared.' },
  prete: { fr: 'Votre commande est prête.', en: 'Your order is ready.' },
  en_route: { fr: 'Votre commande est en route.', en: 'Your order is on its way.' },
  livree: {
    fr: 'Votre commande a été livrée. Bon appétit !',
    en: 'Your order has been delivered. Enjoy your meal!',
  },
  servie: {
    fr: 'Votre commande a été servie. Bon appétit !',
    en: 'Your order has been served. Enjoy your meal!',
  },
  annulee: { fr: 'Votre commande a été annulée.', en: 'Your order has been cancelled.' },
};

const RETIREE = {
  fr: 'Vous avez récupéré votre commande. Bon appétit !',
  en: 'You have picked up your order. Enjoy your meal!',
};

const PROBLEMES: Record<TypeProbleme, { fr: string; en: string }> = {
  client_absent: { fr: 'client absent', en: 'customer absent' },
  code_refuse: { fr: 'code refusé par le client', en: 'code refused by the customer' },
  repas_pris: { fr: 'repas gardé sans donner le code', en: 'meal kept without giving the code' },
};

const MOTIFS_RECLAMATION: Record<MotifReclamation, { fr: string; en: string }> = {
  non_recue: { fr: 'commande non reçue', en: 'order not received' },
  incomplete: { fr: 'commande incomplète', en: 'incomplete order' },
  mauvais_etat: { fr: 'repas en mauvais état', en: 'meal in poor condition' },
  signalement_injuste: { fr: 'signalement du livreur contesté', en: 'courier report disputed' },
  autre: { fr: 'autre problème', en: 'other problem' },
};

const EXCUSES: Record<MotifExcuse, { fr: string; en: string }> = {
  pluie: { fr: 'pluie', en: 'rain' },
  panne: { fr: 'panne', en: 'breakdown' },
  accident: { fr: 'accident', en: 'accident' },
  client: { fr: 'client difficile à joindre', en: 'customer hard to reach' },
  autre: { fr: 'autre raison', en: 'other reason' },
};

const dateLocale = (instant: string, langue: Langue) =>
  new Intl.DateTimeFormat(langue === 'fr' ? 'fr-FR' : 'en-GB', {
    timeZone: FUSEAU_HORAIRE,
    day: 'numeric',
    month: 'long',
  }).format(new Date(instant));

/** Heure locale de Dschang, « 14:32 ». */
const heureLocale = (instant: string) =>
  new Intl.DateTimeFormat('fr-FR', {
    timeZone: FUSEAU_HORAIRE,
    hour: '2-digit',
    minute: '2-digit',
  }).format(new Date(instant));

/** Statuts de commande annoncés au client (les autres n'appellent pas de notification). */
export const STATUTS_COMMANDE_NOTIFIES = Object.keys(STATUTS_COMMANDE) as StatutCommande[];

const minuscule = (t: string) => t.charAt(0).toLowerCase() + t.slice(1);
const majuscule = (t: string) => t.charAt(0).toUpperCase() + t.slice(1);
/** « Chez Mama : votre commande… » si le restaurant est connu, sinon « Votre commande… ». */
const avecRestaurant = (restaurant: string | undefined, texte: string) =>
  restaurant ? `${restaurant} : ${minuscule(texte)}` : majuscule(texte);
const avecRestaurantEn = (restaurant: string | undefined, texte: string) =>
  restaurant ? `${restaurant}: ${minuscule(texte)}` : majuscule(texte);

/** Compose le titre et le texte d'une notification dans la langue du destinataire. */
export function composer(g: Gabarit, langue: Langue): Message {
  const fr = langue === 'fr';
  const resto = fr ? avecRestaurant : avecRestaurantEn;
  switch (g.type) {
    case 'commande_nouvelle': {
      const mode = MODES[g.mode]?.[langue] ?? g.mode;
      return fr
        ? {
            titre: 'Nouvelle commande',
            texte: `Commande ${mode} de ${xaf(g.total, langue)} à traiter.`,
          }
        : { titre: 'New order', texte: `A ${mode} order of ${xaf(g.total, langue)} is waiting.` };
    }
    case 'commande_statut': {
      const statut = g.nouveau === 'servie' && g.aEmporter ? RETIREE : STATUTS_COMMANDE[g.nouveau];
      const base = statut?.[langue] ?? g.nouveau;
      const motif = g.motif ? (fr ? ` Motif : ${g.motif}` : ` Reason: ${g.motif}`) : '';
      return {
        titre: fr ? 'Suivi de commande' : 'Order update',
        texte: resto(g.restaurant, base + motif),
      };
    }
    case 'commande_annulee_client':
      return fr
        ? { titre: 'Commande annulée', texte: 'Le client a annulé sa commande.' }
        : { titre: 'Order cancelled', texte: 'The customer cancelled their order.' };
    case 'commande_retard': {
      const heure = heureLocale(g.arriveeVers);
      const [t, en] =
        g.cause === 'ajout'
          ? ['le restaurant a besoin de plus de temps.', 'the restaurant needs more time.']
          : ['votre commande a du retard.', 'your order is running late.'];
      return fr
        ? { titre: 'Nouvelle heure prévue', texte: `${resto(g.restaurant, t!)} Comptez ${heure}.` }
        : {
            titre: 'New expected time',
            texte: `${resto(g.restaurant, en!)} Expect it by ${heure}.`,
          };
    }
    case 'bon_offert': {
      const montant = xaf(g.montant, langue);
      const fin = dateLocale(g.expireLe, langue);
      return fr
        ? {
            titre: `${montant} offerts`,
            texte: resto(
              g.restaurant,
              `désolé pour le retard. Vous avez un bon de ${montant} sur votre prochaine commande payée par Mobile Money, jusqu’au ${fin}.`,
            ),
          }
        : {
            titre: `${montant} off`,
            texte: resto(
              g.restaurant,
              `sorry for the delay. You have a ${montant} voucher for your next order paid with Mobile Money, until ${fin}.`,
            ),
          };
    }
    case 'bon_a_charge': {
      const montant = xaf(g.montant, langue);
      return fr
        ? {
            titre: 'Livraison en grand retard',
            texte: `Commande livrée avec ${g.minutes} min de retard, surtout à cause de la préparation. Le client reçoit un bon de ${montant}, déduit de vos ventes s’il s’en sert.`,
          }
        : {
            titre: 'Very late delivery',
            texte: `Order delivered ${g.minutes} min late, mostly because of the preparation. The customer gets a ${montant} voucher, deducted from your sales if they use it.`,
          };
    }
    case 'avertissement': {
      const n = g.restants;
      const suite =
        n === 0
          ? fr
            ? ' Votre profil est suspendu : contactez l’administrateur.'
            : ' Your profile is suspended: contact the administrator.'
          : (g.coursesParJour !== undefined
              ? fr
                ? ` Vous êtes limité à ${g.coursesParJour} courses par jour.`
                : ` You are limited to ${g.coursesParJour} deliveries a day.`
              : '') +
            (n === 1
              ? fr
                ? ' Au prochain, votre profil sera suspendu.'
                : ' With the next one, your profile will be suspended.'
              : '');
      return {
        titre: fr ? 'Avertissement pour retard' : 'Warning for a delay',
        texte: fr
          ? `${g.minutes} min de retard sur une livraison. Pluie ou panne ? Donnez la raison dans l’app.${suite}`
          : `A delivery was ${g.minutes} min late. Rain or a breakdown? Give the reason in the app.${suite}`,
      };
    }
    case 'raison_a_examiner':
      return {
        titre: fr ? 'Retard à examiner' : 'Delay to review',
        texte: fr
          ? `Un livreur explique son retard : ${EXCUSES[g.motif].fr}.`
          : `A courier explained a delay: ${EXCUSES[g.motif].en}.`,
      };
    case 'raison_tranchee': {
      const base = g.annule
        ? fr
          ? 'Votre raison est acceptée : l’avertissement est annulé.'
          : 'Your reason was accepted: the warning is cancelled.'
        : fr
          ? 'Votre raison n’a pas été acceptée : l’avertissement reste.'
          : 'Your reason was not accepted: the warning stays.';
      return { titre: fr ? 'Réponse sur votre retard' : 'Reply about your delay', texte: base };
    }
    case 'prime_gagnee': {
      const montant = xaf(g.montant, langue);
      return fr
        ? {
            titre: `Prime de ${montant}`,
            texte: `Bravo, ${g.livraisons} livraisons à l’heure ! La prime arrive sur votre Mobile Money.`,
          }
        : {
            titre: `${montant} bonus`,
            texte: `Well done, ${g.livraisons} deliveries on time! The bonus is on its way to your Mobile Money.`,
          };
    }
    case 'paiement_reussi':
      return fr
        ? {
            titre: 'Paiement reçu',
            texte: resto(g.restaurant, 'votre paiement Mobile Money est confirmé.'),
          }
        : {
            titre: 'Payment received',
            texte: resto(g.restaurant, 'your Mobile Money payment is confirmed.'),
          };
    case 'paiement_echoue':
      return fr
        ? {
            titre: 'Paiement échoué',
            texte: resto(
              g.restaurant,
              'votre paiement Mobile Money n’a pas abouti. Vous pouvez réessayer.',
            ),
          }
        : {
            titre: 'Payment failed',
            texte: resto(
              g.restaurant,
              'your Mobile Money payment did not go through. You can try again.',
            ),
          };
    case 'paiement_rembourse':
      return fr
        ? {
            titre: 'Remboursement effectué',
            texte: resto(g.restaurant, 'votre commande a été remboursée sur votre Mobile Money.'),
          }
        : {
            titre: 'Refund sent',
            texte: resto(g.restaurant, 'your order has been refunded to your Mobile Money.'),
          };
    case 'commande_remboursee':
      return fr
        ? {
            titre: 'Commande remboursée',
            texte: 'Le client a été remboursé en entier. Le détail est dans vos ventes.',
          }
        : {
            titre: 'Order refunded',
            texte: 'The customer has been refunded in full. Details are in your sales.',
          };
    case 'reservation_nouvelle': {
      const quand = `${dateLisible(g.date, langue)} ${fr ? 'à' : 'at'} ${g.heure}`;
      return fr
        ? {
            titre: 'Nouvelle réservation',
            texte: `Table${g.typeTable ? ` ${g.typeTable}` : ''} pour ${g.personnes} le ${quand}, à confirmer.`,
          }
        : {
            titre: 'New booking',
            texte: `${g.typeTable ? `${g.typeTable} table` : 'Table'} for ${g.personnes} on ${quand}, awaiting confirmation.`,
          };
    }
    case 'reservation_statut': {
      const quand =
        g.date && g.heure ? ` (${dateLisible(g.date, langue)} ${fr ? 'à' : 'at'} ${g.heure})` : '';
      const textes: Partial<Record<StatutReservation, [string, string]>> = {
        confirmee: ['Réservation confirmée', `votre réservation est confirmée${quand}.`],
        refusee: ['Réservation refusée', `votre réservation n’a pas pu être acceptée${quand}.`],
        annulee: ['Réservation annulée', `votre réservation a été annulée${quand}.`],
      };
      const textesEn: Partial<Record<StatutReservation, [string, string]>> = {
        confirmee: ['Booking confirmed', `your booking is confirmed${quand}.`],
        refusee: ['Booking declined', `your booking could not be accepted${quand}.`],
        annulee: ['Booking cancelled', `your booking has been cancelled${quand}.`],
      };
      const [titre, texte] = (fr ? textes : textesEn)[g.nouveau] ?? [g.nouveau, g.nouveau];
      const rendu = !g.rembourse
        ? ''
        : fr
          ? ' Vous êtes remboursé en entier.'
          : ' You are refunded in full.';
      return { titre, texte: resto(g.restaurant, texte) + rendu };
    }
    case 'reservation_annulee_client': {
      const quand =
        g.date && g.heure ? ` (${dateLisible(g.date, langue)} ${fr ? 'à' : 'at'} ${g.heure})` : '';
      return fr
        ? { titre: 'Réservation annulée', texte: `Le client a annulé sa réservation${quand}.` }
        : { titre: 'Booking cancelled', texte: `The customer cancelled their booking${quand}.` };
    }
    case 'reservation_rappel':
      return fr
        ? {
            titre: 'Rappel de réservation',
            texte: resto(
              g.restaurant,
              `on vous attend aujourd’hui à ${g.heure} (${g.personnes} pers.).`,
            ),
          }
        : {
            titre: 'Booking reminder',
            texte: resto(g.restaurant, `see you today at ${g.heure} (party of ${g.personnes}).`),
          };
    case 'course_proposee':
      return fr
        ? {
            titre: 'Nouvelle course',
            texte: resto(g.restaurant, 'une livraison vous est proposée.'),
          }
        : { titre: 'New delivery', texte: resto(g.restaurant, 'a delivery is offered to you.') };
    case 'plat_remis':
      return fr
        ? {
            titre: 'Confirmez le plat',
            texte: resto(
              g.restaurant,
              'le restaurant indique vous avoir remis le plat. Confirmez que vous l’avez.',
            ),
          }
        : {
            titre: 'Confirm the meal',
            texte: resto(
              g.restaurant,
              'the restaurant says it handed you the meal. Confirm that you have it.',
            ),
          };
    case 'prime_versee':
    case 'gain_verse':
      return fr
        ? {
            titre: g.type === 'prime_versee' ? 'Prime versée' : 'Gain versé',
            texte: `${xaf(g.montant, langue)} envoyés sur votre compte Mobile Money.`,
          }
        : {
            titre: g.type === 'prime_versee' ? 'Bonus paid' : 'Earnings paid',
            texte: `${xaf(g.montant, langue)} sent to your Mobile Money account.`,
          };
    case 'prime_bloquee':
    case 'gain_bloque':
      return fr
        ? {
            titre: g.type === 'prime_bloquee' ? 'Prime en attente' : 'Gain en attente',
            texte: `Nous n’avons pas pu vous envoyer ${xaf(g.montant, langue)}. Vérifiez votre numéro Mobile Money dans votre profil.`,
          }
        : {
            titre: g.type === 'prime_bloquee' ? 'Bonus on hold' : 'Earnings on hold',
            texte: `We could not send you ${xaf(g.montant, langue)}. Check your Mobile Money number in your profile.`,
          };
    case 'code_bloque':
      return fr
        ? {
            titre: 'Code de remise bloqué',
            texte: 'Le livreur a saisi 5 codes faux. Vérifiez avec lui, puis débloquez le code.',
          }
        : {
            titre: 'Delivery code locked',
            texte: 'The courier entered 5 wrong codes. Check with them, then unlock the code.',
          };
    case 'livraison_probleme': {
      const heure = heureLocale(g.echeance);
      return fr
        ? {
            titre: 'Votre livreur vous attend',
            texte: resto(
              g.restaurant,
              `le livreur est à votre adresse. Donnez-lui votre code avant ${heure}, sinon la commande sera notée « non remise ».`,
            ),
          }
        : {
            titre: 'Your courier is waiting',
            texte: resto(
              g.restaurant,
              `the courier is at your address. Give them your code before ${heure}, or the order will be marked “not handed over”.`,
            ),
          };
    }
    case 'livraison_non_remise':
      return fr
        ? {
            titre: 'Commande non remise',
            texte: `${resto(g.restaurant, `livraison close, ${PROBLEMES[g.probleme].fr}.`)} Si c’est une erreur, contestez depuis le suivi. Après ${SIGNALEMENTS_SANS_ESPECES} cas, plus de paiement en espèces ; après ${SIGNALEMENTS_BLOCAGE}, plus de commande.`,
          }
        : {
            titre: 'Order not handed over',
            texte: `${resto(g.restaurant, `delivery closed, ${PROBLEMES[g.probleme].en}.`)} If this is a mistake, dispute it from the order page. After ${SIGNALEMENTS_SANS_ESPECES} cases you can no longer pay cash; after ${SIGNALEMENTS_BLOCAGE}, you can no longer order.`,
          };
    case 'course_non_remise':
      return {
        titre: fr ? 'Commande non remise' : 'Order not handed over',
        texte:
          majuscule(PROBLEMES[g.probleme][langue]) +
          (g.probleme === 'repas_pris'
            ? '.'
            : fr
              ? '. Le livreur vous rapporte le repas.'
              : '. The courier is bringing the meal back to you.'),
      };
    case 'reclamation_ouverte':
      return {
        titre: fr ? 'Problème signalé par un client' : 'Problem reported by a customer',
        texte: fr
          ? `${majuscule(MOTIFS_RECLAMATION[g.motif].fr)}. L’administrateur va examiner la réclamation.`
          : `${majuscule(MOTIFS_RECLAMATION[g.motif].en)}. The administrator will review the complaint.`,
      };
    case 'reclamation_a_trancher':
      return {
        titre: fr ? 'Réclamation à trancher' : 'Complaint to settle',
        texte: `${majuscule(MOTIFS_RECLAMATION[g.motif][langue])}.`,
      };
    case 'reclamation_tranchee': {
      const base = g.acceptee
        ? fr
          ? 'Votre réclamation est acceptée.'
          : 'Your complaint has been accepted.'
        : fr
          ? 'Votre réclamation est refusée.'
          : 'Your complaint has been declined.';
      const rendu = !g.remboursee
        ? ''
        : fr
          ? ' Vous allez être remboursé sur votre Mobile Money.'
          : ' You will be refunded to your Mobile Money.';
      return {
        titre: fr ? 'Réponse à votre réclamation' : 'Reply to your complaint',
        texte: base + rendu + (g.reponse ? ` ${g.reponse}` : ''),
      };
    }
    case 'course_refusee':
      return fr
        ? {
            titre: 'Livreur indisponible',
            texte: 'Le livreur a renoncé à la course. Choisissez un autre livreur.',
          }
        : {
            titre: 'Rider unavailable',
            texte: 'The rider gave up the delivery. Please choose another rider.',
          };
    case 'restaurant_a_valider':
      return fr
        ? { titre: 'Restaurant à valider', texte: `${g.restaurant} attend votre validation.` }
        : { titre: 'Restaurant to review', texte: `${g.restaurant} is awaiting your approval.` };
    case 'restaurant_decide': {
      const [titre, texte] = {
        valide: fr
          ? ['Restaurant validé', 'votre restaurant est validé et visible des clients.']
          : ['Restaurant approved', 'your restaurant is approved and visible to customers.'],
        refuse: fr
          ? ['Restaurant refusé', 'votre restaurant n’a pas été validé.']
          : ['Restaurant declined', 'your restaurant was not approved.'],
        suspendu: fr
          ? ['Restaurant suspendu', 'votre restaurant est suspendu.']
          : ['Restaurant suspended', 'your restaurant is suspended.'],
      }[g.decision] as [string, string];
      const motif = g.motif ? (fr ? ` Motif : ${g.motif}` : ` Reason: ${g.motif}`) : '';
      return { titre, texte: resto(g.restaurant, texte + motif) };
    }
    case 'livreur_a_valider':
      return fr
        ? { titre: 'Livreur à valider', texte: 'Un nouveau livreur attend votre validation.' }
        : { titre: 'Rider to review', texte: 'A new rider is awaiting your approval.' };
    case 'livreur_decide': {
      const [titre, texte] = {
        valide: fr
          ? ['Profil validé', 'Votre profil livreur est validé. Vous pouvez recevoir des courses.']
          : ['Profile approved', 'Your rider profile is approved. You can now receive deliveries.'],
        refuse: fr
          ? ['Profil refusé', 'Votre profil livreur n’a pas été validé.']
          : ['Profile declined', 'Your rider profile was not approved.'],
        suspendu: fr
          ? ['Profil suspendu', 'Votre profil livreur est suspendu.']
          : ['Profile suspended', 'Your rider profile is suspended.'],
      }[g.decision] as [string, string];
      return { titre, texte };
    }
    case 'avis_reponse':
      return fr
        ? {
            titre: 'Réponse à votre avis',
            texte: resto(g.restaurant, 'le restaurant a répondu à votre avis.'),
          }
        : {
            titre: 'Reply to your review',
            texte: resto(g.restaurant, 'the restaurant replied to your review.'),
          };
    case 'collaboration_demandee':
      return fr
        ? {
            titre: 'Demande de collaboration',
            texte: 'Un livreur indépendant souhaite livrer pour votre restaurant.',
          }
        : {
            titre: 'Partnership request',
            texte: 'An independent rider would like to deliver for your restaurant.',
          };
    case 'collaboration_decidee':
      return fr
        ? {
            titre: g.acceptee ? 'Collaboration acceptée' : 'Collaboration refusée',
            texte: resto(
              g.restaurant,
              g.acceptee
                ? 'votre demande de collaboration est acceptée.'
                : 'votre demande de collaboration est refusée.',
            ),
          }
        : {
            titre: g.acceptee ? 'Partnership accepted' : 'Partnership declined',
            texte: resto(
              g.restaurant,
              g.acceptee
                ? 'your partnership request was accepted.'
                : 'your partnership request was declined.',
            ),
          };
    case 'avis_publie':
      return fr
        ? { titre: 'Nouvel avis', texte: `Un client a laissé un avis ${g.note}/5.` }
        : { titre: 'New review', texte: `A customer left a ${g.note}/5 review.` };
    case 'commentaire_nouveau': {
      const sujet = g.plat ?? (fr ? 'la livraison' : 'the delivery');
      return fr
        ? {
            titre: g.reponse ? 'Nouvelle réponse' : 'Nouveau commentaire',
            texte: g.reponse
              ? `Une réponse a été ajoutée à un commentaire sur ${sujet}.`
              : `Un client a commenté ${sujet}.`,
          }
        : {
            titre: g.reponse ? 'New reply' : 'New comment',
            texte: g.reponse
              ? `A reply was added to a comment about ${sujet}.`
              : `A customer commented on ${sujet}.`,
          };
    }
    case 'commentaire_reponse': {
      const sujet = g.plat ?? (fr ? 'la livraison' : 'the delivery');
      return fr
        ? {
            titre: 'Réponse à votre commentaire',
            texte: `Quelqu’un a répondu à votre commentaire sur ${sujet}.`,
          }
        : {
            titre: 'Reply to your comment',
            texte: `Someone replied to your comment about ${sujet}.`,
          };
    }
    case 'livreur_note':
      return fr
        ? {
            titre: 'Nouvelle note',
            texte: resto(g.restaurant, `le restaurant vous a noté ${g.note}/5.`),
          }
        : {
            titre: 'New rating',
            texte: resto(g.restaurant, `the restaurant rated you ${g.note}/5.`),
          };
    case 'contenu_signale':
      return fr
        ? {
            titre: 'Contenu signalé',
            texte: 'Un avis ou un commentaire a été signalé et attend votre décision.',
          }
        : {
            titre: 'Reported content',
            texte: 'A review or comment was reported and awaits your decision.',
          };
    case 'contenu_retire':
      return fr
        ? {
            titre: 'Publication retirée',
            texte: `Un administrateur a retiré votre publication. Motif : ${g.motif}`,
          }
        : {
            titre: 'Post removed',
            texte: `An administrator removed your post. Reason: ${g.motif}`,
          };
    case 'annonce':
      return { titre: g.titre, texte: g.texte };
  }
}
