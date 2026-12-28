import { after, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { VERSION_CONDITIONS, type Evenement } from '@resto/contracts';
import request from 'supertest';
import { monterEnMemoire } from './montage.js';

let m: Awaited<ReturnType<typeof monterEnMemoire>>;
const http = () => request(m.app.getHttpServer());
beforeEach(async () => {
  await m?.app.close();
  m = await monterEnMemoire();
});
after(async () => m?.app.close());

const TEL = '+237690000071';
const inscription = {
  email: 'awa@exemple.cm',
  motDePasse: 'motdepasse-1',
  nom: 'Awa',
  telephone: TEL,
};
async function inscrire() {
  const r = await http()
    .post('/auth/inscription')
    .send({ ...inscription, conditionsVersion: VERSION_CONDITIONS });
  assert.equal(r.status, 201, JSON.stringify(r.body));
  return r.body as {
    utilisateur: { id: string; conditionsVersion?: string };
    jetonRafraichissement: string;
  };
}

describe('conditions à la création du compte', () => {
  test('inscription sans accord, ou pour une ancienne version : 400, aucun compte créé', async () => {
    for (const extra of [{}, { conditionsVersion: '2020-01-01' }]) {
      const r = await http()
        .post('/auth/inscription')
        .send({ ...inscription, ...extra });
      assert.equal(r.status, 400);
      assert.equal(r.body.code, 'CONDITIONS_REQUISES');
      assert.equal(r.body.details.version, VERSION_CONDITIONS);
    }
    assert.equal(m.utilisateurs.utilisateurs.size, 0);
  });

  test('SMS et e-mail : le code reste valable quand il manque l’accord', async () => {
    await http().post('/auth/otp/demande').send({ telephone: TEL });
    const sms = { telephone: TEL, code: m.sms.dernierCode(), nom: 'Awa' };
    const refus = await http().post('/auth/otp/verification').send(sms);
    assert.equal(refus.body.code, 'CONDITIONS_REQUISES');
    const ok = await http()
      .post('/auth/otp/verification')
      .send({ ...sms, conditionsVersion: VERSION_CONDITIONS });
    assert.equal(ok.status, 200);
    assert.equal(ok.body.utilisateur.conditionsVersion, VERSION_CONDITIONS);

    await http().post('/auth/email/demande').send({ email: 'paul@exemple.cm' });
    const mail = {
      email: 'paul@exemple.cm',
      code: m.emails.dernierCode('paul@exemple.cm'),
      nom: 'Paul',
    };
    const refusMail = await http().post('/auth/email/verification').send(mail);
    assert.equal(refusMail.body.code, 'CONDITIONS_REQUISES');
  });

  test('Google : accord demandé au nouveau compte, pas à un compte existant', async () => {
    const idToken = 'google:s9:lea@exemple.cm:Lea';
    const refus = await http().post('/auth/google').send({ idToken });
    assert.equal(refus.body.code, 'CONDITIONS_REQUISES');
    const cree = await http()
      .post('/auth/google')
      .send({ idToken, conditionsVersion: VERSION_CONDITIONS });
    assert.equal(cree.status, 200);
    assert.equal((await http().post('/auth/google').send({ idToken })).status, 200);
  });

  test('la date de l’accord est gardée, et l’événement ne porte ni téléphone ni e-mail', async () => {
    const s = await inscrire();
    assert.deepEqual(m.utilisateurs.accords.get(s.utilisateur.id), {
      version: VERSION_CONDITIONS,
      le: m.horloge.maintenant(),
    });
    const texte = JSON.stringify(m.utilisateurs.outbox);
    assert.ok(!texte.includes(TEL) && !texte.includes('awa@exemple.cm'));
  });

  test('compte créé par un tiers : accord absent, puis donné par POST /moi/conditions', async () => {
    const id = '0f000000-0000-4000-8000-000000000001';
    m.utilisateurs.utilisateurs.set(id, {
      id,
      nom: 'Livreur',
      telephone: TEL,
      roles: ['client', 'livreur'],
      langue: 'fr',
    });
    const avant = await http().get('/moi').set('x-utilisateur-id', id);
    assert.equal(avant.body.conditionsVersion, undefined);
    const vide = await http().post('/moi/conditions').set('x-utilisateur-id', id).send({});
    assert.equal(vide.body.code, 'CONDITIONS_REQUISES');
    const ok = await http()
      .post('/moi/conditions')
      .set('x-utilisateur-id', id)
      .send({ conditionsVersion: VERSION_CONDITIONS });
    assert.equal(ok.status, 200);
    assert.equal(ok.body.conditionsVersion, VERSION_CONDITIONS);
  });
});

describe('suppression du compte', () => {
  const supprimer = (id: string) => http().delete('/moi').set('x-utilisateur-id', id);

  test('compte effacé, événement publié avec les restaurants, profil ensuite introuvable', async () => {
    const s = await inscrire();
    m.activite.restaurants = ['11111111-1111-4111-8111-111111111111'];
    assert.equal((await supprimer(s.utilisateur.id)).status, 204);
    const e = m.utilisateurs.outbox.at(-1) as Evenement<'comptes.utilisateur.supprime'>;
    assert.equal(e.sujet, 'comptes.utilisateur.supprime');
    assert.deepEqual(e.donnees, {
      utilisateurId: s.utilisateur.id,
      restaurantIds: ['11111111-1111-4111-8111-111111111111'],
    });
    const lu = await http().get('/moi').set('x-utilisateur-id', s.utilisateur.id);
    assert.equal(lu.status, 401);
    // Même e-mail et même téléphone : un nouveau compte peut être créé.
    await inscrire();
  });

  test('refusée si une commande est en cours, si un service ne répond pas, ou pour un admin', async () => {
    const s = await inscrire();
    m.activite.enCours = 2;
    const occupe = await supprimer(s.utilisateur.id);
    assert.equal(occupe.status, 409);
    assert.equal(occupe.body.code, 'SUPPRESSION_IMPOSSIBLE');
    assert.deepEqual(occupe.body.details, { raison: 'commandes_en_cours', enCours: 2 });
    m.activite.enCours = 0;
    m.activite.panne = true;
    assert.equal((await supprimer(s.utilisateur.id)).status, 503);
    m.activite.panne = false;
    m.utilisateurs.utilisateurs.get(s.utilisateur.id)!.roles = ['admin'];
    const admin = await supprimer(s.utilisateur.id);
    assert.equal(admin.body.details.raison, 'administrateur');
    assert.equal(m.utilisateurs.utilisateurs.size, 1);
    assert.equal((await http().delete('/moi')).status, 401);
  });
});
