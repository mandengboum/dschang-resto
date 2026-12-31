import { createHmac, timingSafeEqual } from 'node:crypto';
import type {
  DemandePaiement,
  DemandeRemboursement,
  EnTetes,
  FournisseurPaiement,
  NotificationPaiement,
  StatutFournisseur,
} from './fournisseur-paiement.js';
import { appelFetch, appelJson, chaine, lireCorps, montantEntier, type AppelHttp } from './http.js';

export interface OptionsNotchPay {
  /** Clé publique (en-tête `Authorization`) : `pk_test_…` en test, `pk_…` en production. */
  clePublique: string;
  /** Clé privée facultative (en-tête `X-Grant`), exigée par certains comptes. */
  clePrivee?: string;
  /** « Hash key » des webhooks (HMAC-SHA256 du corps brut, en-tête `X-Notch-Signature`). */
  hashWebhook: string;
  urlBase?: string;
  http?: AppelHttp;
}

export const URL_NOTCHPAY = 'https://api.notchpay.co';

/**
 * Notch Pay (solution de repli). Flux : `POST /payments` (référence marchande = paiementId),
 * puis `POST /payments/{reference}` avec le canal `cm.mtn` ou `cm.orange` : le client valide
 * sur son téléphone. Résultat par webhook signé (`payment.complete`, `payment.failed`…)
 * ou par `GET /payments/{reference}`. Le mode test dépend de la clé (`pk_test_…`).
 *
 * Pas de `verser` : la documentation des transferts ne prévoit pas de référence à nous, une réponse perdue
 * pourrait donc payer un livreur deux fois. Avec Notch Pay, les gains des livreurs restent en attente.
 */
export class NotchPay implements FournisseurPaiement {
  readonly nom = 'notchpay';
  private readonly urlBase: string;
  private readonly http: AppelHttp;

  constructor(private readonly o: OptionsNotchPay) {
    if (!o.clePublique || !o.hashWebhook)
      throw new Error('NOTCHPAY_CLE_PUBLIQUE et NOTCHPAY_HASH_WEBHOOK sont requis');
    this.urlBase = (o.urlBase || URL_NOTCHPAY).replace(/\/+$/, '');
    this.http = o.http ?? appelFetch;
  }

  async initier(d: DemandePaiement) {
    const init = await this.appel('POST', '/payments', {
      amount: d.montant,
      currency: 'XAF',
      phone: d.telephone,
      reference: d.paiementId,
      description: `Commande Dschang Saveurs ${d.paiementId.slice(0, 8)}`,
      locked_currency: 'XAF',
      locked_channel: canal(d.operateur),
    });
    const reference = referenceDe(init);
    if (!reference) throw new Error('Notch Pay : réponse sans référence de transaction');
    await this.appel('POST', `/payments/${encodeURIComponent(reference)}`, {
      channel: canal(d.operateur),
      data: { phone: d.telephone },
    });
    return { referenceAgregateur: reference };
  }

  verifierNotification(corpsBrut: Buffer, enTetes: EnTetes): NotificationPaiement | null {
    const sig = enTetes['x-notch-signature'];
    if (typeof sig !== 'string' || !/^[0-9a-f]{64}$/i.test(sig)) return null;
    const attendue = createHmac('sha256', this.o.hashWebhook).update(corpsBrut).digest();
    if (!timingSafeEqual(Buffer.from(sig, 'hex'), attendue)) return null;

    const c = lireCorps(corpsBrut);
    const data = (c?.data ?? {}) as Record<string, unknown>;
    const type = chaine(c?.event) ?? chaine(c?.type) ?? '';
    const statut = type ? statutEvenement(type) : statutNotch(chaine(data.status));
    const paiementId = chaine(data.merchant_reference) ?? chaine(data.trxref);
    const reference = chaine(data.reference) ?? chaine(data.id);
    if (!paiementId || !reference || statut === 'en_attente') return null;
    const montant = montantEntier(data.amount);
    return {
      paiementId,
      referenceAgregateur: reference,
      statut,
      ...(statut === 'echoue'
        ? { raison: type ? type.toUpperCase().replace('.', '_') : 'ECHEC' }
        : {}),
      ...(montant !== undefined ? { montant } : {}),
    };
  }

