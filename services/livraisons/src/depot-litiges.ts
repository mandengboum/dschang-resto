import { Injectable } from '@nestjs/common';
import type { Acces } from '@resto/base-mongo';
import type { MotifReclamation, StatutReclamation, TypeProbleme } from '@resto/contracts';
import { Base } from './db/base.js';
import type { DocCourse, DocProbleme, DocReclamation } from './db/collections.js';
import { finiesEntre } from './depot.js';
import type { Position } from './domaine/distance.js';

export type StatutProbleme = 'attente' | 'resolu' | 'clos' | 'annule';

export interface Probleme {
  type: TypeProbleme;
  statut: StatutProbleme;
  photoUrl: string;
  distanceMetres?: number;
  signaleLe: string;
  echeance: string;
}

export interface Reclamation {
  id: string;
  courseId: string;
  motif: MotifReclamation;
  description?: string;
  photoUrl?: string;
  statut: StatutReclamation;
  reponse?: string;
  remboursee: boolean;
  gainRetire: boolean;
  creeLe: string;
  trancheeLe?: string;
}

/** Livreur « à surveiller » : au moins 3 courses non remises en 30 jours, et plus d'une sur cinq. */
export const SURVEILLANCE = { jours: 30, minimum: 3, part: 0.2 } as const;

function problemeDepuis(r: DocProbleme): Probleme {
  return {
    type: r.type,
    statut: r.statut,
    photoUrl: r.photo_url,
    ...(r.distance_metres !== null ? { distanceMetres: r.distance_metres } : {}),
    signaleLe: r.signale_le.toISOString(),
    echeance: r.echeance.toISOString(),
  };
}

function reclamationDepuis(r: DocReclamation): Reclamation {
  return {
    id: r._id,
    courseId: r.course_id,
    motif: r.motif,
    ...(r.description ? { description: r.description } : {}),
    ...(r.photo_url ? { photoUrl: r.photo_url } : {}),
    statut: r.statut,
    ...(r.reponse ? { reponse: r.reponse } : {}),
    remboursee: r.remboursee,
    gainRetire: r.gain_retire,
    creeLe: r.cree_le.toISOString(),
    ...(r.tranchee_le ? { trancheeLe: r.tranchee_le.toISOString() } : {}),
  };
}

const problemes = (a: Acces) => a.col<DocProbleme>('problemes');
const reclamations = (a: Acces) => a.col<DocReclamation>('reclamations');

/** Problèmes signalés par les livreurs et réclamations des clients. */
@Injectable()
export class DepotLitiges {
  constructor(readonly base: Base) {}

  // ---- Problèmes ----

  async lireProbleme(courseId: string, a: Acces = this.base.acces): Promise<Probleme | null> {
    const doc = await problemes(a).un({ _id: courseId });
    return doc ? problemeDepuis(doc) : null;
  }

  /** Enregistre le problème ; un second signalement (repas pris pendant l'attente) remplace le premier. */
  async enregistrerProbleme(
    c: Acces,
    p: {
      courseId: string;
      livreurId: string;
      clientId: string;
      type: TypeProbleme;
      statut: StatutProbleme;
      photoUrl: string;
      position: Position;
      distanceMetres?: number;
      echeance: Date;
    },
  ) {
    await problemes(c).modifier(
      { _id: p.courseId },
      {
        $set: {
          livreur_id: p.livreurId,
          client_id: p.clientId,
          type: p.type,
          statut: p.statut,
          photo_url: p.photoUrl,
          lat: p.position.lat,
          lng: p.position.lng,
          distance_metres: p.distanceMetres ?? null,
          signale_le: new Date(),
          echeance: p.echeance,
        },
      },
      { upsert: true },
    );
  }

  async changerStatutProbleme(
    c: Acces,
    courseId: string,
    de: StatutProbleme,
    vers: StatutProbleme,
  ) {
    await problemes(c).modifier({ _id: courseId, statut: de }, { $set: { statut: vers } });
  }

  /** Courses dont l'attente est finie. */
  async echues(limite = 50): Promise<string[]> {
    const docs = await problemes(this.base.acces).trouver(
      { statut: 'attente', echeance: { $lte: new Date() } },
      { sort: { echeance: 1 }, limit: limite, projection: { _id: 1 } },
    );
    return docs.map((d) => d._id);
  }

  /** Livraisons non remises retenues contre un client. */
  signalementsClient(clientId: string): Promise<number> {
    return problemes(this.base.acces).compter({ client_id: clientId, statut: 'clos' });
  }

