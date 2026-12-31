import { Inject, Injectable } from '@nestjs/common';
import { ajouterEvenement, type Acces, type Filter } from '@resto/base-mongo';
import type { MotifSignalement, StatutAvis } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import { Base } from '../db/base.js';
import type { DocNoteLivreur } from '../db/collections.js';
import { arrondirMoyenne } from '../domaine/avis.js';
import { ErreurMetier } from '../http/erreurs.js';
import { estAdmin, exigerRole, type Identite } from '../http/identite.js';
import { SOURCES, type SourcesExternes } from '../sources/sources.js';
import { LIMITE_ADMIN } from './avis.service.js';
import { Signalements } from './signalements.js';

/** En dessous de cette note, le restaurant doit dire pourquoi : le livreur peut alors répondre à un admin. */
export const NOTE_SANS_EXPLICATION = 3;

const notes = (a: Acces) => a.col<DocNoteLivreur>('notes_livreurs');

/** Objet `NoteLivreur` de l'OpenAPI. */
export interface NoteLivreurApi {
  id: string;
  courseId: string;
  commandeId: string;
  restaurantId: string;
  restaurantNom?: string;
  livreurId: string;
  livreurNom?: string;
  note: number;
  commentaire?: string;
  statut: StatutAvis;
  creeLe: string;
  signalements?: MotifSignalement[];
}

const versApi = (n: DocNoteLivreur): NoteLivreurApi => ({
  id: n._id,
  courseId: n.course_id,
  commandeId: n.commande_id,
  restaurantId: n.restaurant_id,
  ...(n.restaurant_nom ? { restaurantNom: n.restaurant_nom } : {}),
  livreurId: n.livreur_id,
  ...(n.livreur_nom ? { livreurNom: n.livreur_nom } : {}),
  note: n.note,
  ...(n.commentaire ? { commentaire: n.commentaire } : {}),
  statut: n.statut,
  creeLe: n.cree_le.toISOString(),
});

@Injectable()
export class NotesLivreursService {
  constructor(
    private readonly base: Base,
    private readonly signalements: Signalements,
    @Inject(SOURCES) private readonly sources: SourcesExternes,
  ) {}

  private async exigerProprietaire(identite: Identite, restaurantId: string) {
    exigerRole(identite, 'restaurateur', 'admin');
    if (
      !estAdmin(identite) &&
      !(await this.sources.estProprietaire(restaurantId, identite.utilisateurId))
    )
      throw new ErreurMetier('NON_PROPRIETAIRE');
  }

  /** Une note par course, modifiable ; une note retirée par l'admin le reste. */
  async noter(
    identite: Identite,
    courseId: string,
    saisie: { note: number; commentaire?: string },
    correlationId?: string,
  ): Promise<NoteLivreurApi> {
    exigerRole(identite, 'restaurateur');
    const course = await this.sources.lireCourse(courseId);
    if (!course) throw new ErreurMetier('COURSE_INTROUVABLE');
    if (!(await this.sources.estProprietaire(course.restaurantId, identite.utilisateurId)))
      throw new ErreurMetier('NON_PROPRIETAIRE');
    if (!course.livreurId || !['livree', 'non_remise'].includes(course.statut))
      throw new ErreurMetier('COURSE_NON_TERMINEE');
    // Le restaurateur a livré lui-même.
    if (course.livreurId === identite.utilisateurId) throw new ErreurMetier('PROPRE_RESTAURANT');
    const livreurId = course.livreurId;
    const maintenant = new Date();
    const doc = await this.base.transaction(async (c) => {
      const avant = await notes(c).un({ course_id: courseId });
      const n = (await notes(c).modifierEtLire(
        { course_id: courseId },
        {
          $set: {
            note: saisie.note,
            commentaire: saisie.commentaire ?? null,
            auteur_id: identite.utilisateurId,
            modifie_le: maintenant,
          },
          $setOnInsert: {
            _id: randomUUID(),
            commande_id: course.commandeId,
            restaurant_id: course.restaurantId,
            restaurant_nom: course.restaurantNom ?? null,
            livreur_id: livreurId,
            livreur_nom: course.livreurNom ?? null,
            statut: 'publie',
            motif_moderation: null,
            modere_par: null,
            cree_le: maintenant,
          },
        },
        { upsert: true },
      ))!;
      if (n.statut === 'publie' && avant?.note !== n.note)
        await ajouterEvenement(
          c,
          'avis.livreur.note',
          {
            noteId: n._id,
            courseId,
            restaurantId: n.restaurant_id,
            livreurId: n.livreur_id,
            note: n.note,
          },
          correlationId,
        );
      return n;
    });
    return versApi(doc);
  }

