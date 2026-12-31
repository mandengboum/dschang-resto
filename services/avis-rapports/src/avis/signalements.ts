import { Injectable } from '@nestjs/common';
import { ajouterEvenement, type Acces } from '@resto/base-mongo';
import type { MotifSignalement, TypeContenuAvis } from '@resto/contracts';
import { Base } from '../db/base.js';
import type { DocAvis, DocCommentaire, DocNoteLivreur, DocSignalement } from '../db/collections.js';
import { ErreurMetier } from '../http/erreurs.js';
import type { Identite } from '../http/identite.js';

const signalements = (a: Acces) => a.col<DocSignalement>('signalements');

/** Signalements des avis, commentaires et notes de livreurs, à examiner par un admin. */
@Injectable()
export class Signalements {
  constructor(private readonly base: Base) {}

  /** Un contenu retiré ou inconnu, ou la note d'un autre livreur, répond 404. */
  private async exigerContenu(type: TypeContenuAvis, id: string, identite: Identite) {
    const a = this.base.acces;
    if (type === 'avis') {
      if (!(await a.col<DocAvis>('avis').un({ _id: id, statut: 'publie' })))
        throw new ErreurMetier('AVIS_INTROUVABLE');
    } else if (type === 'commentaire') {
      if (!(await a.col<DocCommentaire>('commentaires').un({ _id: id, statut: 'publie' })))
        throw new ErreurMetier('COMMENTAIRE_INTROUVABLE');
    } else {
      // Seul le livreur noté voit le détail d'une note : lui seul peut la contester.
      const n = await a.col<DocNoteLivreur>('notes_livreurs').un({ _id: id, statut: 'publie' });
      if (n?.livreur_id !== identite.utilisateurId) throw new ErreurMetier('NOTE_INTROUVABLE');
    }
  }

  /** Sans effet si la même personne a déjà signalé ce contenu. */
  async signaler(
    identite: Identite,
    type: TypeContenuAvis,
    contenuId: string,
    motif: MotifSignalement,
    correlationId?: string,
  ): Promise<void> {
    await this.exigerContenu(type, contenuId, identite);
    await this.base.transaction(async (c) => {
      await c.verrou(`signalement:${type}:${contenuId}`);
      const dejaOuvert = await signalements(c).un({ type, contenu_id: contenuId, traite: false });
      const nouveau = await signalements(c).insererSiAbsent({
        _id: `${type}:${contenuId}:${identite.utilisateurId}`,
        type,
        contenu_id: contenuId,
        auteur_id: identite.utilisateurId,
        motif,
        traite: false,
        cree_le: new Date(),
      });
      // Une seule alerte aux admins par contenu, même signalé par dix personnes.
      if (nouveau && !dejaOuvert)
        await ajouterEvenement(
          c,
          'avis.contenu.signale',
          { type, contenuId, motif },
          correlationId,
        );
    });
  }

  /** L'admin a décidé (retirer ou garder) : le contenu quitte la liste des signalés. */
  async clore(c: Acces, type: TypeContenuAvis, contenuId: string): Promise<void> {
    await signalements(c).modifierTous({ type, contenu_id: contenuId }, { $set: { traite: true } });
  }

  /** Motifs des signalements non traités, par contenu. */
  async ouverts(type: TypeContenuAvis): Promise<Map<string, MotifSignalement[]>> {
    const r = new Map<string, MotifSignalement[]>();
    for (const s of await signalements(this.base.acces).trouver(
      { type, traite: false },
      { sort: { cree_le: 1 }, limit: 5000 },
    ))
      r.set(s.contenu_id, [...(r.get(s.contenu_id) ?? []), s.motif]);
    return r;
  }
}
