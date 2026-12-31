import { ajouterEnveloppe, type Acces } from '@resto/base-mongo';
import type { Evenement, Operateur, Uuid } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import type { Base } from '../db/base.js';
import type { DocVersement } from '../db/collections.js';

const versements = (a: Acces) => a.col<DocVersement>('versements');

/** Persistance des gains à envoyer aux livreurs. */
export class DepotVersements {
  constructor(private readonly base: Base) {}

  /** `false` si la course a déjà son versement : un événement reçu deux fois ne paie pas deux fois. */
  creer(d: Evenement<'livraisons.gain.a_verser'>['donnees']): Promise<boolean> {
    const maintenant = new Date();
    return versements(this.base.acces).insererSiAbsent({
      _id: d.courseId,
      commande_id: d.commandeId,
      restaurant_id: d.restaurantId,
      livreur_id: d.livreurId,
      montant: d.montant,
      statut: 'a_faire',
      reference_id: randomUUID(),
      reference_agregateur: null,
      fournisseur: null,
      operateur: null,
      telephone_masque: null,
      essais: 0,
      raison: null,
      signale: false,
      prochain_essai: maintenant,
      cree_le: maintenant,
      modifie_le: maintenant,
    });
  }

  lire(courseId: Uuid) {
    return versements(this.base.acces).un({ _id: courseId });
  }

  /** Réserve un versement dû : la date repoussée empêche une autre instance de prendre le même. */
  prendre(maintenant: Date, reserveJusque: Date): Promise<DocVersement | null> {
    return versements(this.base.acces).modifierEtLire(
      { statut: { $in: ['a_faire', 'envoye'] }, prochain_essai: { $lte: maintenant } },
      { $set: { prochain_essai: reserveJusque, modifie_le: new Date() }, $inc: { essais: 1 } },
      { sort: { prochain_essai: 1 } },
    );
  }

  /** Écrit la destination avant l'appel, pour reprendre au même endroit si la réponse se perd. */
  async preparer(
    courseId: Uuid,
    d: { fournisseur: string; operateur: Operateur; telephoneMasque: string },
  ) {
    await versements(this.base.acces).modifier(
      { _id: courseId, statut: 'a_faire' },
      {
        $set: {
          fournisseur: d.fournisseur,
          operateur: d.operateur,
          telephone_masque: d.telephoneMasque,
          modifie_le: new Date(),
        },
      },
    );
  }

  async envoye(courseId: Uuid, reference: string) {
    await versements(this.base.acces).modifier(
      { _id: courseId, statut: 'a_faire' },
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

  /**
   * Essai raté ou résultat pas encore connu. `refuse` : échec confirmé, l'argent n'est pas parti, la
   * demande repart sous une nouvelle référence. `prevenir` : publié une seule fois par versement.
   */
  async reporter(
    courseId: Uuid,
    r: { prochainEssai: Date; raison?: string; refuse?: boolean; prevenir?: Evenement },
  ) {
    await this.base.transaction(async (tx) => {
      const v = await versements(tx).verrouiller({ _id: courseId, statut: { $ne: 'fait' } });
      if (!v) return;
      const prevenir = r.prevenir && !v.signale;
      await versements(tx).modifier(
        { _id: courseId },
        {
          $set: {
            prochain_essai: r.prochainEssai,
            raison: r.raison ?? null,
            modifie_le: new Date(),
            ...(prevenir ? { signale: true } : {}),
            ...(r.refuse
              ? {
                  statut: 'a_faire' as const,
                  reference_id: randomUUID(),
                  reference_agregateur: null,
                  fournisseur: null,
                }
              : {}),
          },
        },
      );
      if (prevenir) await ajouterEnveloppe(tx, r.prevenir!);
    });
  }

  /** Versement `fait`, avec son événement. `false` si c'était déjà le cas. */
  terminer(courseId: Uuid, evenement: Evenement): Promise<boolean> {
    return this.base.transaction(async (tx) => {
      const n = await versements(tx).modifier(
        { _id: courseId, statut: { $ne: 'fait' } },
        { $set: { statut: 'fait', raison: null, modifie_le: new Date() } },
      );
      if (n === 0) return false;
      await ajouterEnveloppe(tx, evenement);
      return true;
    });
  }
}
