import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import { demarrer, DEMO, evenementAvis, type Contexte } from './aide.js';

let ctx: Contexte;
const http = () => request(ctx.app.getHttpServer());

before(async () => {
  ctx = await demarrer();
});
after(async () => {
  await ctx.fermer();
});

const fiche = async (id: string) => (await http().get(`/restaurants/${id}`)).body;

describe('notes des avis', () => {
  test('sans avis : pas de noteMoyenne, nombreAvis = 0', async () => {
    const f = await fiche(DEMO.campus);
    assert.equal(f.noteMoyenne, undefined);
    assert.equal(f.nombreAvis, 0);
  });

  test('avis.avis.publie : reprend la note et le nombre de l’événement, fiche et liste', async () => {
    const r = await ctx.service.appliquerNoteAvis(
      evenementAvis(DEMO.mamaNdole, 4.33, 3, '2026-12-18T10:00:00Z'),
    );
    assert.equal(r, 'applique');
    const f = await fiche(DEMO.mamaNdole);
    assert.equal(f.noteMoyenne, 4.33);
    assert.equal(f.nombreAvis, 3);
    const liste = await http().get('/restaurants?quartier=marche-a');
    assert.equal(liste.body.elements[0].noteMoyenne, 4.33);
    assert.equal(liste.body.elements[0].nombreAvis, 3);
    const recherche = await http().get('/recherche/plats?q=koki');
    assert.equal(recherche.body.elements[0].restaurant.noteMoyenne, 4.33);
  });

  test('même enveloppe reçue deux fois : appliquée une seule fois', async () => {
    const e = evenementAvis(DEMO.braiseFoto, 5, 1, '2026-12-18T10:00:00Z');
    assert.equal(await ctx.service.appliquerNoteAvis(e), 'applique');
    // Entre-temps, un avis plus récent ; le doublon de l'ancien ne doit pas l'écraser.
    await ctx.service.appliquerNoteAvis(
      evenementAvis(DEMO.braiseFoto, 4, 2, '2026-12-18T11:00:00Z'),
    );
    assert.equal(await ctx.service.appliquerNoteAvis(e), 'doublon');
    assert.equal((await fiche(DEMO.braiseFoto)).noteMoyenne, 4);
  });

  test('événement émis avant le dernier appliqué : ignoré', async () => {
    await ctx.service.appliquerNoteAvis(
      evenementAvis(DEMO.terrasse, 3.5, 4, '2026-12-18T12:00:00Z', 'avis.avis.masque'),
    );
    const r = await ctx.service.appliquerNoteAvis(
      evenementAvis(DEMO.terrasse, 4.2, 5, '2026-12-18T11:59:59Z'),
    );
    assert.equal(r, 'perime');
    const f = await fiche(DEMO.terrasse);
    assert.equal(f.noteMoyenne, 3.5);
    assert.equal(f.nombreAvis, 4);
  });

  test('avis.avis.masque jusqu’à zéro avis : la note disparaît', async () => {
    await ctx.service.appliquerNoteAvis(
      evenementAvis(DEMO.boulangerie, 2, 1, '2026-12-18T10:00:00Z'),
    );
    await ctx.service.appliquerNoteAvis(
      evenementAvis(DEMO.boulangerie, 0, 0, '2026-12-18T10:05:00Z', 'avis.avis.masque'),
    );
    const f = await fiche(DEMO.boulangerie);
    assert.equal(f.noteMoyenne, undefined);
    assert.equal(f.nombreAvis, 0);
  });

  test('restaurant inconnu : sans effet ; charge invalide : refusée', async () => {
    assert.equal(
      await ctx.service.appliquerNoteAvis(
        evenementAvis('10000000-0000-4000-8000-00000000ffff', 4, 1, '2026-12-18T10:00:00Z'),
      ),
      'restaurant_inconnu',
    );
    await assert.rejects(
      ctx.service.appliquerNoteAvis(evenementAvis(DEMO.campus, 6, 1, '2026-12-18T10:00:00Z')),
      { code: 'EVENEMENT_INVALIDE' },
    );
    await assert.rejects(
      ctx.service.appliquerNoteAvis(evenementAvis(DEMO.campus, 4, 1.5, '2026-12-18T10:00:00Z')),
      { code: 'EVENEMENT_INVALIDE' },
    );
  });
});
