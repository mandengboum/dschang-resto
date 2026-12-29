import { Inject, Injectable } from '@nestjs/common';
import { ajouterEvenement } from '@resto/base-mongo';
import type { CibleCommentaire, MotifSignalement, StatutAvis } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import type { DocCommentaire } from '../db/collections.js';
import { nomAffiche } from '../domaine/avis.js';
import { ErreurMetier } from '../http/erreurs.js';
import { exigerRole, type Identite } from '../http/identite.js';
import { SOURCES, type SourcesExternes } from '../sources/sources.js';
import { LIMITE_ADMIN } from './avis.service.js';
import { DepotCommentaires, type FiltreCommentaires } from './depot-commentaires.js';
import { Signalements } from './signalements.js';

/** Commentaires et réponses par personne et par heure, contre le spam. */
export const MAX_PAR_HEURE = 20;

/** Objet `Commentaire` de l'OpenAPI. */
export interface CommentaireApi {
  id: string;
  restaurantId: string;
  cible: CibleCommentaire;
  platId?: string;
  platNom?: string;
  parentId?: string;
  auteurId: string;
  auteurNom?: string;
  auteurType: 'client' | 'restaurant';
  texte: string;
  statut: StatutAvis;
  modifie: boolean;
  nombreJaime: number;
  jaime: boolean;
  reponses: CommentaireApi[];
  creeLe: string;
  /** Vue admin seulement : motifs des signalements à examiner. */
  signalements?: MotifSignalement[];
}

interface Jaimes {
  nombres: Map<string, number>;
  miens: Set<string>;
}

function versApi(c: DocCommentaire, j?: Jaimes, reponses: DocCommentaire[] = []): CommentaireApi {
  return {
    id: c._id,
    restaurantId: c.restaurant_id,
    cible: c.cible,
    ...(c.plat_id ? { platId: c.plat_id } : {}),
    ...(c.plat_nom ? { platNom: c.plat_nom } : {}),
    ...(c.parent_id ? { parentId: c.parent_id } : {}),
    auteurId: c.auteur_id,
    ...(c.auteur_nom ? { auteurNom: c.auteur_nom } : {}),
    auteurType: c.auteur_type,
    texte: c.texte,
    statut: c.statut as StatutAvis,
    modifie: c.corrige_le !== null,
    nombreJaime: j?.nombres.get(c._id) ?? 0,
    jaime: j?.miens.has(c._id) ?? false,
    reponses: reponses.map((r) => versApi(r, j)),
    creeLe: c.cree_le.toISOString(),
  };
}

@Injectable()
export class CommentairesService {
  constructor(
    private readonly depot: DepotCommentaires,
    private readonly signalements: Signalements,
    @Inject(SOURCES) private readonly sources: SourcesExternes,
  ) {}

  private async gere(identite: Identite, restaurantId: string): Promise<boolean> {
    return (
      identite.roles.includes('restaurateur') &&
      (await this.sources.estProprietaire(restaurantId, identite.utilisateurId))
    );
  }

  /** Commentaires avec leurs réponses ; un lecteur connecté sait aussi ce qu'il aime et s'il peut écrire. */
  async lister(
    restaurantId: string,
    filtre: FiltreCommentaires,
    page: number,
    taillePage: number,
    identite?: Identite,
  ) {
    const moi = identite?.utilisateurId;
    const [{ elements, total }, commande] = await Promise.all([
      this.depot.listerPublies(restaurantId, filtre, page, taillePage),
      // Sans plat ni « livraison » (vue d'ensemble), il n'y a rien à commenter.
      moi && (filtre.platId || filtre.cible === 'livraison')
        ? this.depot.commandeTerminee(moi, restaurantId, filtre)
        : null,
    ]);
    const reponses = await this.depot.reponses(elements.map((c) => c._id));
    const jaimes = await this.depot.jaimes(
      [...elements, ...reponses].map((c) => c._id),
      moi,
    );
    return {
      elements: elements.map((c) =>
        versApi(
          c,
          jaimes,
          reponses.filter((r) => r.parent_id === c._id),
        ),
      ),
      page,
      taillePage,
      total,
      peutCommenter: commande !== null,
    };
  }

