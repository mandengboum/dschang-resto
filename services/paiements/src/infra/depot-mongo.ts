import { ajouterEnveloppe, champsEnDouble, type Acces } from '@resto/base-mongo';
import type { Evenement, Uuid } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import type { Base } from '../db/base.js';
import type { DocCommandeClose, DocPaiement, DocRemboursement } from '../db/collections.js';
import type { PaiementEnregistre } from '../domaine/modele.js';
import {
  ConflitPaiementActif,
  type DepotPaiements,
  type Remboursement,
  type SujetInitie,
} from '../ports.js';

function versPaiement(l: DocPaiement): PaiementEnregistre {
  return {
    id: l._id,
    objet: l.objet,
    commandeId: l.commande_id,
    clientId: l.client_id,
    montant: l.montant,
    operateur: l.operateur,
    fournisseur: l.fournisseur,
    statut: l.statut,
    ...(l.raison ? { raison: l.raison } : {}),
    telephoneMasque: l.telephone_masque,
    ...(l.reference_agregateur ? { referenceAgregateur: l.reference_agregateur } : {}),
    creeLe: l.cree_le,
  };
}

const paiements = (a: Acces) => a.col<DocPaiement>('paiements');
const closes = (a: Acces) => a.col<DocCommandeClose>('commandes_closes');
const remboursements = (a: Acces) => a.col<DocRemboursement>('remboursements');

/** Ouvre le remboursement d'un paiement, sauf s'il l'est déjà. */
async function ouvrirRemboursement(tx: Acces, paiementId: Uuid) {
  const maintenant = new Date();
  await remboursements(tx).insererSiAbsent({
    _id: paiementId,
    reference_id: randomUUID(),
    statut: 'a_faire',
    reference_agregateur: null,
    essais: 0,
    raison: null,
    prochain_essai: maintenant,
    cree_le: maintenant,
    modifie_le: maintenant,
  });
}

export class DepotMongo implements DepotPaiements {
  constructor(private readonly base: Base) {}

  async creer(p: PaiementEnregistre, e: Evenement<SujetInitie>) {
    try {
      await this.base.transaction(async (tx) => {
        await paiements(tx).inserer({
          _id: p.id,
          objet: p.objet ?? 'commande',
          commande_id: p.commandeId,
          client_id: p.clientId,
          montant: p.montant,
          operateur: p.operateur,
          fournisseur: p.fournisseur,
          statut: p.statut,
          raison: null,
          telephone_masque: p.telephoneMasque,
          reference_agregateur: null,
          cree_le: p.creeLe,
          modifie_le: new Date(),
        });
        await ajouterEnveloppe(tx, e);
      });
    } catch (err) {
      if (champsEnDouble(err)?.includes('commande_id')) throw new ConflitPaiementActif();
      throw err;
    }
  }

  async lire(id: Uuid) {
    const p = await paiements(this.base.acces).un({ _id: id });
    return p && versPaiement(p);
  }

  async actifPourCommande(commandeId: Uuid) {
    const p = await paiements(this.base.acces).un({
      commande_id: commandeId,
      statut: { $in: ['en_attente', 'reussi'] },
    });
    return p && versPaiement(p);
  }

  async definirReference(id: Uuid, ref: string) {
    await paiements(this.base.acces).modifier(
      { _id: id, reference_agregateur: null },
      { $set: { reference_agregateur: ref, modifie_le: new Date() } },
    );
  }

  finaliser(
    id: Uuid,
    ch: { statut: 'reussi' | 'echoue'; raison?: string; referenceAgregateur?: string },
    evenement: (p: PaiementEnregistre) => Evenement,
  ) {
    return this.base.transaction(async (tx) => {
      // La condition `statut: 'en_attente'` rend le traitement idempotent, même en concurrence.
      const avant = await paiements(tx).verrouiller({ _id: id, statut: 'en_attente' });
      if (!avant) return false;
      const p = await paiements(tx).modifierEtLire(
        { _id: id },
        {
          $set: {
            statut: ch.statut,
            raison: ch.raison ?? null,
            reference_agregateur: avant.reference_agregateur ?? ch.referenceAgregateur ?? null,
            modifie_le: new Date(),
          },
        },
      );
      // Commande déjà refusée ou annulée : l'argent reçu est à rendre.
      if (ch.statut === 'reussi' && (await closes(tx).un({ _id: avant.commande_id })))
        await ouvrirRemboursement(tx, id);
      await ajouterEnveloppe(tx, evenement(versPaiement(p!)));
      return true;
    });
  }

