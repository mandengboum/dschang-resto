/** Appel HTTP sortant vers un agrégateur, remplaçable dans les tests (même forme que `fetch`). */
export type AppelHttp = (
  url: string,
  init: { method: string; headers: Record<string, string>; body?: string },
) => Promise<{ status: number; text(): Promise<string> }>;

export const appelFetch: AppelHttp = (url, init) =>
  fetch(url, { ...init, signal: AbortSignal.timeout(10_000) });

/** Appelle l'agrégateur et lit la réponse JSON ; lève une erreur lisible si le statut n'est pas 2xx. */
export async function appelJson(
  http: AppelHttp,
  url: string,
  init: { method: string; headers: Record<string, string>; body?: unknown },
): Promise<Record<string, unknown>> {
  const r = await http(url, {
    method: init.method,
    headers: { accept: 'application/json', ...init.headers },
    ...(init.body !== undefined ? { body: JSON.stringify(init.body) } : {}),
  });
  const texte = await r.text();
  let corps: unknown = {};
  try {
    corps = texte ? JSON.parse(texte) : {};
  } catch {
    corps = { brut: texte.slice(0, 200) };
  }
  if (r.status < 200 || r.status >= 300) {
    throw new Error(
      `${init.method} ${new URL(url).pathname} → ${r.status} ${JSON.stringify(corps).slice(0, 300)}`,
    );
  }
  return typeof corps === 'object' && corps !== null ? (corps as Record<string, unknown>) : {};
}

/** Lit un corps de notification : JSON, ou paramètres `a=1&b=2` (rappel en GET ou formulaire). */
export function lireCorps(corpsBrut: Buffer): Record<string, unknown> | null {
  const texte = corpsBrut.toString('utf8').trim();
  if (!texte) return null;
  if (texte.startsWith('{')) {
    try {
      const o: unknown = JSON.parse(texte);
      return typeof o === 'object' && o !== null ? (o as Record<string, unknown>) : null;
    } catch {
      return null;
    }
  }
  return Object.fromEntries(new URLSearchParams(texte));
}

/** Montant entier XAF depuis un nombre ou une chaîne (« 3500 », « 3500.00 »). */
export function montantEntier(v: unknown): number | undefined {
  const n = typeof v === 'number' ? v : typeof v === 'string' && v.trim() ? Number(v) : NaN;
  return Number.isFinite(n) ? Math.round(n) : undefined;
}

export const chaine = (v: unknown): string | undefined =>
  typeof v === 'string' && v ? v : typeof v === 'number' ? String(v) : undefined;
