import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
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
    assert.match(res.headers['content-disposition']!, /rapport-2026-12-01-2026-12-31\.pdf/);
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
