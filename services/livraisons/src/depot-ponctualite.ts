import { Injectable } from '@nestjs/common';
import type { Acces } from '@resto/base-mongo';
import type { IsoDateTime, MontantXaf, MotifExcuse, StatutAvertissement } from '@resto/contracts';
import { Base } from './db/base.js';
import type { DocAvertissement, DocCourse, DocMesure, DocPrime } from './db/collections.js';

/** Objet `Avertissement` de l'OpenAPI ; `livreurId` et `livreurNom` pour l'admin seulement. */
export interface Avertissement {
  id: string;
  commandeId: string;
  /** Retard dont le livreur répond, attente au restaurant déduite. */
  minutes: number;
  statut: StatutAvertissement;
  /** Le livreur peut encore donner une raison. */
  contestable: boolean;
  motif?: MotifExcuse;
  description?: string;
  creeLe: IsoDateTime;
  livreurId?: string;
  livreurNom?: string;
}

export interface Prime {
  id: string;
  montant: MontantXaf;
  livraisons: number;
  statut: DocPrime['statut'];
  creeLe: IsoDateTime;
}

export const avertissementDepuis = (d: DocAvertissement): Avertissement => ({
  id: d._id,
  commandeId: d.commande_id,
  minutes: d.minutes,
  statut: d.statut === 'actif' && d.solde ? 'solde' : d.statut,
  contestable: d.statut === 'actif' && d.conteste_le === null,
  ...(d.motif ? { motif: d.motif } : {}),
  ...(d.description ? { description: d.description } : {}),
  creeLe: d.cree_le.toISOString(),
});

const mesures = (a: Acces) => a.col<DocMesure>('mesures');
const avertissements = (a: Acces) => a.col<DocAvertissement>('avertissements');
const primes = (a: Acces) => a.col<DocPrime>('primes');

/** Livraisons mesurées, avertissements et primes des livreurs. */
@Injectable()
export class DepotPonctualite {
  constructor(private readonly base: Base) {}

  insererMesure(c: Acces, m: DocMesure): Promise<boolean> {
    return mesures(c).insererSiAbsent(m);
  }

  /** Livraisons à l'heure pas encore récompensées. */
  compterALHeure(livreurId: string, a: Acces = this.base.acces): Promise<number> {
    return mesures(a).compter({ livreur_id: livreurId, a_l_heure: true, prime_id: null });
  }

  /** Crée la prime et lui rattache les `prime.livraisons` plus anciennes livraisons à l'heure. */
  async insererPrime(c: Acces, prime: DocPrime) {
    const comptees = await mesures(c).trouver(
      { livreur_id: prime.livreur_id, a_l_heure: true, prime_id: null },
      { sort: { le: 1 }, limit: prime.livraisons, projection: { _id: 1 } },
    );
    await mesures(c).modifierTous(
      { _id: { $in: comptees.map((m) => m._id) } },
      { $set: { prime_id: prime._id } },
    );
    await primes(c).inserer(prime);
  }

  /** Une prime versée le reste, même si un ancien échec arrive après. */
  async suivrePrime(c: Acces, primeId: string, statut: 'verse' | 'bloque') {
    await primes(c).modifier({ _id: primeId, statut: { $ne: 'verse' } }, { $set: { statut } });
  }

  async primesDuLivreur(livreurId: string): Promise<Prime[]> {
    const docs = await primes(this.base.acces).trouver(
      { livreur_id: livreurId },
      { sort: { cree_le: -1 }, limit: 50 },
    );
    return docs.map((p) => ({
      id: p._id,
      montant: p.montant,
      livraisons: p.livraisons,
      statut: p.statut,
      creeLe: p.cree_le.toISOString(),
    }));
  }

  insererAvertissement(c: Acces, d: DocAvertissement): Promise<void> {
    return avertissements(c).inserer(d);
  }

  private filtreActifs(depuis: Date) {
    return { statut: 'actif' as const, solde: false, cree_le: { $gt: depuis } };
  }

  /** Avertissements qui comptent encore, un nombre par livreur. */
  async compterActifs(ids: string[], depuis: Date, a: Acces = this.base.acces) {
    if (ids.length === 0) return new Map<string, number>();
    const lignes = await avertissements(a).agreger<{ _id: string; n: number }>([
      { $match: { livreur_id: { $in: ids }, ...this.filtreActifs(depuis) } },
      { $group: { _id: '$livreur_id', n: { $sum: 1 } } },
    ]);
    return new Map(lignes.map((l) => [l._id, l.n]));
  }

  /** Le livreur est suspendu : ces avertissements ont servi et ne comptent plus après sa réactivation. */
  async solder(c: Acces, livreurId: string) {
    await avertissements(c).modifierTous(
      { livreur_id: livreurId, solde: false },
      { $set: { solde: true } },
    );
  }

  verrouillerAvertissement(c: Acces, id: string): Promise<DocAvertissement | null> {
    return avertissements(c).verrouiller({ _id: id });
  }

  async modifierAvertissement(c: Acces, id: string, champs: Partial<DocAvertissement>) {
    await avertissements(c).modifier({ _id: id }, { $set: champs });
  }

  avertissementsDuLivreur(livreurId: string): Promise<DocAvertissement[]> {
    return avertissements(this.base.acces).trouver(
      { livreur_id: livreurId },
      { sort: { cree_le: -1 }, limit: 50 },
    );
  }

  /** Raisons à examiner d'abord les plus anciennes ; sinon les derniers avertissements. */
  listerAvertissements(contestes: boolean): Promise<DocAvertissement[]> {
    return avertissements(this.base.acces).trouver(contestes ? { statut: 'conteste' } : {}, {
      sort: { cree_le: contestes ? 1 : -1 },
      limit: 200,
    });
  }

  /** Courses acceptées par le livreur, ou qui lui sont proposées, depuis `debut`. */
  compterCourses(c: Acces, livreurId: string, debut: Date): Promise<number> {
    return c.col<DocCourse>('courses').compter({
      livreur_id: livreurId,
      historique: {
        $elemMatch: { nouveau: 'proposee', livreur_id: livreurId, le: { $gte: debut } },
      },
    });
  }
}
