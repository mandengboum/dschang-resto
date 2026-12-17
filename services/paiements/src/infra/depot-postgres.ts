import type { Evenement, Uuid } from '@resto/contracts';
import type { Pool, PoolClient } from 'pg';
import type { PaiementEnregistre } from '../domaine/modele.js';
import { ConflitPaiementActif, type DepotPaiements, type Outbox } from '../ports.js';

interface Ligne {
  id: string;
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

  async creer(p: PaiementEnregistre, e: Evenement<'paiements.paiement.initie'>) {
    try {
      await this.transaction(async (c) => {
        await c.query(
          `INSERT INTO paiements (id, commande_id, client_id, montant, operateur, fournisseur, statut, telephone_masque, cree_le)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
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