  /**
   * Nouveau commentaire (client ayant commandé ce plat, ou reçu une livraison du restaurant), ou réponse :
   * tout compte connecté peut répondre. Une réponse à une réponse rejoint la même conversation.
   */
  async publier(
    identite: Identite,
    restaurantId: string,
    saisie: { texte: string } & (
      { parentId: string } | { cible: CibleCommentaire; platId?: string }
    ),
    correlationId?: string,
  ): Promise<CommentaireApi> {
    const auteurId = identite.utilisateurId;
    const uneHeure = new Date(Date.now() - 3_600_000);
    if ((await this.depot.compterDepuis(auteurId, uneHeure)) >= MAX_PAR_HEURE)
      throw new ErreurMetier('TROP_DE_DEMANDES');

    const gere = await this.gere(identite, restaurantId);
    let parentId: string | null = null;
    let parentAuteurId: string | undefined;
    let cible: CibleCommentaire;
    let platId: string | null;
    let platNom: string | null;
    if ('parentId' in saisie) {
      const vise = await this.depot.lire(saisie.parentId);
      const racine = vise?.parent_id ? await this.depot.lire(vise.parent_id) : vise;
      if (
        vise?.statut !== 'publie' ||
        racine?.statut !== 'publie' ||
        racine.restaurant_id !== restaurantId
      )
        throw new ErreurMetier('COMMENTAIRE_INTROUVABLE');
      parentId = racine._id;
      parentAuteurId = vise.auteur_id;
      ({ cible, plat_id: platId, plat_nom: platNom } = racine);
    } else {
      exigerRole(identite, 'client');
      if (gere) throw new ErreurMetier('PROPRE_RESTAURANT');
      const commande = await this.depot.commandeTerminee(auteurId, restaurantId, saisie);
      if (!commande) throw new ErreurMetier('COMMANDE_REQUISE');
      cible = saisie.cible;
      platId = saisie.platId ?? null;
      platNom = commande.lignes.find((l) => l.plat_id === platId)?.nom ?? null;
    }

    const nom = gere
      ? (await this.sources.resumeRestaurant(restaurantId))?.nom
      : nomAffiche(await this.sources.nomUtilisateur(auteurId));
    const doc: DocCommentaire = {
      _id: randomUUID(),
      restaurant_id: restaurantId,
      cible,
      plat_id: platId,
      plat_nom: platNom,
      parent_id: parentId,
      auteur_id: auteurId,
      auteur_nom: nom ?? null,
      auteur_type: gere ? 'restaurant' : 'client',
      texte: saisie.texte,
      statut: 'publie',
      motif_moderation: null,
      modere_par: null,
      corrige_le: null,
      cree_le: new Date(),
    };
    await this.depot.base.transaction(async (c) => {
      await this.depot.inserer(c, doc);
      await ajouterEvenement(
        c,
        'avis.commentaire.publie',
        {
          commentaireId: doc._id,
          restaurantId,
          auteurId,
          cible,
          ...(platNom ? { platNom } : {}),
          ...(parentAuteurId ? { parentAuteurId } : {}),
          parRestaurant: gere,
        },
        correlationId,
      );
    });
    return versApi(doc);
  }

  /** Commentaire publié de cet auteur ; retiré ou supprimé, il n'existe plus pour lui. */
  private async leSien(identite: Identite, id: string): Promise<DocCommentaire> {
    const c = await this.depot.lire(id);
    if (c?.statut !== 'publie') throw new ErreurMetier('COMMENTAIRE_INTROUVABLE');
    if (c.auteur_id !== identite.utilisateurId) throw new ErreurMetier('NON_AUTEUR');
    return c;
  }

  async corriger(identite: Identite, id: string, texte: string): Promise<CommentaireApi> {
    await this.leSien(identite, id);
    const c = await this.depot.modifier(this.depot.base.acces, id, {
      texte,
      corrige_le: new Date(),
    });
    return versApi(c!, await this.depot.jaimes([id], identite.utilisateurId));
  }

  /** L'auteur retire son commentaire : le texte est effacé et la conversation disparaît. */
  async supprimer(identite: Identite, id: string): Promise<void> {
    await this.leSien(identite, id);
    await this.depot.modifier(this.depot.base.acces, id, { texte: '', statut: 'supprime' });
  }

  async aimer(identite: Identite, id: string, aime: boolean): Promise<void> {
    if ((await this.depot.lire(id))?.statut !== 'publie')
      throw new ErreurMetier('COMMENTAIRE_INTROUVABLE');
    await this.depot.aimer(id, identite.utilisateurId, aime);
  }

  async listerAdmin(identite: Identite, filtre: { statut?: StatutAvis; signales: boolean }) {
    exigerRole(identite, 'admin');
    const motifs = await this.signalements.ouverts('commentaire');
    const docs = await this.depot.listerAdmin(
      {
        ...(filtre.statut ? { statut: filtre.statut } : {}),
        ids: filtre.signales ? [...motifs.keys()] : undefined,
      },
      LIMITE_ADMIN,
    );
    return docs.map((c) => ({ ...versApi(c), signalements: motifs.get(c._id) ?? [] }));
  }

  /** Retirer (motif requis) ou remettre un commentaire. Retirer un commentaire cache aussi ses réponses. */
  async moderer(
    identite: Identite,
    id: string,
    statut: StatutAvis,
    motif: string | undefined,
    correlationId?: string,
  ): Promise<CommentaireApi> {
    exigerRole(identite, 'admin');
    if (statut === 'masque' && !motif) throw new ErreurMetier('MOTIF_REQUIS');
    const doc = await this.depot.base.transaction(async (c) => {
      const avant = await this.depot.lire(id, c);
      if (!avant || avant.statut === 'supprime') throw new ErreurMetier('COMMENTAIRE_INTROUVABLE');
      const apres = await this.depot.modifier(c, id, {
        statut,
        motif_moderation: motif ?? null,
        modere_par: identite.utilisateurId,
      });
      await this.signalements.clore(c, 'commentaire', id);
      if (statut === 'masque' && avant.statut !== 'masque')
        await ajouterEvenement(
          c,
          'avis.contenu.retire',
          {
            type: 'commentaire',
            contenuId: id,
            restaurantId: avant.restaurant_id,
            auteurId: avant.auteur_id,
            motif: motif!,
          },
          correlationId,
        );
      return apres!;
    });
    return versApi(doc);
  }
}
