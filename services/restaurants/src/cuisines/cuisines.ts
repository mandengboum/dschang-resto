import { randomBytes } from 'node:crypto';
import { Body, Controller, Inject, Injectable, Post } from '@nestjs/common';
import { BASE, type Base } from '../base/base.js';
import { ErreurMetier, roleRequis, validation } from '../commun/erreurs.js';
import { estAdmin, exiger, Moi, type Identite } from '../commun/identite.js';

/** Types de cuisine qu'un même compte peut ajouter (évite de polluer les filtres). */
export const MAX_CUISINES_AJOUTEES = 20;

const LIBELLE = /^[\p{L}\p{N}][\p{L}\p{M}\p{N} '’&(),./-]*$/u;

/** `Cuisine sénégalaise` → `cuisine-senegalaise`. */
export function codeDepuis(libelle: string): string {
  return libelle
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
}

interface LigneCuisine {
  code: string;
  libelle_fr: string;
  libelle_en: string;
}

@Injectable()
export class CuisinesService {
  constructor(@Inject(BASE) private readonly base: Base) {}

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

    const ligne = await this.base.transaction(async (client) => {
      // Un ajout à la fois : le plafond et le code libre se vérifient sans course.
      await client.query('SELECT pg_advisory_xact_lock(3002, 1)');
      const { rows } = await client.query<LigneCuisine>(
        `SELECT code, libelle_fr, libelle_en FROM cuisines
         WHERE texte_normalise($1) IN (texte_normalise(libelle_fr), texte_normalise(libelle_en))
         ORDER BY ordre LIMIT 1`,
        [libelle],
      );
      if (rows[0]) return rows[0];
      const { rows: n } = await client.query<{ n: number }>(
        'SELECT count(*)::int AS n FROM cuisines WHERE cree_par = $1',
        [id],
      );
      if (!estAdmin(moi) && n[0]!.n >= MAX_CUISINES_AJOUTEES)
        throw new ErreurMetier('TROP_DE_CUISINES', 409, { max: MAX_CUISINES_AJOUTEES });
      let code = codeDepuis(libelle) || 'cuisine';
      const pris = await client.query('SELECT 1 FROM cuisines WHERE code = $1', [code]);
      if (pris.rowCount) code += `-${randomBytes(3).toString('hex')}`;
      const cree = await client.query<LigneCuisine>(
        `INSERT INTO cuisines (code, libelle_fr, libelle_en, ordre, cree_par)
         VALUES ($1, $2, $2, 100, $3) RETURNING code, libelle_fr, libelle_en`,
        [code, libelle, id],
      );
      return cree.rows[0]!;
    });
    return { code: ligne.code, libelle: { fr: ligne.libelle_fr, en: ligne.libelle_en } };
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
