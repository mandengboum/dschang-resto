import type { StatutAvis } from '@resto/contracts';
import type { Request } from 'express';
import { ErreurMetier, type CodeErreur } from './erreurs.js';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DATE = /^\d{4}-\d{2}-\d{2}$/;
const TELEPHONE = /^\+237[0-9]{9}$/;

export function estUuid(v: unknown): v is string {
  return typeof v === 'string' && UUID.test(v);
}

export function estDateValide(v: string): boolean {
  if (!DATE.test(v)) return false;
  const d = new Date(`${v}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === v;
}

/** Accumule les champs invalides puis lève une seule erreur 400 `VALIDATION`. */
export class Verificateur {
  private readonly champs: Record<string, string> = {};

  invalide(nom: string, raison: string): void {
    this.champs[nom] ??= raison;
  }

  uuid(nom: string, v: unknown): string {
    if (!estUuid(v)) this.invalide(nom, 'uuid attendu');
    // MongoDB compare les identifiants lettre à lettre : toujours en minuscules.
    return String(v).toLowerCase();
  }

  parmi<T extends string>(nom: string, v: unknown, valeurs: readonly T[]): T {
    if (typeof v !== 'string' || !valeurs.includes(v as T)) {
      this.invalide(nom, `une valeur parmi ${valeurs.join(', ')} attendue`);
    }
    return v as T;
  }

  date(nom: string, v: unknown): string {
    if (typeof v !== 'string' || !estDateValide(v)) this.invalide(nom, 'date AAAA-MM-JJ attendue');
    return v as string;
  }

  entier(nom: string, v: unknown, min: number, max: number): number {
    const n = typeof v === 'string' && v.trim() !== '' ? Number(v) : v;
    if (typeof n !== 'number' || !Number.isInteger(n) || n < min || n > max) {
      this.invalide(nom, `entier entre ${min} et ${max} attendu`);
    }
    return n as number;
  }

  texte(nom: string, v: unknown, max: number): string {
    if (typeof v !== 'string' || v.trim() === '' || v.length > max) {
      this.invalide(nom, `texte non vide de ${max} caractères au plus`);
    }
    return typeof v === 'string' ? v.trim() : (v as string);
  }

  texteOptionnel(nom: string, v: unknown, max: number): string | undefined {
    if (v === undefined || v === null) return undefined;
    if (typeof v !== 'string' || v.length > max) {
      this.invalide(nom, `texte de ${max} caractères au plus`);
      return undefined;
    }
    return v.trim() === '' ? undefined : v.trim();
  }

  telephone(nom: string, v: unknown): string {
    if (typeof v !== 'string' || !TELEPHONE.test(v)) this.invalide(nom, 'téléphone +237XXXXXXXXX');
    return v as string;
  }

  nombre(nom: string, v: unknown, min: number, max: number): number {
    if (typeof v !== 'number' || !Number.isFinite(v) || v < min || v > max) {
      this.invalide(nom, `nombre entre ${min} et ${max} attendu`);
    }
    return v as number;
  }

  /** `page` et `taillePage` de l'adresse, avec leurs valeurs par défaut. */
  pagination(q: Record<string, unknown>): { page: number; taillePage: number } {
    return {
      page: q.page === undefined ? 1 : this.entier('page', q.page, 1, 1_000_000),
      taillePage: q.taillePage === undefined ? 20 : this.entier('taillePage', q.taillePage, 1, 50),
    };
  }

  verifier(): void {
    if (Object.keys(this.champs).length > 0) {
      throw new ErreurMetier('VALIDATION', { champs: this.champs });
    }
  }
}

export const STATUTS_MODERATION: readonly StatutAvis[] = ['publie', 'masque'];

export const correlation = (req: Request) => req.header('x-request-id') ?? undefined;
export const corpsObjet = (b: unknown) =>
  (b && typeof b === 'object' ? b : {}) as Record<string, unknown>;

/** Identifiant de l'adresse, en minuscules ; mal formé, il ne désigne rien : 404. */
export function idOu404(id: string, code: CodeErreur): string {
  if (!estUuid(id)) throw new ErreurMetier(code);
  return id.toLowerCase();
}

/** Corps commun des routes `/admin/…/moderation`. */
export function saisieModeration(b: unknown): { statut: StatutAvis; motif: string | undefined } {
  const corps = corpsObjet(b);
  const v = new Verificateur();
  const statut = v.parmi('statut', corps.statut, STATUTS_MODERATION);
  const motif = v.texteOptionnel('motif', corps.motif, 500);
  v.verifier();
  return { statut, motif };
}