  /** Courses non remises de ces livreurs sur `SURVEILLANCE.jours`, et ceux qui en ont trop. */
  async surveillance(ids: string[]) {
    if (ids.length === 0) return new Map<string, { nonRemises: number; aSurveiller: boolean }>();
    const depuis = new Date(Date.now() - SURVEILLANCE.jours * 86_400_000);
    const lignes = await this.base.acces
      .col<DocCourse>('courses')
      .agreger<{ _id: string; total: number; non_remises: number }>([
        { $match: { livreur_id: { $in: ids }, ...finiesEntre(depuis) } },
        {
          $group: {
            _id: '$livreur_id',
            total: { $sum: 1 },
            non_remises: { $sum: { $cond: [{ $eq: ['$statut', 'non_remise'] }, 1, 0] } },
          },
        },
      ]);
    return new Map(
      lignes.map((r) => [
        r._id,
        {
          nonRemises: r.non_remises,
          aSurveiller:
            r.non_remises >= SURVEILLANCE.minimum && r.non_remises > r.total * SURVEILLANCE.part,
        },
      ]),
    );
  }

  // ---- Réclamations ----

  async lireReclamationDeCourse(courseId: string): Promise<Reclamation | null> {
    const doc = await reclamations(this.base.acces).un({ course_id: courseId });
    return doc ? reclamationDepuis(doc) : null;
  }

  async lireReclamation(id: string, a: Acces = this.base.acces, verrou = false) {
    const doc = verrou
      ? await reclamations(a).verrouiller({ _id: id })
      : await reclamations(a).un({ _id: id });
    return doc ? reclamationDepuis(doc) : null;
  }

  /** `false` si la course a déjà sa réclamation. */
  insererReclamation(
    c: Acces,
    r: {
      id: string;
      courseId: string;
      clientId: string;
      motif: MotifReclamation;
      description?: string;
      photoUrl?: string;
    },
  ): Promise<boolean> {
    return reclamations(c).insererSiAbsent(
      {
        _id: r.id,
        course_id: r.courseId,
        client_id: r.clientId,
        motif: r.motif,
        description: r.description ?? null,
        photo_url: r.photoUrl ?? null,
        statut: 'ouverte',
        reponse: null,
        remboursee: false,
        gain_retire: false,
        cree_le: new Date(),
        tranchee_le: null,
        tranchee_par: null,
      },
      { course_id: r.courseId },
    );
  }

  /** Réclamations, les plus anciennes d'abord tant qu'elles sont ouvertes, sinon les plus récentes. */
  async listerReclamations(statut?: StatutReclamation): Promise<Reclamation[]> {
    const max = 200;
    const docs =
      !statut || statut === 'ouverte'
        ? await reclamations(this.base.acces).trouver(
            { statut: 'ouverte' },
            { sort: { cree_le: 1 }, limit: max },
          )
        : [];
    if (statut !== 'ouverte' && docs.length < max) {
      docs.push(
        ...(await reclamations(this.base.acces).trouver(
          { statut: statut ?? { $ne: 'ouverte' } },
          { sort: { cree_le: -1 }, limit: max - docs.length },
        )),
      );
    }
    return docs.map(reclamationDepuis);
  }

  async trancher(
    c: Acces,
    id: string,
    d: {
      statut: StatutReclamation;
      reponse?: string;
      remboursee: boolean;
      gainRetire: boolean;
      adminId: string;
    },
  ) {
    await reclamations(c).modifier(
      { _id: id },
      {
        $set: {
          statut: d.statut,
          reponse: d.reponse ?? null,
          remboursee: d.remboursee,
          gain_retire: d.gainRetire,
          tranchee_le: new Date(),
          tranchee_par: d.adminId,
        },
      },
    );
  }

  async retirerGain(c: Acces, courseId: string) {
    await c
      .col<DocCourse>('courses')
      .modifier({ _id: courseId }, { $set: { gain_retire: true, modifie_le: new Date() } });
  }

  /** Compte supprimé : ni photo, ni position, ni texte libre ; les décisions et les compteurs restent. */
  async anonymiser(c: Acces, id: string) {
    await problemes(c).modifierTous(
      { $or: [{ client_id: id }, { livreur_id: id }] },
      { $set: { photo_url: '', lat: null, lng: null } },
    );
    await reclamations(c).modifierTous(
      { client_id: id },
      { $set: { description: null, photo_url: null } },
    );
  }
}
