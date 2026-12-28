import { randomBytes } from 'node:crypto';
import { Body, Controller, Inject, Injectable, Post } from '@nestjs/common';
import { ErreurMetier, roleRequis, validation } from '../commun/erreurs.js';
import { Base } from '../db/base.js';
import type { DocCuisine } from '../db/collections.js';
import { normaliser } from '../domaine/recherche.js';
import { estAdmin, exiger, Moi, type Identite } from '../commun/identite.js';

/** Types de cuisine qu'un même compte peut ajouter (évite de polluer les filtres). */
export const MAX_CUISINES_AJOUTEES = 20;

const LIBELLE = /^[\p{L}\p{N}][\p{L}\p{M}\p{N} '’&(),./-]*$/u;

/** `Cuisine sénégalaise` → `cuisine-senegalaise`. */
export function codeDepuis(libelle: string): string {
  return normaliser(libelle)
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
}

@Injectable()
export class CuisinesService {
  constructor(@Inject(Base) private readonly base: Base) {}

  /**
   * Ajoute un type de cuisine. S'il existe déjà (accents et majuscules ignorés, en français ou en
   * anglais), renvoie l'existant. Le nouveau type n'apparaît dans les filtres des clients
   * qu'une fois porté par un restaurant validé (voir `RestaurantsService.categories`).
   */
  async ajouter(moi: Identite, corps: unknown) {
    const id = exiger(moi);
    if (!moi.roles.includes('restaurateur') && !estAdmin(moi)) throw roleRequis('restaurateur');
    const c = (typeof corps === 'object' && corps !== null ? corps : {}) as Record<string, unknown>;
    if (typeof c.libelle !== 'string') throw validation({ libelle: 'REQUIS' });
    const saisi = c.libelle.normalize('NFC').trim().replace(/\s+/g, ' ');
    if (saisi.length < 2) throw validation({ libelle: 'TROP_COURT' });
    if (saisi.length > 40) throw validation({ libelle: 'TROP_LONG' });
    if (!LIBELLE.test(saisi) || !/\p{L}/u.test(saisi))
      throw validation({ libelle: 'FORMAT_INVALIDE' });
    const libelle = saisi[0]!.toLocaleUpperCase('fr') + saisi.slice(1);

    const normalise = normaliser(libelle);
    const ligne = await this.base.transaction(async (tx) => {
      // Un ajout à la fois : le plafond et le code libre se vérifient sans course.
      await tx.verrou('cuisines');
      const cuisines = tx.col<DocCuisine>('cuisines');
      const connue = await cuisines.un(
        { $or: [{ fr_normalise: normalise }, { en_normalise: normalise }] },
        { sort: { ordre: 1 } },
      );
      if (connue) return connue;
      if (!estAdmin(moi) && (await cuisines.compter({ cree_par: id })) >= MAX_CUISINES_AJOUTEES)
        throw new ErreurMetier('TROP_DE_CUISINES', 409, { max: MAX_CUISINES_AJOUTEES });
      let code = codeDepuis(libelle) || 'cuisine';
      if (await cuisines.un({ _id: code })) code += `-${randomBytes(3).toString('hex')}`;
      const nouvelle: DocCuisine = {
        _id: code,
        libelle_fr: libelle,
        libelle_en: libelle,
        fr_normalise: normalise,
        en_normalise: normalise,
        ordre: 100,
        cree_par: id,
      };
      await cuisines.inserer(nouvelle);
      return nouvelle;
    });
    return { code: ligne._id, libelle: { fr: ligne.libelle_fr, en: ligne.libelle_en } };
  }
}

@Controller('categories/cuisines')
export class CuisinesController {
  constructor(@Inject(CuisinesService) private readonly cuisines: CuisinesService) {}

  @Post()
  ajouter(@Moi() moi: Identite, @Body() corps: unknown) {
    return this.cuisines.ajouter(moi, corps);
  }
}