  async enAttenteDepuis(avant: Date, limite: number) {
    const l = await paiements(this.base.acces).trouver(
      { statut: 'en_attente', cree_le: { $lt: avant } },
      { sort: { cree_le: 1 }, limit: limite },
    );
    return l.map(versPaiement);
  }

  /**
   * Le paiement actif est verrouillé avant d'être lu : s'il aboutit au même instant, `finaliser` et `clore`
   * passent l'un après l'autre et le second ouvre le remboursement.
   */
  clore(commandeId: Uuid) {
    return this.base.transaction(async (tx) => {
      await closes(tx).insererSiAbsent({ _id: commandeId, close_le: new Date() });
      const actif = await paiements(tx).verrouiller({
        commande_id: commandeId,
        statut: { $in: ['en_attente', 'reussi'] },
      });
      if (actif?.statut === 'reussi') await ouvrirRemboursement(tx, actif._id);
    });
  }

  async prendreRemboursements(reserveJusque: Date, limite: number): Promise<Remboursement[]> {
    const maintenant = new Date();
    const pris: Remboursement[] = [];
    while (pris.length < limite) {
      // Pris un par un : la date repoussée empêche une autre instance de prendre le même.
      const r = await remboursements(this.base.acces).modifierEtLire(
        { statut: { $in: ['a_faire', 'envoye'] }, prochain_essai: { $lte: maintenant } },
        { $set: { prochain_essai: reserveJusque, modifie_le: maintenant }, $inc: { essais: 1 } },
        { sort: { prochain_essai: 1 } },
      );
      if (!r) break;
      const p = await this.lire(r._id);
      if (!p) throw new Error(`Remboursement ${r._id} sans paiement`);
      pris.push({
        paiement: p,
        referenceId: r.reference_id,
        ...(r.reference_agregateur ? { referenceAgregateur: r.reference_agregateur } : {}),
        essais: r.essais,
      });
    }
    return pris;
  }

  async remboursementEnvoye(paiementId: Uuid, reference: string) {
    await remboursements(this.base.acces).modifier(
      { _id: paiementId, statut: 'a_faire' },
      {
        $set: {
          statut: 'envoye',
          reference_agregateur: reference,
          raison: null,
          modifie_le: new Date(),
        },
      },
    );
  }

  async reporterRemboursement(
    paiementId: Uuid,
    r: { prochainEssai: Date; raison?: string; nouvelleReference?: Uuid },
  ) {
    await remboursements(this.base.acces).modifier(
      { _id: paiementId, statut: { $ne: 'fait' } },
      {
        $set: {
          prochain_essai: r.prochainEssai,
          raison: r.raison ?? null,
          modifie_le: new Date(),
          // Refus confirmé par l'agrégateur : la demande repart de zéro, sous une nouvelle référence.
          ...(r.nouvelleReference
            ? {
                reference_id: r.nouvelleReference,
                reference_agregateur: null,
                statut: 'a_faire' as const,
              }
            : {}),
        },
      },
    );
  }

  terminerRemboursement(paiementId: Uuid, evenement: (p: PaiementEnregistre) => Evenement) {
    return this.base.transaction(async (tx) => {
      const maintenant = new Date();
      const p = await paiements(tx).modifierEtLire(
        { _id: paiementId, statut: 'reussi' },
        { $set: { statut: 'rembourse', modifie_le: maintenant } },
      );
      if (!p) return false;
      await remboursements(tx).modifier(
        { _id: paiementId },
        { $set: { statut: 'fait', raison: null, modifie_le: maintenant } },
      );
      await ajouterEnveloppe(tx, evenement(versPaiement(p)));
      return true;
    });
  }
}
