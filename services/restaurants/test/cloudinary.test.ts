import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash, randomUUID } from 'node:crypto';
import request from 'supertest';
import type { DocAEffacer, DocImage } from '../src/db/collections.js';
import { Cloudinary, lireCompte } from '../src/medias/cloudinary.js';
import { StockageMedias } from '../src/medias/stockage.js';
import { ADMIN, AUTRE_RESTO, CLIENT, demarrer, DEMO, PROPRIO_DEMO, type Contexte } from './aide.js';

const SECRET = 'secret-de-test';
const signature = (p: Record<string, string>) =>
  createHash('sha1')
    .update(
      Object.keys(p)
        .filter((k) => !['file', 'api_key', 'signature'].includes(k))
        .sort()
        .map((k) => `${k}=${p[k]}`)
        .join('&') + SECRET,
    )
    .digest('hex');

/** Faux Cloudinary : range les fichiers par `genre/type/public_id` et vérifie chaque signature. */
const fichiers = new Map<string, Buffer>();
const appels: string[] = [];
let panne = false;
const fauxFetch = (async (entree: string, init?: RequestInit) => {
  const url = new URL(entree);
  appels.push(`${init?.method ?? 'GET'} ${url.host}${url.pathname}`);
  if (panne) return new Response('en panne', { status: 500 });
  if (url.host === 'res.cloudinary.com') {
    const m = /^\/demo\/(\w+)\/upload\/v1\/(.+)\.\w+$/.exec(url.pathname)!;
    const o = fichiers.get(`${m[1]}/upload/${m[2]}`);
    return new Response(o ? new Uint8Array(o) : null, { status: o ? 200 : 404 });
  }
  assert.equal(url.host, 'api.cloudinary.com');
  const [, , cloud, genre, action] = url.pathname.split('/');
  assert.equal(cloud, 'demo');
  const corps = init?.body as FormData | URLSearchParams | undefined;
  const p: Record<string, string> = Object.fromEntries(url.searchParams);
  corps?.forEach((v: unknown, k: string) => {
    if (typeof v === 'string') p[k] = v;
  });
  if (p.api_key !== '123' || p.signature !== signature(p))
    return new Response(null, { status: 401, headers: { 'x-cld-error': 'Invalid Signature' } });
  const cle = `${genre}/${p.type}/${p.public_id}`;
  if (action === 'upload') {
    const f = (corps as FormData).get('file') as Blob;
    fichiers.set(cle, Buffer.from(await f.arrayBuffer()));
    return Response.json({ public_id: p.public_id });
  }
  if (action === 'destroy')
    return Response.json({ result: fichiers.delete(cle) ? 'ok' : 'not found' });
  assert.equal(action, 'download');
  const o = fichiers.get(cle);
  return new Response(o ? new Uint8Array(o) : null, { status: o ? 200 : 404 });
}) as typeof fetch;

let ctx: Contexte;
const http = () => request(ctx.app.getHttpServer());
const purger = () => ctx.app.get(StockageMedias).purger();

before(async () => {
  const compte = lireCompte(`cloudinary://123:${SECRET}@demo`)!;
  ctx = await demarrer({ cloudinary: new Cloudinary(compte, fauxFetch) });
});
after(async () => {
  await ctx.fermer();
});
beforeEach(() => {
  panne = false;
  appels.length = 0;
});

const JPEG = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(700_000, 7)]);
const MP4 = Buffer.concat([Buffer.from('\0\0\0\x18ftypisom', 'latin1'), Buffer.alloc(5000, 1)]);
type Qui = Record<string, string>;
const envoyer = async (privee = false, qui: Qui = PROPRIO_DEMO) => {
  const r = await http()
    .post('/images')
    .set(qui)
    .send({ type: 'image/jpeg', contenu: JPEG.toString('base64'), privee });
  assert.equal(r.status, 201, JSON.stringify(r.body));
  return r.body as { id: string; url: string };
};
const ligne = async (table: 'images' | 'videos', id: string) => {
  const d = await ctx.base.acces.col<DocImage>(table).un({ _id: id });
  return d && { octets: d.octets ?? null, cloudinary_cloud: d.cloudinary_cloud };
};
const aEffacer = async () =>
  (await ctx.base.acces.col<DocAEffacer>('cloudinary_a_effacer').trouver({})).map((d) => d._id);

