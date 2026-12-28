import type { Evenement, Uuid } from '@resto/contracts';
import type { Pool, PoolClient } from 'pg';
import type { PaiementEnregistre } from '../domaine/modele.js';
import {
  ConflitPaiementActif,
  type DepotPaiements,
  type Outbox,
  type Remboursement,
  type SujetInitie,
} from '../ports.js';

interface Ligne {
  id: string;
  objet: 'commande' | 'reservation';
  commande_id: string;
  client_id: string;
  montant: number;
  operateur: 'mtn' | 'orange';
  fournisseur: string;
  statut: PaiementEnregistre['statut'];
  raison: string | null;
  telephone_masque: string;
  reference_agregateur: string | null;
  cree_le: Date;
}

function versPaiement(l: Ligne): PaiementEnregistre {
  return {
    id: l.id,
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

async function ajouterOutbox(c: PoolClient, e: Evenement) {
  await c.query('INSERT INTO outbox (id, sujet, evenement) VALUES ($1, $2, $3)', [
    e.id,
    e.sujet,
    JSON.stringify(e),
  ]);
}

export class DepotPostgres implements DepotPaiements, Outbox {
  constructor(
    private readonly pool: Pool,
    /** Appelé après chaque écriture dans l'outbox, pour publier sans attendre le prochain tour. */
    private readonly surOutbox: () => void = () => {},
  ) {}

  private async transaction<T>(f: (c: PoolClient) => Promise<T>): Promise<T> {
    const c = await this.pool.connect();
    try {
      await c.query('BEGIN');
      const r = await f(c);
      await c.query('COMMIT');
      return r;
    } catch (e) {
      await c.query('ROLLBACK').catch(() => {});
      throw e;
    } finally {
      c.release();
    }
  }

  async creer(p: PaiementEnregistre, e: Evenement<SujetInitie>) {
    try {
      await this.transaction(async (c) => {
        await c.query(
          `INSERT INTO paiements (id, commande_id, client_id, montant, operateur, fournisseur, statut, telephone_masque, cree_le, objet)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)`,
          [
            p.id,
            p.commandeId,
            p.clientId,
            p.montant,
            p.operateur,
            p.fournisseur,
            p.statut,
            p.telephoneMasque,
            p.creeLe,
            p.objet ?? 'commande',
          ],
        );
        await ajouterOutbox(c, e);
      });
    } catch (err) {
      if ((err as { constraint?: string }).constraint === 'paiements_un_actif_par_commande')
        throw new ConflitPaiementActif();
      throw err;
    }
    this.surOutbox();
  }

  async lire(id: Uuid) {
    const r = await this.pool.query<Ligne>('SELECT * FROM paiements WHERE id = $1', [id]);
    return r.rows[0] ? versPaiement(r.rows[0]) : null;
  }

  async actifPourCommande(commandeId: Uuid) {
    const r = await this.pool.query<Ligne>(
      `SELECT * FROM paiements WHERE commande_id = $1 AND statut IN ('en_attente', 'reussi')`,
      [commandeId],
    );
    return r.rows[0] ? versPaiement(r.rows[0]) : null;
  }

  async definirReference(id: Uuid, ref: string) {
    await this.pool.query(
      'UPDATE paiements SET reference_agregateur = $2, modifie_le = now() WHERE id = $1 AND reference_agregateur IS NULL',
      [id, ref],
    );
  }

  async finaliser(
    id: Uuid,
    ch: { statut: 'reussi' | 'echoue'; raison?: string; referenceAgregateur?: string },
    evenement: (p: PaiementEnregistre) => Evenement,
  ) {
    const fait = await this.transaction(async (c) => {
      // La condition `statut = 'en_attente'` rend le traitement idempotent, même en concurrence.
      const r = await c.query<Ligne>(
        `UPDATE paiements
            SET statut = $2, raison = $3,
                reference_agregateur = COALESCE(reference_agregateur, $4),
                modifie_le = now()
          WHERE id = $1 AND statut = 'en_attente'
        RETURNING *`,
        [id, ch.statut, ch.raison ?? null, ch.referenceAgregateur ?? null],
      );
      if (!r.rows[0]) return false;
      await ajouterOutbox(c, evenement(versPaiement(r.rows[0])));
      return true;
    });
    if (fait) this.surOutbox();
    return fait;
  }

  async enAttenteDepuis(avant: Date, limite: number) {
    const r = await this.pool.query<Ligne>(
      `SELECT * FROM paiements WHERE statut = 'en_attente' AND cree_le < $1 ORDER BY cree_le LIMIT $2`,
      [avant, limite],
    );
    return r.rows.map(versPaiement);
  }

  async clore(commandeId: Uuid) {
    await this.pool.query(
      'INSERT INTO commandes_closes (commande_id) VALUES ($1) ON CONFLICT DO NOTHING',
      [commandeId],
    );
  }

  async prendreRemboursements(reserveJusque: Date, limite: number): Promise<Remboursement[]> {
    await this.pool.query(
      `INSERT INTO remboursements (paiement_id, reference_id)
       SELECT p.id, gen_random_uuid() FROM paiements p JOIN commandes_closes USING (commande_id)
        WHERE p.statut = 'reussi'
       ON CONFLICT DO NOTHING`,
    );
    const r = await this.pool.query<
      Ligne & { reference_id: string; reference_remboursement: string | null; essais: number }
    >(
      `WITH pris AS (
         UPDATE remboursements SET prochain_essai = $1, essais = essais + 1, modifie_le = now()
          WHERE paiement_id IN (
            SELECT paiement_id FROM remboursements
             WHERE statut <> 'fait' AND prochain_essai <= now()
             ORDER BY prochain_essai LIMIT $2 FOR UPDATE SKIP LOCKED)
         RETURNING paiement_id, reference_id, reference_agregateur AS reference_remboursement, essais)
       SELECT p.*, pris.reference_id, pris.reference_remboursement, pris.essais
         FROM pris JOIN paiements p ON p.id = pris.paiement_id`,
      [reserveJusque, limite],
    );
    return r.rows.map((l) => ({
      paiement: versPaiement(l),
      referenceId: l.reference_id,
      ...(l.reference_remboursement ? { referenceAgregateur: l.reference_remboursement } : {}),
      essais: l.essais,
    }));
  }

  async remboursementEnvoye(paiementId: Uuid, reference: string) {
    await this.pool.query(
      `UPDATE remboursements SET statut = 'envoye', reference_agregateur = $2, raison = NULL,
              modifie_le = now() WHERE paiement_id = $1 AND statut = 'a_faire'`,
      [paiementId, reference],
    );
  }

  async reporterRemboursement(
    paiementId: Uuid,
    r: { prochainEssai: Date; raison?: string; nouvelleReference?: Uuid },
  ) {
    await this.pool.query(
      `UPDATE remboursements
          SET prochain_essai = $2, raison = $3, modifie_le = now(),
              reference_id = COALESCE($4, reference_id),
              reference_agregateur = CASE WHEN $4::uuid IS NULL THEN reference_agregateur END,
              statut = CASE WHEN $4::uuid IS NULL THEN statut ELSE 'a_faire' END
        WHERE paiement_id = $1 AND statut <> 'fait'`,
      [paiementId, r.prochainEssai, r.raison ?? null, r.nouvelleReference ?? null],
    );
  }

  async terminerRemboursement(paiementId: Uuid, evenement: (p: PaiementEnregistre) => Evenement) {
    const fait = await this.transaction(async (c) => {
      const r = await c.query<Ligne>(
        `UPDATE paiements SET statut = 'rembourse', modifie_le = now()
          WHERE id = $1 AND statut = 'reussi' RETURNING *`,
        [paiementId],
      );
      if (!r.rows[0]) return false;
      await c.query(
        `UPDATE remboursements SET statut = 'fait', raison = NULL, modifie_le = now()
          WHERE paiement_id = $1`,
        [paiementId],
      );
      await ajouterOutbox(c, evenement(versPaiement(r.rows[0])));
      return true;
    });
    if (fait) this.surOutbox();
    return fait;
  }

  async publierEnAttente(publier: (e: Evenement) => Promise<void>, limite = 50) {
    return this.transaction(async (c) => {
      const r = await c.query<{ id: string; evenement: Evenement }>(
        `SELECT id, evenement FROM outbox WHERE publie_le IS NULL
          ORDER BY cree_le LIMIT $1 FOR UPDATE SKIP LOCKED`,
        [limite],
      );
      for (const l of r.rows) {
        await publier(l.evenement);
        await c.query('UPDATE outbox SET publie_le = now() WHERE id = $1', [l.id]);
      }
      return r.rows.length;
    });
  }
}
