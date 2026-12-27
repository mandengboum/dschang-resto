import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { deflateSync } from 'node:zlib';
import request from 'supertest';
import { imageUtilisable } from '../src/rapports/image.js';
import { genererRapportPdf } from '../src/rapports/pdf.js';
import { CalculStatistiques } from '../src/rapports/statistiques.js';
import {
  ADMIN,
  AUTRE_PROPRIETAIRE,
  CLIENT,
  demarrer,
  en,
  evenement,
  NDOLE,
  PROPRIETAIRE,
  RESTAURANT,
  VIDER,
  type Contexte,
} from './outils.js';

/** Texte d'un PDF non compressé de pdfkit (chaînes hexadécimales des opérateurs TJ). */
function textePdf(pdf: Buffer): string {
  const brut = pdf.toString('latin1');
  const morceaux: string[] = [];
  for (const [, tableau] of brut.matchAll(/\[([^\]]*)\]\s*TJ/g)) {
    let ligne = '';
    for (const [, hex] of tableau!.matchAll(/<([0-9a-fA-F]*)>/g)) {
      ligne += Buffer.from(hex!, 'hex').toString('latin1');
    }
    morceaux.push(ligne);
  }
  return morceaux.join('\n');
}

const binaire = (res: request.Response, fin: (e: Error | null, b?: Buffer) => void) => {
  const morceaux: Buffer[] = [];
  res.on('data', (c: Buffer) => morceaux.push(c));
  res.on('end', () => fin(null, Buffer.concat(morceaux)));
};

// PNG valide de 1 × 1 pixel transparent.
const PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  'base64',
);
const imagesDans = (pdf: Buffer) => pdf.toString('latin1').match(/\/Subtype \/Image/g)?.length ?? 0;

describe('image du restaurant dans le PDF', () => {
  test('PNG valide accepté ; image abîmée, WebP ou bombe de décompression refusés', () => {
    assert.equal(imageUtilisable(PNG), true);
    assert.equal(imageUtilisable(PNG.subarray(0, 45)), false, 'tronquée');
    const abimee = Buffer.from(PNG);
    abimee.fill(0xff, 41, 54);
    assert.equal(imageUtilisable(abimee), false, 'pixels illisibles');
    assert.equal(imageUtilisable(Buffer.from('RIFF\0\0\0\0WEBPVP8 ', 'latin1')), false);
    assert.equal(
      imageUtilisable(Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(64, 1)])),
      false,
      'faux JPEG',
    );
    const idat = deflateSync(Buffer.alloc(5_000_000));
    const taille = Buffer.alloc(4);
    taille.writeUInt32BE(idat.length);
    const bombe = Buffer.concat([
      PNG.subarray(0, 33),
      taille,
      Buffer.from('IDAT'),
      idat,
      Buffer.alloc(4),
      PNG.subarray(-12),
    ]);
    assert.equal(imageUtilisable(bombe), false, 'plus de pixels que ses dimensions');
  });
});