describe('photos sur Cloudinary', () => {
  test('publique : rien dans MongoDB, adresse inchangée, redirection vers le CDN', async () => {
    const { id, url } = await envoyer();
    assert.equal(url, `/api/v1/images/${id}`);
    assert.deepEqual(await ligne('images', id), { octets: null, cloudinary_cloud: 'demo' });
    assert.deepEqual(await aEffacer(), []);
    const g = await http().get(`/images/${id}`);
    assert.equal(g.status, 302);
    assert.equal(
      g.headers.location,
      `https://res.cloudinary.com/demo/image/upload/v1/dschang-resto/images/${id}.jpg`,
    );
  });

  test('publique lue avec une session : octets relayés, le jeton ne suit pas de redirection', async () => {
    const { id } = await envoyer();
    const g = await http().get(`/images/${id}`).set(CLIENT).buffer(true);
    assert.equal(g.status, 200);
    assert.ok(Buffer.from(g.body).equals(JPEG));
    assert.match(g.headers.vary!, /Authorization/);
  });

  test('privée : accès « authenticated », jamais d’adresse Cloudinary, mêmes droits qu’avant', async () => {
    const { id } = await envoyer(true, CLIENT);
    assert.ok(fichiers.has(`image/authenticated/dschang-resto/images/${id}`));
    assert.ok(!fichiers.has(`image/upload/dschang-resto/images/${id}`));
    appels.length = 0;
    for (const qui of [{}, AUTRE_RESTO]) {
      const g = await http().get(`/images/${id}`).set(qui);
      assert.equal(g.status, 404);
      assert.equal(g.headers.location, undefined);
    }
    assert.deepEqual(appels, [], 'droits vérifiés avant toute lecture');
    for (const qui of [CLIENT, ADMIN]) {
      const g = await http().get(`/images/${id}`).set(qui).buffer(true);
      assert.equal(g.status, 200);
      assert.equal(g.headers['cache-control'], 'private, no-store');
      assert.ok(Buffer.from(g.body).equals(JPEG));
    }
    await assert.rejects(ctx.service.lireImageInterne(id, 0), /IMAGE_INTROUVABLE/);
  });

  test('logo des rapports PDF : lu par morceaux', async () => {
    const { id } = await envoyer();
    const a = await ctx.service.lireImageInterne(id, 0);
    const b = await ctx.service.lireImageInterne(id, 512 * 1024);
    assert.equal(a.taille, JPEG.length);
    const tout = Buffer.concat([a, b].map((m) => Buffer.from(m.contenuBase64, 'base64')));
    assert.ok(tout.equals(JPEG));
  });

  test('Cloudinary en panne : envoi gardé dans MongoDB ; lecture en 503', async () => {
    const avant = await envoyer(true, CLIENT);
    panne = true;
    const { id } = await envoyer();
    const l = await ligne('images', id);
    assert.equal(l!.cloudinary_cloud, null);
    assert.ok(JPEG.equals(l!.octets!.value()));
    assert.equal((await http().get(`/images/${id}`)).status, 200);
    const g = await http().get(`/images/${avant.id}`).set(CLIENT);
    assert.equal(g.status, 503);
    assert.equal(g.body.code, 'SERVICE_INDISPONIBLE');
  });
});

describe('vidéo sur Cloudinary', () => {
  test('redirigée vers le CDN ; remplacée puis effacée', async () => {
    const deposer = () =>
      http().post('/videos').set(PROPRIO_DEMO).set('content-type', 'video/mp4').send(MP4);
    const a = (await deposer().expect(201)).body.id;
    const g = await http().get(`/videos/${a}`).set('range', 'bytes=0-1');
    assert.equal(g.status, 302);
    assert.equal(
      g.headers.location,
      `https://res.cloudinary.com/demo/video/upload/v1/dschang-resto/videos/${a}.mp4`,
    );
    await deposer().expect(201);
    assert.equal(await ligne('videos', a), null);
    await purger();
    assert.ok(!fichiers.has(`video/upload/dschang-resto/videos/${a}`));
  });
});

describe('effacement', () => {
  test('compte supprimé : fichiers effacés de Cloudinary, retentés après une panne', async () => {
    const publique = await envoyer();
    const privee = await envoyer(true);
    await ctx.service.surCompteSupprime({
      id: randomUUID(),
      sujet: 'comptes.utilisateur.supprime',
      version: 1,
      produitLe: new Date().toISOString(),
      donnees: { utilisateurId: DEMO.proprietaire, restaurantIds: [] },
    });
    panne = true;
    await purger();
    assert.ok((await aEffacer()).includes(privee.id), 'gardé pour plus tard');
    panne = false;
    await ctx.base.acces
      .col<DocAEffacer>('cloudinary_a_effacer')
      .modifierTous({}, { $set: { a_partir_de: new Date() } });
    await purger();
    assert.deepEqual(await aEffacer(), []);
    assert.ok(!fichiers.has(`image/upload/dschang-resto/images/${publique.id}`));
    assert.ok(!fichiers.has(`image/authenticated/dschang-resto/images/${privee.id}`));
  });

  test('envoi en cours : pas effacé avant 10 minutes', async () => {
    panne = true;
    const { id } = await envoyer();
    panne = false;
    await purger();
    assert.ok((await aEffacer()).includes(id));
  });
});

test('CLOUDINARY_URL', () => {
  const compte = { cle: '123', secret: 'a_B-9', cloud: 'mon-cloud' };
  assert.deepEqual(lireCompte('cloudinary://123:a_B-9@mon-cloud'), compte);
  assert.deepEqual(lireCompte(' CLOUDINARY_URL=cloudinary://123:a_B-9@mon-cloud\n'), compte);
  assert.equal(lireCompte(undefined), undefined);
  assert.equal(lireCompte(''), undefined);
  assert.throws(
    () => lireCompte('cloudinary://123:<secret>@x'),
    (e: Error) => !e.message.includes('<secret>'),
  );
});
