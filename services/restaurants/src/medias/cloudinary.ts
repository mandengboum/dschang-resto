import { createHash } from 'node:crypto';

export type Genre = 'image' | 'video';

/** Fichier d'une ligne `images` ou `videos`. */
export interface Fichier {
  id: string;
  genre: Genre;
  privee: boolean;
}

export interface CompteCloudinary {
  cloud: string;
  cle: string;
  secret: string;
}

/** Dossier de la plateforme dans le compte Cloudinary. */
const DOSSIER = 'dschang-resto';
const API = 'https://api.cloudinary.com/v1_1';
const LIVRAISON = 'https://res.cloudinary.com';

const EXTENSIONS: Record<string, string> = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
  'video/mp4': 'mp4',
  'video/webm': 'webm',
};

const identifiant = (f: Fichier) => `${DOSSIER}/${f.genre}s/${f.id}`;
/** `authenticated` : Cloudinary refuse toute lecture sans signature, l'original compris. */
const acces = (f: Fichier) => (f.privee ? 'authenticated' : 'upload');

/**
 * `cloudinary://cle:secret@cloud`, telle que copiée du tableau de bord (avec ou sans
 * `CLOUDINARY_URL=` devant). Vide : `undefined`. Illisible : erreur, sans jamais citer la valeur.
 */
export function lireCompte(valeur: string | undefined): CompteCloudinary | undefined {
  const v = valeur?.trim().replace(/^CLOUDINARY_URL=/, '');
  if (!v) return undefined;
  const m = /^cloudinary:\/\/(\w+):([\w-]+)@([\w-]+)\/?$/.exec(v);
  if (!m)
    throw new Error('CLOUDINARY_URL illisible, forme attendue : cloudinary://cle:secret@cloud');
  return { cle: m[1]!, secret: m[2]!, cloud: m[3]! };
}

/** Adresse CDN d'un fichier public ; un `.mov` d'iPhone y est converti en MP4. */
export function adressePublique(cloud: string, f: Fichier, type: string): string {
  return `${LIVRAISON}/${cloud}/${f.genre}/upload/v1/${identifiant(f)}.${EXTENSIONS[type]}`;
}

/** API d'envoi de Cloudinary, appelée par le serveur seulement : le secret n'en sort pas. */
export class Cloudinary {
  constructor(
    private readonly compte: CompteCloudinary,
    private readonly http: typeof fetch = fetch,
  ) {}

  get cloud() {
    return this.compte.cloud;
  }

  /** Paramètres triés puis hachés avec le secret (signature version 2 : `&` encodé). */
  private signer(params: Record<string, string>) {
    const p: Record<string, string> = {
      ...params,
      timestamp: String(Math.floor(Date.now() / 1000)),
    };
    const chaine = Object.keys(p)
      .sort()
      .map((k) => `${k}=${p[k]}`.replaceAll('&', '%26'))
      .join('&');
    const signature = createHash('sha1')
      .update(chaine + this.compte.secret)
      .digest('hex');
    return { ...p, api_key: this.compte.cle, signature };
  }

  private async verifier(r: Response, action: string) {
    if (r.ok) return r;
    const detail = r.headers.get('x-cld-error') ?? (await r.text()).slice(0, 200);
    throw new Error(`Cloudinary, ${action} : ${r.status} ${detail}`);
  }

  async envoyer(f: Fichier, octets: Buffer, type: string): Promise<void> {
    const corps = new FormData();
    const params = this.signer({ public_id: identifiant(f), type: acces(f) });
    for (const [k, v] of Object.entries(params)) corps.set(k, v);
    corps.set('file', new Blob([new Uint8Array(octets)], { type }), `${f.id}.${EXTENSIONS[type]}`);
    const r = await this.http(`${API}/${this.cloud}/${f.genre}/upload`, {
      method: 'POST',
      body: corps,
      // En dessous des délais de l'app (30 s pour une photo, 5 min pour une vidéo).
      signal: AbortSignal.timeout(f.genre === 'image' ? 15_000 : 120_000),
    });
    await this.verifier(r, 'envoi');
  }

  /**
   * Octets d'une image. Une image privée passe par une adresse signée, à usage du serveur et valable
   * une minute ; elle n'est jamais donnée à l'app.
   */
  async lire(f: Fichier, type: string): Promise<Buffer> {
    let url = adressePublique(this.cloud, f, type);
    if (f.privee) {
      const params = this.signer({
        public_id: identifiant(f),
        format: EXTENSIONS[type]!,
        type: acces(f),
        expires_at: String(Math.floor(Date.now() / 1000) + 60),
      });
      url = `${API}/${this.cloud}/${f.genre}/download?${new URLSearchParams(params)}`;
    }
    const r = await this.http(url, { signal: AbortSignal.timeout(8_000) });
    await this.verifier(r, 'lecture');
    return Buffer.from(await r.arrayBuffer());
  }

  /** Efface le fichier et ses copies du CDN ; un fichier déjà absent n'est pas une erreur. */
  async effacer(f: Fichier): Promise<void> {
    const r = await this.http(`${API}/${this.cloud}/${f.genre}/destroy`, {
      method: 'POST',
      body: new URLSearchParams(
        this.signer({ public_id: identifiant(f), type: acces(f), invalidate: 'true' }),
      ),
      signal: AbortSignal.timeout(10_000),
    });
    await this.verifier(r, 'effacement');
    const { result } = (await r.json()) as { result?: string };
    if (result !== 'ok' && result !== 'not found')
      throw new Error(`Cloudinary, effacement : ${result}`);
  }
}