describe('rapports PDF', () => {
  let ctx: Contexte;
  const http = () => request(ctx.app.getHttpServer());

  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.base.pool.query(VIDER);
    const commandeId = randomUUID();
    ctx.sources.commandes.set(commandeId, {
      id: commandeId,
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      mode: 'sur_place',
      modePaiement: 'especes',
      statut: 'servie',
      sousTotal: 12500,
      fraisLivraison: 0,
      total: 12500,
      lignes: [{ platId: NDOLE, nom: 'Ndolé crevettes', prixUnitaire: 2500, quantite: 5 }],
      creeLe: '2026-12-15T10:00:00Z',
    });
    const d = {
      commandeId,
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      mode: 'sur_place' as const,
    };
    await ctx.projection.appliquer(
      evenement(
        'commandes.commande.creee',
        {
          ...d,
          modePaiement: 'especes',
          sousTotal: 12500,
          fraisLivraison: 0,
          total: 12500,
          commission: 625,
        },
        '2026-12-15T10:00:00Z',
      ),
    );
    await ctx.projection.appliquer(
      evenement(
        'commandes.commande.statut_change',
        { ...d, ancien: 'prete', nouveau: 'servie', parUtilisateurId: PROPRIETAIRE },
        '2026-12-15T10:30:00Z',
      ),
    );
    await ctx.projection.chargerLignes();
  });

  test('PDF lisible : en-tête, période, totaux, jours et plats (FR puis EN)', async () => {
    const stats = await ctx.app
      .get(CalculStatistiques)
      .calculer({ du: '2026-12-14', au: '2026-12-16' }, RESTAURANT);
    const enTete = {
      restaurant: { nom: 'Chez Mama Dschang', quartier: 'Foto' },
      genereLe: new Date('2026-12-17T08:00:00Z'),
    };

    const fr = await genererRapportPdf(stats, enTete, 'fr', { compresser: false });
    assert.equal(fr.subarray(0, 5).toString(), '%PDF-');
    assert.match(fr.subarray(-8).toString(), /%%EOF/);
    const texteFr = textePdf(fr);
    for (const attendu of [
      "Rapport d'activité",
      'Chez Mama Dschang',
      'Foto',
      'Période : 14/12/2026 au 16/12/2026',
      'Généré le 17/12/2026 09:00',
      '12 500 FCFA',
      'Ndolé crevettes',
      '15/12/2026',
      'Plats les plus vendus',
    ]) {
      assert.ok(texteFr.includes(attendu), `« ${attendu} » absent du PDF :\n${texteFr}`);
    }

    const texteEn = textePdf(await genererRapportPdf(stats, enTete, 'en', { compresser: false }));
    for (const attendu of [
      'Activity report',
      'Period : 2026-12-14 to 2026-12-16',
      '12,500 FCFA',
      'Best-selling dishes',
    ]) {
      assert.ok(texteEn.includes(attendu), `« ${attendu} » absent du PDF :\n${texteEn}`);
    }
  });

  test('personnalisé par restaurant, provenance de la plateforme sur chaque page', async () => {
    const stats = await ctx.app
      .get(CalculStatistiques)
      .calculer({ du: '2026-10-01', au: '2026-12-31' }, RESTAURANT);
    const generer = (nom: string, plus: object, langue: 'fr' | 'en') =>
      genererRapportPdf(
        stats,
        {
          restaurant: {
            nom,
            quartier: 'marche-a',
            quartierLibelle: { fr: 'Marché A', en: 'Market A' },
            cuisines: [{ fr: 'Camerounaise', en: 'Cameroonian' }],
            adresse: 'En face de la pharmacie',
            telephone: '+237677000001',
            email: 'contact@exemple.cm',
            ...plus,
          },
          genereLe: new Date(),
        },
        langue,
        { compresser: false },
      );

    const mama = await generer('Chez Mama Dschang', { logo: PNG }, 'fr');
    const texte = textePdf(mama);
    for (const attendu of [
      'Chez Mama Dschang',
      'Camerounaise',
      'En face de la pharmacie, Marché A',
      '+237 677 00 00 01  |  contact@exemple.cm',
    ])
      assert.ok(texte.includes(attendu), `« ${attendu} » absent de :\n${texte}`);
    assert.ok(imagesDans(mama) > 0, 'logo dessiné');

    const pages = Number(/Page 1 \/ (\d+)/.exec(texte)![1]);
    assert.ok(pages > 1);
    const pied = 'Rapport tiré de la plateforme Dschang Saveurs - Chez Mama Dschang';
    assert.equal(texte.split(pied).length - 1, pages, 'provenance au pied de chaque page');

    const autre = await generer('Le Foléré', {}, 'en');
    const texteAutre = textePdf(autre);
    assert.ok(texteAutre.includes('Report generated from the Dschang Saveurs platform'));
    assert.ok(texteAutre.includes('Cameroonian'));
    assert.ok(texteAutre.split('\n').includes('LF'), 'initiales sans logo ni photo');
    assert.ok(!texteAutre.includes('Mama'));
    assert.equal(imagesDans(autre), 0);
  });

  test('logo illisible : la photo de couverture le remplace ; sans image, le rapport sort quand même', async () => {
    const resume = ctx.sources.restaurants.get(RESTAURANT)!;
    const lire = async () =>
      (
        await http()
          .get(`/restaurants/${RESTAURANT}/rapport.pdf?du=2026-12-01&au=2026-12-31`)
          .set(en(PROPRIETAIRE, 'restaurateur'))
          .buffer(true)
          .parse(binaire)
      ).body as Buffer;
    ctx.sources.restaurants.set(RESTAURANT, { ...resume, logoUrl: 'logo', photoUrl: 'photo' });
    try {
      assert.equal(imagesDans(await lire()), 0);
      ctx.sources.images.set('logo', Buffer.from('abîmé'));
      ctx.sources.images.set('photo', PNG);
      assert.ok(imagesDans(await lire()) > 0);
    } finally {
      ctx.sources.restaurants.set(RESTAURANT, resume);
      ctx.sources.images.clear();
    }
  });

  test('366 jours : un PDF de plusieurs pages', async () => {
    const stats = await ctx.app
      .get(CalculStatistiques)
      .calculer({ du: '2026-01-01', au: '2026-12-31' }, null);
    const pdf = await genererRapportPdf(stats, { genereLe: new Date() }, 'fr', {
      compresser: false,
    });
    const texte = textePdf(pdf);
    assert.ok(texte.includes('Toute la plateforme'));
    assert.ok(/Page 1 \/ ([2-9]|\d\d)/.test(texte), 'numéros de page');
    assert.ok(texte.includes('31/12/2026'));
  });

  test('GET /restaurants/{id}/rapport.pdf : propriétaire, application/pdf', async () => {
    const res = await http()
      .get(`/restaurants/${RESTAURANT}/rapport.pdf?du=2026-12-01&au=2026-12-31`)
      .set(en(PROPRIETAIRE, 'restaurateur'))
      .set('Accept-Language', 'en-US,en;q=0.9')
      .buffer(true)
      .parse(binaire);
    assert.equal(res.status, 200);
    assert.equal(res.headers['content-type'], 'application/pdf');
    assert.match(
      res.headers['content-disposition']!,
      /"rapport-chez-mama-dschang-2026-12-01-2026-12-31\.pdf"/,
    );
    assert.equal((res.body as Buffer).subarray(0, 5).toString(), '%PDF-');

    const autre = await http()
      .get(`/restaurants/${RESTAURANT}/rapport.pdf?du=2026-12-01&au=2026-12-31`)
      .set(en(AUTRE_PROPRIETAIRE, 'restaurateur'));
    assert.equal(autre.status, 403);
    assert.equal(autre.body.code, 'NON_PROPRIETAIRE');

    const inconnu = await http()
      .get(`/restaurants/${randomUUID()}/rapport.pdf?du=2026-12-01&au=2026-12-31`)
      .set(en(ADMIN, 'admin'));
    assert.equal(inconnu.status, 404);

    const longue = await http()
      .get(`/restaurants/${RESTAURANT}/rapport.pdf?du=2025-01-01&au=2026-12-31`)
      .set(en(PROPRIETAIRE, 'restaurateur'));
    assert.equal(longue.body.code, 'PERIODE_TROP_LONGUE');
  });

  test('GET /admin/rapport.pdf réservé à l’admin', async () => {
    const res = await http()
      .get('/admin/rapport.pdf?du=2026-12-01&au=2026-12-31')
      .set(en(ADMIN, 'admin'))
      .buffer(true)
      .parse(binaire);
    assert.equal(res.status, 200);
    assert.equal(res.headers['content-type'], 'application/pdf');
    const refuse = await http()
      .get('/admin/rapport.pdf?du=2026-12-01&au=2026-12-31')
      .set(en(PROPRIETAIRE, 'restaurateur'));
    assert.equal(refuse.status, 403);
  });
});