  private async resumes(ids: string[]) {
    return (
      await notes(this.base.acces).agreger<{ _id: string; moyenne: number; n: number }>([
        { $match: { livreur_id: { $in: ids }, statut: 'publie' } },
        { $group: { _id: '$livreur_id', moyenne: { $avg: '$note' }, n: { $sum: 1 } } },
      ])
    ).map((r) => ({
      livreurId: r._id,
      noteMoyenne: arrondirMoyenne(r.moyenne),
      nombreNotes: r.n,
    }));
  }

  /** Moyennes seulement, sans les commentaires des autres restaurants. Un livreur jamais noté est absent. */
  moyennes(identite: Identite, ids: string[]) {
    exigerRole(identite, 'restaurateur', 'admin');
    return this.resumes(ids);
  }

  async lesMiennes(identite: Identite) {
    exigerRole(identite, 'livreur');
    const livreurId = identite.utilisateurId;
    const [[resume], elements] = await Promise.all([
      this.resumes([livreurId]),
      this.lister({ livreur_id: livreurId, statut: 'publie' }, 100),
    ]);
    return {
      ...(resume ? { noteMoyenne: resume.noteMoyenne } : {}),
      nombreNotes: resume?.nombreNotes ?? 0,
      elements: elements.map(versApi),
    };
  }

  /** Notes données par ce restaurant, pour les revoir ou les corriger. */
  async duRestaurant(identite: Identite, restaurantId: string) {
    await this.exigerProprietaire(identite, restaurantId);
    return (await this.lister({ restaurant_id: restaurantId }, 200)).map(versApi);
  }

  private lister(filtre: Filter<DocNoteLivreur>, limite: number) {
    return notes(this.base.acces).trouver(filtre, {
      sort: { cree_le: -1, _id: 1 },
      limit: limite,
    });
  }

  async listerAdmin(identite: Identite, filtre: { statut?: StatutAvis; signales: boolean }) {
    exigerRole(identite, 'admin');
    const motifs = await this.signalements.ouverts('note_livreur');
    const docs = await this.lister(
      {
        ...(filtre.statut ? { statut: filtre.statut } : {}),
        ...(filtre.signales ? { _id: { $in: [...motifs.keys()] } } : {}),
      },
      LIMITE_ADMIN,
    );
    return docs.map((n) => ({ ...versApi(n), signalements: motifs.get(n._id) ?? [] }));
  }

  async moderer(
    identite: Identite,
    id: string,
    statut: StatutAvis,
    motif: string | undefined,
    correlationId?: string,
  ): Promise<NoteLivreurApi> {
    exigerRole(identite, 'admin');
    if (statut === 'masque' && !motif) throw new ErreurMetier('MOTIF_REQUIS');
    const doc = await this.base.transaction(async (c) => {
      const avant = await notes(c).un({ _id: id });
      if (!avant) throw new ErreurMetier('NOTE_INTROUVABLE');
      const apres = await notes(c).modifierEtLire(
        { _id: id },
        {
          $set: {
            statut,
            motif_moderation: motif ?? null,
            modere_par: identite.utilisateurId,
            modifie_le: new Date(),
          },
        },
      );
      await this.signalements.clore(c, 'note_livreur', id);
      if (statut === 'masque' && avant.statut !== 'masque')
        await ajouterEvenement(
          c,
          'avis.contenu.retire',
          {
            type: 'note_livreur',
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
