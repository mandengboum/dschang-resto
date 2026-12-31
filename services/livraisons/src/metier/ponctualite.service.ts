import { Injectable } from '@nestjs/common';
import { ajouterEvenement, marquerTraite, type Acces } from '@resto/base-mongo';
import { REGLES_RETARD, reglage, type Evenement, type MotifExcuse } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import {
  avertissementDepuis,
  DepotPonctualite,
  type Avertissement,
  type Prime,
} from '../depot-ponctualite.js';
import { Depot, type Livreur } from '../depot.js';
import { bornesPeriodeLocale, jourLocal } from '../domaine/temps.js';
import { ErreurMetier } from '../http/erreurs.js';
import { exigerRole, type Identite } from '../http/identite.js';

/** Réglages lus à chaque usage ; 0 coupe la prime, la limite ou la suspension. */
const regles = () => ({
  primeLivraisons: reglage(process.env.PRIME_LIVRAISONS, REGLES_RETARD.primeLivraisons),
  primeMontant: reglage(process.env.PRIME_MONTANT, REGLES_RETARD.primeMontant),
  jours: reglage(process.env.AVERTISSEMENT_JOURS, REGLES_RETARD.avertissementJours),
  limite: reglage(process.env.AVERTISSEMENTS_LIMITE, REGLES_RETARD.avertissementsLimite),
  coursesParJour: reglage(process.env.AVERTI_COURSES_PAR_JOUR, REGLES_RETARD.coursesParJour),
  suspension: reglage(
    process.env.AVERTISSEMENTS_SUSPENSION,
    REGLES_RETARD.avertissementsSuspension,
  ),
});

/** Objet `Ponctualite` de l'OpenAPI : ce que le livreur voit de ses primes et avertissements. */
export interface Ponctualite {
  /** Livraisons à l'heure depuis la dernière prime. */
  aLHeure: number;
  /** Livraisons à l'heure demandées pour une prime ; 0 : pas de prime en ce moment. */
  objectif: number;
  montantPrime: number;
  primes: Prime[];
  avertissements: Avertissement[];
  avertissementsActifs: number;
  /** Avertissements qui mènent à la suspension ; 0 : jamais suspendu automatiquement. */
  seuilSuspension: number;
  /** Courses permises par jour, si le nombre est limité. */
  coursesParJour?: number;
}

/**
 * Retards et ponctualité du livreur, d'après `commandes.livraison.mesuree`. Rien n'est jamais retiré de son
 * gain : un grand retard dont il est responsable donne un avertissement, puis moins de courses par jour,
 * puis une suspension que l'admin lève. Une raison valable (pluie, panne…) annule l'avertissement.
 */
@Injectable()
export class PonctualiteService {
  constructor(
    private readonly depot: Depot,
    private readonly ponctualite: DepotPonctualite,
  ) {}

  private depuis = () => new Date(Date.now() - regles().jours * 86_400_000);

  /** Courses par jour permises avec ce nombre d'avertissements ; `undefined` : sans limite. */
  private plafond(actifs: number): number | undefined {
    const r = regles();
    return r.limite > 0 && actifs >= r.limite ? r.coursesParJour : undefined;
  }

