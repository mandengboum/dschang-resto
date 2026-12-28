import { Body, Controller, HttpCode, Post, Req } from '@nestjs/common';
import { ajouterEvenement } from '@resto/base-mongo';
import type { TexteBilingue } from '@resto/contracts';
import type { Request } from 'express';
import { randomUUID } from 'node:crypto';
import { Base } from '../db/base.js';
import type { DocAnnonce } from '../db/collections.js';
import { exigerIdentite, exigerRole } from '../http/identite.js';
import { Verificateur } from '../http/validation.js';

const CIBLES = ['tous', 'client', 'restaurateur', 'livreur'] as const;

function bilingue(v: Verificateur, nom: string, valeur: unknown, max: number): TexteBilingue {
  const o = (typeof valeur === 'object' && valeur !== null ? valeur : {}) as Record<
    string,
    unknown
  >;
  if (typeof valeur !== 'object' || valeur === null) v.invalide(nom, 'objet { fr, en } attendu');
  return { fr: v.texte(`${nom}.fr`, o.fr, max), en: v.texte(`${nom}.en`, o.en, max) };
}

@Controller('admin/annonces')
export class AnnoncesController {
  constructor(private readonly base: Base) {}

  /**
   * Enregistre l'annonce et publie `notifications.annonce.publiee` (outbox, même transaction).
   * Le consommateur de ce même service la distribue ensuite aux utilisateurs connus de la cible.
   */
  @Post()
  @HttpCode(202)
  async publier(@Req() req: Request, @Body() corps: Record<string, unknown> = {}) {
    const identite = exigerIdentite(req);
    exigerRole(identite, 'admin');
    const v = new Verificateur();
    const cible = v.parmi('cible', corps?.cible, CIBLES);
    const titre = bilingue(v, 'titre', corps?.titre, 120);
    const texte = bilingue(v, 'texte', corps?.texte, 1000);
    v.verifier();
    const id = randomUUID();
    await this.base.transaction(async (c) => {
      await c.col<DocAnnonce>('annonces').inserer({
        _id: id,
        admin_id: identite.utilisateurId,
        cible,
        titre_fr: titre.fr,
        titre_en: titre.en,
        texte_fr: texte.fr,
        texte_en: texte.en,
        cree_le: new Date(),
      });
      await ajouterEvenement(
        c,
        'notifications.annonce.publiee',
        { annonceId: id, adminId: identite.utilisateurId, cible, titre },
        req.header('x-request-id') ?? undefined,
      );
    });
    return { id };
  }
}
