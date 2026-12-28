import type { Langue, StatutCommande, StatutReservation } from '@resto/contracts';

/** Message prêt à enregistrer dans la boîte et à pousser. */
export interface Message {
  titre: string;
  texte: string;
}

/** Tout ce qu'un type de notification peut afficher ; `restaurant` est le nom, s'il est connu. */
export type Gabarit =
  | { type: 'commande_nouvelle'; mode: string; total: number }
  | { type: 'commande_statut'; restaurant?: string; nouveau: StatutCommande; motif?: string }
  | { type: 'commande_annulee_client' }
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
  | { type: 'collaboration_demandee' }
  | { type: 'collaboration_decidee'; restaurant?: string; acceptee: boolean }
  | { type: 'avis_publie'; note: number }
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
      const base = STATUTS_COMMANDE[g.nouveau]?.[langue] ?? g.nouveau;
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
    case 'annonce':
      return { titre: g.titre, texte: g.texte };
  }
}
