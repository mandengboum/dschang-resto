import { Logger } from '@nestjs/common';
import type {
  Evenement,
  Operateur,
  TelephoneE164,
  Uuid,
  PrimeLivreur,
  VersementLivreur,
} from '@resto/contracts';
import type { DocVersement } from './db/collections.js';
import { evenement } from './domaine/evenements.js';
import { FORMAT_TELEPHONE, masquerTelephone } from './domaine/telephone.js';
import type { FournisseurPaiement } from './fournisseurs/fournisseur-paiement.js';
import type { DepotVersements } from './infra/depot-versements.js';

export interface CompteLivreur {
  operateur: Operateur;
  numero: TelephoneE164;
}

/** Accès à Livraisons (requête NATS `livraisons.livreur.compte`). */
export interface SourceComptesLivreurs {
  /** `null` : pas de numéro. Lève une erreur si Livraisons ne répond pas. */
  compte(livreurId: Uuid): Promise<CompteLivreur | null>;
}

/** Temps laissé à une instance pour traiter un versement avant qu'une autre le reprenne. */
const RESERVATION_MS = 2 * 60_000;
const REPORT_MIN_MS = 30_000;
const REPORT_MAX_MS = 6 * 60 * 60_000;
/** Numéro pas encore renseigné : revu souvent, le livreur est payé peu après l'avoir ajouté. */
const REPORT_COMPTE_MS = 5 * 60_000;

/**
 * Envoie aux livreurs le gain de leurs courses et leurs primes. Comme un remboursement, un versement n'est jamais
 * abandonné : après une panne ou un refus il est retenté, de plus en plus tard (6 h au plus).
 */
export class VersementsService {
  private readonly logger = new Logger('Versements');

  constructor(
    private readonly depot: DepotVersements,
    private readonly comptes: SourceComptesLivreurs,
    private readonly fournisseurs: Map<string, FournisseurPaiement>,
    private readonly actif: string,
  ) {}

  /** `livraisons.gain.a_verser` : enregistré une fois par course, puis envoyé tout de suite. */
  async surGain(d: Evenement<'livraisons.gain.a_verser'>['donnees']) {
    await this.depot.creer({
      id: d.courseId,
      livreurId: d.livreurId,
      montant: d.montant,
      course: { commandeId: d.commandeId, restaurantId: d.restaurantId },
    });
    await this.traiter();
  }

  /** `livraisons.prime.a_verser` : même chemin que les gains, une fois par prime. */
  async surPrime(d: Evenement<'livraisons.prime.a_verser'>['donnees']) {
    await this.depot.creer({ id: d.primeId, livreurId: d.livreurId, montant: d.montant });
    await this.traiter();
  }

  async traiter(maintenant = new Date(), limite = 20) {
    const reserve = new Date(maintenant.getTime() + RESERVATION_MS);
    for (let i = 0; i < limite; i++) {
      const v = await this.depot.prendre(maintenant, reserve);
      if (!v) return;
      const dans = (ms: number) => new Date(maintenant.getTime() + ms);
      const report = dans(Math.min(REPORT_MIN_MS * 2 ** (v.essais - 1), REPORT_MAX_MS));
      try {
        await this.avancer(v, report, dans(REPORT_COMPTE_MS));
      } catch (e) {
        this.logger.error(`Versement ${v._id} : ${(e as Error).message}, à retenter`);
        await this.depot.reporter(v._id, {
          prochainEssai: report,
          raison: (e as Error).message.slice(0, 300),
        });
      }
    }
  }

  private async avancer(v: DocVersement, report: Date, reportCompte: Date) {
    const nom = v.fournisseur ?? this.actif;
    const f = this.fournisseurs.get(nom);
    if (!f?.verser || !f.lireStatutVersement) throw new Error(`${nom} ne verse pas aux livreurs`);

    let reference = v.reference_agregateur;
    let operateur = v.operateur;
    if (!reference) {
      const compte = await this.comptes.compte(v.livreur_id);
      if (!compte || !FORMAT_TELEPHONE.test(compte.numero)) {
        await this.depot.reporter(v._id, {
          prochainEssai: reportCompte,
          raison: 'COMPTE_MANQUANT',
          prevenir: echec(v, 'COMPTE_MANQUANT'),
        });
        return;
      }
      operateur = compte.operateur;
      await this.depot.preparer(v._id, {
        fournisseur: nom,
        operateur,
        telephoneMasque: masquerTelephone(compte.numero),
      });
      reference = (
        await f.verser({
          referenceId: v.reference_id,
          montant: v.montant,
          operateur,
          telephone: compte.numero,
        })
      ).referenceAgregateur;
      await this.depot.envoye(v._id, reference);
    }

    const s = await f.lireStatutVersement(reference);
    if (s.statut === 'reussi') {
      await this.depot.terminer(v._id, succes(v, operateur!));
    } else if (s.statut === 'echoue') {
      const raison = s.raison ?? 'ECHEC';
      this.logger.error(`Versement ${v._id} refusé : ${raison}, à retenter`);
      await this.depot.reporter(v._id, {
        prochainEssai: report,
        raison,
        refuse: true,
        prevenir: echec(v, raison),
      });
    } else {
      await this.depot.reporter(v._id, { prochainEssai: report });
    }
  }
}

const charge = (v: DocVersement): VersementLivreur => ({
  courseId: v._id,
  commandeId: v.commande_id!,
  livreurId: v.livreur_id,
  montant: v.montant,
});
const chargePrime = (v: DocVersement): PrimeLivreur => ({
  primeId: v._id,
  livreurId: v.livreur_id,
  montant: v.montant,
});

const succes = (v: DocVersement, operateur: Operateur): Evenement =>
  v.nature === 'prime'
    ? evenement('paiements.prime.reussi', { ...chargePrime(v), operateur })
    : evenement('paiements.versement.reussi', { ...charge(v), operateur });
const echec = (v: DocVersement, raison: string): Evenement =>
  v.nature === 'prime'
    ? evenement('paiements.prime.echoue', { ...chargePrime(v), raison })
    : evenement('paiements.versement.echoue', { ...charge(v), raison });
