import { ErreurMetier } from './erreurs.js';
import { estDateValide, versMinutes } from '../domaine/temps.js';

/** Même format que le schéma `Telephone` du contrat. */
const TELEPHONE = /^\+237[0-9]{9}$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function estUuid(v: unknown): v is string {
  return typeof v === 'string' && UUID.test(v);
}

/** Accumule les champs invalides puis lève une seule erreur 400 `VALIDATION`. */
export class Verificateur {
  private readonly champs: Record<string, string> = {};

  uuid(nom: string, v: unknown): string {
    if (!estUuid(v)) this.champs[nom] = 'uuid attendu';
    // MongoDB compare les identifiants lettre à lettre : toujours en minuscules.
    return String(v).toLowerCase();
  }

  uuidOptionnel(nom: string, v: unknown): string | undefined {
    return v === undefined || v === null ? undefined : this.uuid(nom, v);
  }

  date(nom: string, v: unknown): string {
    if (typeof v !== 'string' || !estDateValide(v)) this.champs[nom] = 'date AAAA-MM-JJ attendue';
    return v as string;
  }

  heure(nom: string, v: unknown): string {
    if (typeof v !== 'string' || versMinutes(v) === undefined)
      this.champs[nom] = 'heure HH:MM attendue';
    return v as string;
  }

  entier(nom: string, v: unknown, min: number, max: number): number {
    const n = typeof v === 'string' && v.trim() !== '' ? Number(v) : v;
    if (typeof n !== 'number' || !Number.isInteger(n) || n < min || n > max) {
      this.champs[nom] = `entier entre ${min} et ${max} attendu`;
    }
    return n as number;
  }

  texte(nom: string, v: unknown, max: number): string {
    if (typeof v !== 'string' || v.trim() === '' || v.length > max) {
      this.champs[nom] = `texte de 1 à ${max} caractères attendu`;
      return '';
    }
    return v.trim();
  }

  telephone(nom: string, v: unknown): string {
    if (typeof v !== 'string' || !TELEPHONE.test(v)) this.champs[nom] = 'téléphone +237… attendu';
    return v as string;
  }

  texteOptionnel(nom: string, v: unknown, max: number): string | undefined {
    if (v === undefined || v === null) return undefined;
    if (typeof v !== 'string' || v.length > max)
      this.champs[nom] = `texte de ${max} caractères au plus`;
    return v as string;
  }

  verifier(): void {
    if (Object.keys(this.champs).length > 0) {
      throw new ErreurMetier('VALIDATION', { champs: this.champs });
    }
  }
}
