import { AsyncLocalStorage } from 'node:async_hooks';
import type { NextFunction, Request, Response } from 'express';

/** Contexte de la requête HTTP en cours : `X-Request-Id` sert de correlationId aux événements. */
const stockage = new AsyncLocalStorage<{ requestId?: string }>();

export function middlewareContexte(req: Request, _res: Response, suite: NextFunction) {
  const id = req.headers['x-request-id'];
  stockage.run({ requestId: typeof id === 'string' ? id : undefined }, suite);
}

export const requestIdCourant = () => stockage.getStore()?.requestId;
