import type { CorsOptions } from '@nestjs/common/interfaces/external/cors-options.interface.js';

/**
 * CORS pour l'app web (Flutter web, autre origine que la passerelle).
 * `CORS_ORIGINES` : liste séparée par des virgules (ex. `https://mandengboum.github.io,http://localhost:8080`).
 * Vide ou `*` : toute origine (l'authentification passe par l'en-tête Authorization, pas par cookie).
 */
export function optionsCors(env = process.env): CorsOptions {
  const brut = (env.CORS_ORIGINES ?? '').trim();
  const origines = brut
    .split(',')
    .map((o) => o.trim().replace(/\/+$/, ''))
    .filter(Boolean);
  return {
    origin: !origines.length || origines.includes('*') ? true : origines,
    methods: ['GET', 'POST', 'PATCH', 'PUT', 'DELETE', 'OPTIONS'],
    allowedHeaders: [
      'Authorization',
      'Content-Type',
      'Accept',
      'Accept-Language',
      'Cache-Control',
      'Idempotency-Key',
      'Last-Event-ID',
      'X-Request-Id',
    ],
    exposedHeaders: ['Retry-After', 'X-Request-Id', 'Content-Disposition'],
    maxAge: 600,
  };
}