  async lireStatut(referenceAgregateur: string): Promise<StatutFournisseur> {
    const c = await this.appel('GET', `/payments/${encodeURIComponent(referenceAgregateur)}`);
    const t = (c.transaction ??
      (c.data as Record<string, unknown> | undefined)?.transaction ??
      {}) as Record<string, unknown>;
    const statut = statutNotch(chaine(t.status));
    return statut === 'echoue'
      ? { statut, raison: `NOTCHPAY_${String(t.status).toUpperCase()}` }
      : { statut };
  }

  /**
   * `POST /refunds`, somme rendue sur le moyen de paiement d'origine. La documentation ne promet pas
   * d'idempotence : on reprend d'abord un remboursement déjà créé pour ce paiement et non échoué.
   */
  async rembourser(d: DemandeRemboursement) {
    const paiement = encodeURIComponent(d.referencePaiement);
    const existants = listeRemboursements(await this.appel('GET', `/payments/${paiement}/refunds`));
    const deja = existants.find((r) => r.status !== 'failed');
    const cree =
      deja ??
      (dansData(
        await this.appel('POST', '/refunds', {
          payment: d.referencePaiement,
          amount: d.montant,
          reason: 'Commande refusée ou annulée',
          metadata: { remboursementId: d.remboursementId },
        }),
      ).refund as Record<string, unknown> | undefined);
    const reference = chaine(cree?.id);
    if (!reference) throw new Error('Notch Pay : remboursement sans identifiant');
    return { referenceAgregateur: reference };
  }

  async lireStatutRemboursement(referenceAgregateur: string): Promise<StatutFournisseur> {
    const c = await this.appel('GET', `/refunds/${encodeURIComponent(referenceAgregateur)}`);
    const r = dansData(c).refund as Record<string, unknown> | undefined;
    const statut = statutNotch(chaine(r?.status));
    return statut === 'echoue' ? { statut, raison: 'NOTCHPAY_REFUND_FAILED' } : { statut };
  }

  private appel(methode: string, chemin: string, corps?: unknown) {
    return appelJson(this.http, this.urlBase + chemin, {
      method: methode,
      headers: {
        authorization: this.o.clePublique,
        ...(this.o.clePrivee ? { 'x-grant': this.o.clePrivee } : {}),
        'content-type': 'application/json',
      },
      ...(corps !== undefined ? { body: corps } : {}),
    });
  }
}

const dansData = (c: Record<string, unknown>) => (c.data ?? c) as Record<string, unknown>;

/**
 * La documentation ne montre pas la forme de cette liste. Si on ne la reconnaît pas, on n'envoie
 * rien (erreur journalisée, nouvel essai) plutôt que de risquer un double remboursement.
 */
function listeRemboursements(c: Record<string, unknown>): Record<string, unknown>[] {
  const d = dansData(c);
  const liste = [d, d.refunds, d.items, c.refunds, c.items].find(Array.isArray);
  if (!liste) throw new Error('Notch Pay : liste des remboursements illisible');
  return liste as Record<string, unknown>[];
}

const canal = (operateur: string) => (operateur === 'orange' ? 'cm.orange' : 'cm.mtn');

/** La référence Notch Pay est dans `transaction.reference` (ou `data.payment.reference` selon la version). */
function referenceDe(c: Record<string, unknown>): string | undefined {
  const t = c.transaction as Record<string, unknown> | undefined;
  const d = (c.data as Record<string, unknown> | undefined)?.payment as
    Record<string, unknown> | undefined;
  return chaine(t?.reference) ?? chaine(d?.reference) ?? chaine(c.reference);
}

function statutEvenement(type: string): StatutFournisseur['statut'] {
  if (type === 'payment.complete') return 'reussi';
  if (['payment.failed', 'payment.canceled', 'payment.expired'].includes(type)) return 'echoue';
  return 'en_attente';
}

function statutNotch(s: string | undefined): StatutFournisseur['statut'] {
  if (s === 'complete') return 'reussi';
  if (s === 'failed' || s === 'canceled' || s === 'expired') return 'echoue';
  return 'en_attente';
}
