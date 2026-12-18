import type { Evenement, Uuid } from '@resto/contracts';
import type { PaiementEnregistre } from '../src/domaine/modele.js';
import {
  CommandesIndisponible,
  ConflitPaiementActif,
  type DepotPaiements,
  type MagasinIdempotence,
  type ReponseEnregistree,
  type ReponseMontant,
  type SourceCommandes,
} from '../src/ports.js';

/** Dépôt en mémoire, mêmes règles que PostgreSQL (un seul paiement actif, finalisation idempotente). */
export class DepotMemoire implements DepotPaiements {
  readonly paiements = new Map<string, PaiementEnregistre>();
  readonly outbox: Evenement[] = [];

  async creer(p: PaiementEnregistre, e: Evenement) {
    if (await this.actifPourCommande(p.commandeId)) throw new ConflitPaiementActif();
    this.paiements.set(p.id, { ...p });
    this.outbox.push(e);
  }
  async lire(id: Uuid) {
    const p = this.paiements.get(id);
    return p ? { ...p } : null;
  }
  async actifPourCommande(commandeId: Uuid) {
    const p = [...this.paiements.values()].find(
      (x) => x.commandeId === commandeId && (x.statut === 'en_attente' || x.statut === 'reussi'),
    );
    return p ? { ...p } : null;
  }
  async definirReference(id: Uuid, ref: string) {
    const p = this.paiements.get(id);
    if (p && !p.referenceAgregateur) p.referenceAgregateur = ref;
  }
  async finaliser(
    id: Uuid,
    ch: { statut: 'reussi' | 'echoue'; raison?: string; referenceAgregateur?: string },
    evenement: (p: PaiementEnregistre) => Evenement,
  ) {
    const p = this.paiements.get(id);
    if (!p || p.statut !== 'en_attente') return false;
    p.statut = ch.statut;
    if (ch.raison) p.raison = ch.raison;
    p.referenceAgregateur ??= ch.referenceAgregateur;
    this.outbox.push(evenement({ ...p }));
    return true;
  }
  async enAttenteDepuis(avant: Date, limite: number) {
    return [...this.paiements.values()]
      .filter((p) => p.statut === 'en_attente' && p.creeLe < avant)
      .slice(0, limite)
      .map((p) => ({ ...p }));
  }
  sujets() {
    return this.outbox.map((e) => e.sujet);
  }
}

export class CommandesFaux implements SourceCommandes {
  readonly commandes = new Map<
    string,
    { clientId: string; reponse: Exclude<ReponseMontant, 'introuvable'> }
  >();
  indisponible = false;
  async montant(commandeId: Uuid, clientId: Uuid): Promise<ReponseMontant> {
    if (this.indisponible) throw new CommandesIndisponible();
    const c = this.commandes.get(commandeId);
    return c && c.clientId === clientId ? c.reponse : 'introuvable';
  }
}

export class IdempotenceMemoire implements MagasinIdempotence {
  readonly entrees = new Map<string, { empreinte: string; reponse?: ReponseEnregistree }>();
  async reserver(cle: string, empreinte: string) {
    const e = this.entrees.get(cle);
    if (!e) {
      this.entrees.set(cle, { empreinte });
      return { etat: 'nouvelle' as const };
    }
    if (e.empreinte !== empreinte || !e.reponse) return { etat: 'conflit' as const };
    return { etat: 'rejeu' as const, reponse: e.reponse };
  }
  async enregistrer(cle: string, empreinte: string, reponse: ReponseEnregistree) {
    this.entrees.set(cle, { empreinte, reponse });
  }
  async liberer(cle: string) {
    this.entrees.delete(cle);
  }
}

export const attendre = (ms: number) => new Promise((ok) => setTimeout(ok, ms));

/** Attend qu'une condition soit vraie (au plus `maxMs`), sans délai fixe fragile en CI. */
export async function attendreQue(condition: () => boolean, maxMs = 5000) {
  const fin = Date.now() + maxMs;
  while (!condition()) {
    if (Date.now() > fin) throw new Error(`condition non remplie après ${maxMs} ms`);
    await attendre(10);
  }
}
