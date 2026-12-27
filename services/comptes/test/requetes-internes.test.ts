import { after, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { VERSION_CONDITIONS } from '@resto/contracts';
import request from 'supertest';
import { ServiceRequetesInternes } from '../src/nats/requetes-internes.js';
import { monterEnMemoire } from './montage.js';

type Monte = Awaited<ReturnType<typeof monterEnMemoire>>;
let m: Monte;
let rq: ServiceRequetesInternes;
const http = () => request(m.app.getHttpServer());

beforeEach(async () => {
  await m?.app.close();
  m = await monterEnMemoire();
  rq = m.app.get(ServiceRequetesInternes);
});
after(async () => m?.app.close());

async function clientParEmail() {
  const r = await http().post('/auth/inscription').send({
    email: 'awa@ex.cm',
    motDePasse: 'motdepasse1',
    nom: 'Awa',
    conditionsVersion: VERSION_CONDITIONS,
    telephone: '+237690000050',
  });
  return r.body;
}

describe('comptes.utilisateur.ajouter_role', () => {
  test('par utilisateurId : ajoute livreur, publie roles_modifies, cree=false', async () => {
    const s = await clientParEmail();
    const r = await rq.traiter('comptes.utilisateur.ajouter_role', {
      role: 'livreur',
      utilisateurId: s.utilisateur.id,
    });
    assert.deepEqual(r, { utilisateurId: s.utilisateur.id, cree: false });
    const e = m.utilisateurs.outbox.at(-1)!;
    assert.equal(e.sujet, 'comptes.utilisateur.roles_modifies');
    assert.deepEqual(e.donnees, { utilisateurId: s.utilisateur.id, roles: ['client', 'livreur'] });
  });

  test('idempotent : rôle déjà présent, aucun nouvel événement', async () => {
    const s = await clientParEmail();
    const req = { role: 'livreur', utilisateurId: s.utilisateur.id };
    await rq.traiter('comptes.utilisateur.ajouter_role', req);
    const n = m.utilisateurs.outbox.length;
    assert.deepEqual(await rq.traiter('comptes.utilisateur.ajouter_role', req), {
      utilisateurId: s.utilisateur.id,
      cree: false,
    });
    assert.equal(m.utilisateurs.outbox.length, n);
  });

  test('par téléphone d’un compte existant : même compte, cree=false', async () => {
    const s = await clientParEmail();
    const r = await rq.traiter('comptes.utilisateur.ajouter_role', {
      role: 'livreur',
      telephone: '+237690000050',
    });
    assert.deepEqual(r, { utilisateurId: s.utilisateur.id, cree: false });
  });

  test('par téléphone inconnu : crée le compte (client + livreur), qui se connecte ensuite par SMS', async () => {
    const r = await rq.traiter('comptes.utilisateur.ajouter_role', {
      role: 'livreur',
      telephone: '+237690000060',
      nom: 'Moussa',
    });
    assert.ok(!('erreur' in r));
    assert.equal(r.cree, true);
    const e = m.utilisateurs.outbox.at(-1)!;
    assert.equal(e.sujet, 'comptes.utilisateur.cree');
    assert.deepEqual((e.donnees as { roles: string[] }).roles, ['client', 'livreur']);

    await http().post('/auth/otp/demande').send({ telephone: '+237690000060' });
    const s = await http()
      .post('/auth/otp/verification')
      .send({ telephone: '+237690000060', code: m.sms.dernierCode() });
    assert.equal(s.status, 200, 'pas de NOM_REQUIS : le compte existe');
    assert.equal(s.body.utilisateur.id, r.utilisateurId);
    assert.equal(s.body.utilisateur.nom, 'Moussa');
    assert.deepEqual(s.body.utilisateur.roles, ['client', 'livreur']);
  });

  test('sans nom : compte créé avec le nom « Livreur », modifiable ensuite par PATCH /moi', async () => {
    const r = await rq.traiter('comptes.utilisateur.ajouter_role', {
      role: 'livreur',
      telephone: '+237690000061',
    });
    assert.ok(!('erreur' in r));
    const moi = await http().get('/moi').set('X-Utilisateur-Id', r.utilisateurId);
    assert.equal(moi.body.nom, 'Livreur');
  });

  test('le rôle apparaît dans la session au rafraîchissement suivant', async () => {
    const s = await clientParEmail();
    await rq.traiter('comptes.utilisateur.ajouter_role', {
      role: 'livreur',
      utilisateurId: s.utilisateur.id,
    });
    const r = await http()
      .post('/auth/rafraichir')
      .send({ jetonRafraichissement: s.jetonRafraichissement });
    assert.deepEqual(r.body.utilisateur.roles, ['client', 'livreur']);
  });

  test('utilisateurId inconnu : UTILISATEUR_INTROUVABLE', async () => {
    const r = await rq.traiter('comptes.utilisateur.ajouter_role', {
      role: 'livreur',
      utilisateurId: '00000000-0000-4000-8000-00000000ffff',
    });
    assert.deepEqual(r, { erreur: { code: 'UTILISATEUR_INTROUVABLE' } });
  });

  test('requêtes invalides : VALIDATION', async () => {
    for (const req of [
      { role: 'admin', telephone: '+237690000070' },
      { role: 'livreur' },
      {
        role: 'livreur',
        utilisateurId: '00000000-0000-4000-8000-000000000101',
        telephone: '+237690000070',
      },
      { role: 'livreur', telephone: '690000070' },
      { role: 'livreur', utilisateurId: 'pas-un-uuid' },
      null,
    ]) {
      assert.deepEqual(await rq.traiter('comptes.utilisateur.ajouter_role', req), {
        erreur: { code: 'VALIDATION' },
      });
    }
  });
});

describe('comptes.utilisateur.contact', () => {
  test('langue, téléphone et nom', async () => {
    const s = await clientParEmail();
    assert.deepEqual(
      await rq.traiter('comptes.utilisateur.contact', { utilisateurId: s.utilisateur.id }),
      {
        langue: 'fr',
        nom: 'Awa',
        telephone: '+237690000050',
      },
    );
  });

  test('inconnu : UTILISATEUR_INTROUVABLE ; id invalide : VALIDATION', async () => {
    assert.deepEqual(
      await rq.traiter('comptes.utilisateur.contact', {
        utilisateurId: '00000000-0000-4000-8000-00000000ffff',
      }),
      { erreur: { code: 'UTILISATEUR_INTROUVABLE' } },
    );
    assert.deepEqual(await rq.traiter('comptes.utilisateur.contact', { utilisateurId: 'x' }), {
      erreur: { code: 'VALIDATION' },
    });
  });
});
