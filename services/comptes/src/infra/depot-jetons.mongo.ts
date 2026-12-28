import { Injectable } from '@nestjs/common';
import { Base } from '../db/base.js';
import type { DocJeton, DocUtilisateur } from '../db/collections.js';
import type { DepotJetons, JetonRafraichissement } from '../domaine/modele.js';

@Injectable()
export class DepotJetonsMongo implements DepotJetons {
  constructor(private readonly base: Base) {}

  private get jetons() {
    return this.base.acces.col<DocJeton>('jetons_rafraichissement');
  }

  /** Le compte est verrouillé : aucun jeton ne peut survivre à une suppression faite au même instant. */
  async enregistrer(j: JetonRafraichissement & { hash: string }) {
    await this.base.transaction(async (tx) => {
      const compte = await tx
        .col<DocUtilisateur>('utilisateurs')
        .verrouiller({ _id: j.utilisateurId });
      if (!compte) throw new Error('Jeton refusé : compte inexistant');
      await tx.col<DocJeton>('jetons_rafraichissement').inserer({
        _id: j.id,
        utilisateur_id: j.utilisateurId,
        famille_id: j.familleId,
        hash: j.hash,
        expire_le: j.expireLe,
        utilise_le: null,
        revoque_le: null,
        cree_le: new Date(),
      });
    });
  }

  async parHash(hash: string): Promise<JetonRafraichissement | null> {
    const l = await this.jetons.un({ hash });
    if (!l) return null;
    return {
      id: l._id,
      utilisateurId: l.utilisateur_id,
      familleId: l.famille_id,
      expireLe: l.expire_le,
      ...(l.utilise_le && { utiliseLe: l.utilise_le }),
      ...(l.revoque_le && { revoqueLe: l.revoque_le }),
    };
  }

  async consommer(id: string, le: Date) {
    return (
      (await this.jetons.modifier({ _id: id, utilise_le: null }, { $set: { utilise_le: le } })) ===
      1
    );
  }

  async revoquerUtilisateur(utilisateurId: string, le: Date) {
    await this.jetons.modifierTous(
      { utilisateur_id: utilisateurId, revoque_le: null },
      { $set: { revoque_le: le } },
    );
  }

  async revoquerFamille(familleId: string, le: Date) {
    await this.jetons.modifierTous(
      { famille_id: familleId, revoque_le: null },
      { $set: { revoque_le: le } },
    );
  }
}