  async surLivraisonMesuree(
    e: Evenement<'commandes.livraison.mesuree'>,
  ): Promise<'applique' | 'doublon' | 'ignore'> {
    const d = e.donnees;
    return this.depot.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      const livreur = await this.depot.lireLivreur(d.livreurId, c, true);
      if (!livreur) return 'ignore';
      const le = new Date(e.produitLe);
      const nouvelle = await this.ponctualite.insererMesure(c, {
        _id: d.courseId,
        commande_id: d.commandeId,
        livreur_id: livreur.id,
        minutes: d.minutes,
        livreur_minutes: d.livreurMinutes,
        a_l_heure: d.livreurMinutes === 0,
        prime_id: null,
        le,
      });
      if (!nouvelle) return 'doublon';
      if (d.livreurMinutes === 0) await this.recompenser(c, livreur.id, e.correlationId);
      if (d.responsable === 'livreur') {
        await this.ponctualite.insererAvertissement(c, {
          _id: d.courseId,
          commande_id: d.commandeId,
          livreur_id: livreur.id,
          minutes: d.livreurMinutes,
          statut: 'actif',
          solde: false,
          motif: null,
          description: null,
          conteste_le: null,
          tranche_le: null,
          tranche_par: null,
          cree_le: new Date(),
        });
        const { actifs, suspendu } = await this.sanctionner(c, livreur, e.correlationId);
        const coursesParJour = suspendu ? undefined : this.plafond(actifs);
        const { suspension } = regles();
        await ajouterEvenement(
          c,
          'livraisons.avertissement.donne',
          {
            avertissementId: d.courseId,
            commandeId: d.commandeId,
            livreurId: livreur.id,
            minutes: d.livreurMinutes,
            ...(suspension > 0
              ? { restants: suspendu ? 0 : Math.max(1, suspension - actifs) }
              : {}),
            ...(coursesParJour !== undefined ? { coursesParJour } : {}),
          },
          e.correlationId,
        );
      }
      return 'applique';
    });
  }

  private async recompenser(c: Acces, livreurId: string, correlationId?: string) {
    const { primeLivraisons: livraisons, primeMontant: montant } = regles();
    if (livraisons === 0 || montant === 0) return;
    if ((await this.ponctualite.compterALHeure(livreurId, c)) < livraisons) return;
    const primeId = randomUUID();
    await this.ponctualite.insererPrime(c, {
      _id: primeId,
      livreur_id: livreurId,
      montant,
      livraisons,
      statut: 'en_cours',
      cree_le: new Date(),
    });
    await ajouterEvenement(
      c,
      'livraisons.prime.a_verser',
      { primeId, livreurId, montant, livraisons },
      correlationId,
    );
  }

  /** Paiements a versé la prime, ou n'a pas pu : numéro manquant ou refusé. */
  async surPrime(
    e: Evenement<'paiements.prime.reussi'> | Evenement<'paiements.prime.echoue'>,
  ): Promise<'applique' | 'doublon'> {
    return this.depot.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      const statut = e.sujet === 'paiements.prime.reussi' ? 'verse' : 'bloque';
      await this.ponctualite.suivrePrime(c, e.donnees.primeId, statut);
      return 'applique';
    });
  }

  /** Suspend le livreur validé qui a trop d'avertissements actifs. */
  private async sanctionner(c: Acces, l: Livreur, correlationId?: string) {
    const actifs = (await this.ponctualite.compterActifs([l.id], this.depuis(), c)).get(l.id) ?? 0;
    const { suspension } = regles();
    if (suspension === 0 || actifs < suspension || l.statut !== 'valide') {
      return { actifs, suspendu: false };
    }
    await this.depot.changerStatutLivreur(
      c,
      l.id,
      'suspendu',
      `${actifs} livraisons en grand retard`,
    );
    await this.ponctualite.solder(c, l.id);
    await ajouterEvenement(
      c,
      'livraisons.livreur.statut_change',
      { livreurId: l.id, ancien: l.statut, nouveau: 'suspendu' },
      correlationId,
    );
    return { actifs, suspendu: true };
  }

  /** Avant de proposer une course : 409 `LIVREUR_LIMITE` si ses courses du jour sont épuisées. */
  async exigerSousLimite(c: Acces, livreurId: string) {
    const actifs = (await this.ponctualite.compterActifs([livreurId], this.depuis(), c)).get(
      livreurId,
    );
    const plafond = this.plafond(actifs ?? 0);
    if (plafond === undefined) return;
    const jour = jourLocal(new Date());
    const { debut } = bornesPeriodeLocale(jour, jour);
    if ((await this.ponctualite.compterCourses(c, livreurId, debut)) >= plafond) {
      throw new ErreurMetier('LIVREUR_LIMITE', { coursesParJour: plafond });
    }
  }

  /** Pour les listes du restaurateur et de l'admin. */
  async suivi(
    ids: string[],
  ): Promise<Map<string, { avertissements: number; coursesParJour?: number }>> {
    const actifs = await this.ponctualite.compterActifs(ids, this.depuis());
    return new Map(
      [...actifs].map(([id, n]) => {
        const coursesParJour = this.plafond(n);
        return [
          id,
          { avertissements: n, ...(coursesParJour !== undefined ? { coursesParJour } : {}) },
        ];
      }),
    );
  }

  // ---- Livreur ----

  async pourLivreur(identite: Identite): Promise<Ponctualite> {
    const l = await this.depot.lireLivreur(identite.utilisateurId);
    if (!l) throw new ErreurMetier('LIVREUR_INTROUVABLE');
    const r = regles();
    const [aLHeure, primes, avertissements, actifs] = await Promise.all([
      this.ponctualite.compterALHeure(l.id),
      this.ponctualite.primesDuLivreur(l.id),
      this.ponctualite.avertissementsDuLivreur(l.id),
      this.ponctualite.compterActifs([l.id], this.depuis()),
    ]);
    const n = actifs.get(l.id) ?? 0;
    const coursesParJour = this.plafond(n);
    return {
      aLHeure,
      objectif: r.primeMontant === 0 ? 0 : r.primeLivraisons,
      montantPrime: r.primeMontant,
      primes,
      avertissements: avertissements.map(avertissementDepuis),
      avertissementsActifs: n,
      seuilSuspension: r.suspension,
      ...(coursesParJour !== undefined ? { coursesParJour } : {}),
    };
  }

  /** Le livreur explique son retard, une seule fois ; l'avertissement ne compte plus jusqu'à la réponse. */
  async contester(
    identite: Identite,
    id: string,
    d: { motif: MotifExcuse; description?: string },
    correlationId?: string,
  ): Promise<Avertissement> {
    return this.depot.base.transaction(async (c) => {
      const a = await this.ponctualite.verrouillerAvertissement(c, id);
      if (!a || a.livreur_id !== identite.utilisateurId) {
        throw new ErreurMetier('AVERTISSEMENT_INTROUVABLE');
      }
      if (!avertissementDepuis(a).contestable) throw new ErreurMetier('AVERTISSEMENT_FERME');
      const champs = {
        statut: 'conteste' as const,
        motif: d.motif,
        description: d.description ?? null,
        conteste_le: new Date(),
      };
      await this.ponctualite.modifierAvertissement(c, id, champs);
      await ajouterEvenement(
        c,
        'livraisons.avertissement.conteste',
        {
          avertissementId: id,
          commandeId: a.commande_id,
          livreurId: a.livreur_id,
          motif: d.motif,
        },
        correlationId,
      );
      return avertissementDepuis({ ...a, ...champs });
    });
  }

  // ---- Admin ----

  async lister(identite: Identite, contestes: boolean): Promise<Avertissement[]> {
    exigerRole(identite, 'admin');
    const docs = await this.ponctualite.listerAvertissements(contestes);
    const noms = new Map<string, string>();
    for (const id of new Set(docs.map((d) => d.livreur_id))) {
      const l = await this.depot.lireLivreur(id);
      if (l) noms.set(id, l.nom);
    }
    return docs.map((d) => ({
      ...avertissementDepuis(d),
      livreurId: d.livreur_id,
      ...(noms.has(d.livreur_id) ? { livreurNom: noms.get(d.livreur_id)! } : {}),
    }));
  }

  /** `annuler` : raison acceptée. Sinon l'avertissement compte de nouveau, et peut suspendre le livreur. */
  async trancher(
    identite: Identite,
    id: string,
    annuler: boolean,
    correlationId?: string,
  ): Promise<Avertissement> {
    exigerRole(identite, 'admin');
    return this.depot.base.transaction(async (c) => {
      const a = await this.ponctualite.verrouillerAvertissement(c, id);
      if (!a) throw new ErreurMetier('AVERTISSEMENT_INTROUVABLE');
      // L'admin peut aussi annuler un avertissement que le livreur n'a pas contesté.
      if (a.statut === 'annule' || (a.statut === 'actif' && !annuler)) {
        throw new ErreurMetier('AVERTISSEMENT_FERME');
      }
      const champs = {
        statut: annuler ? ('annule' as const) : ('actif' as const),
        tranche_le: new Date(),
        tranche_par: identite.utilisateurId,
      };
      await this.ponctualite.modifierAvertissement(c, id, champs);
      const l = await this.depot.lireLivreur(a.livreur_id, c, true);
      if (l && !annuler) await this.sanctionner(c, l, correlationId);
      await ajouterEvenement(
        c,
        'livraisons.avertissement.tranche',
        {
          avertissementId: id,
          commandeId: a.commande_id,
          livreurId: a.livreur_id,
          annule: annuler,
        },
        correlationId,
      );
      return {
        ...avertissementDepuis({ ...a, ...champs }),
        livreurId: a.livreur_id,
        ...(l ? { livreurNom: l.nom } : {}),
      };
    });
  }
}
