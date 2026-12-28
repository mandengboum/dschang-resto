import { after, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { VERSION_CONDITIONS } from '@resto/contracts';
import request from 'supertest';
import { JWT } from '../src/config.js';
import { verifierJwt } from '../src/domaine/jwt.js';
import { CLES, monterEnMemoire } from './montage.js';

type Monte = Awaited<ReturnType<typeof monterEnMemoire>>;
const TEL = '+237690000001';

let m: Monte;
const http = () => request(m.app.getHttpServer());

beforeEach(async () => {
  await m?.app.close();
  m = await monterEnMemoire();
});
after(async () => m?.app.close());

async function demanderCode(tel = TEL) {
  return http().post('/auth/otp/demande').send({ telephone: tel });
}

async function sessionParSms(extra: Record<string, unknown> = {}) {
  await demanderCode();
  const res = await http()
    .post('/auth/otp/verification')
    .send({
      telephone: TEL,
      code: m.sms.dernierCode(),
      nom: 'Awa',
      conditionsVersion: VERSION_CONDITIONS,
      ...extra,
    });
  assert.equal(res.status, 200, JSON.stringify(res.body));
  return res.body;
}

describe('codes SMS', () => {
  test('demande : 204 et un code à 6 chiffres envoyé (console)', async () => {
    const res = await demanderCode();
    assert.equal(res.status, 204);
    assert.equal(m.sms.envois.length, 1);
    assert.match(m.sms.dernierCode(), /^\d{6}$/);
  });

  test('téléphone hors format E.164 camerounais : 400 VALIDATION', async () => {
    const res = await http().post('/auth/otp/demande').send({ telephone: '690000001' });
    assert.equal(res.status, 400);
    assert.equal(res.body.code, 'VALIDATION');
    assert.equal(res.body.details.champ, 'telephone');
  });

  test('3 envois max par 15 min, puis 429 TROP_DE_DEMANDES ; la fenêtre se rouvre ensuite', async () => {
    for (let i = 0; i < 3; i++) assert.equal((await demanderCode()).status, 204);
    const refus = await demanderCode();
    assert.equal(refus.status, 429);
    assert.equal(refus.body.code, 'TROP_DE_DEMANDES');
    assert.equal(m.sms.envois.length, 3);
    // Un autre numéro n'est pas concerné.
    assert.equal((await demanderCode('+237690000002')).status, 204);
    m.horloge.avancer(15 * 60);
    assert.equal((await demanderCode()).status, 204);
  });

  test('code expiré après 5 min : 401 CODE_EXPIRE', async () => {
    await demanderCode();
    const code = m.sms.dernierCode();
    m.horloge.avancer(5 * 60);
    const res = await http()
      .post('/auth/otp/verification')
      .send({ telephone: TEL, code, nom: 'Awa', conditionsVersion: VERSION_CONDITIONS });
    assert.equal(res.status, 401);
    assert.equal(res.body.code, 'CODE_EXPIRE');
  });

  test('code encore valable à 4 min 59 s', async () => {
    await demanderCode();
    const code = m.sms.dernierCode();
    m.horloge.avancer(5 * 60 - 1);
    const res = await http()
      .post('/auth/otp/verification')
      .send({ telephone: TEL, code, nom: 'Awa', conditionsVersion: VERSION_CONDITIONS });
    assert.equal(res.status, 200);
  });

  test('5 essais faux max, puis 429 TROP_D_ESSAIS même avec le bon code', async () => {
    await demanderCode();
    const bon = m.sms.dernierCode();
    const faux = bon === '000000' ? '111111' : '000000';
    for (let i = 0; i < 5; i++) {
      const r = await http()
        .post('/auth/otp/verification')
        .send({ telephone: TEL, code: faux, nom: 'A', conditionsVersion: VERSION_CONDITIONS });
      assert.equal(r.status, 401);
      assert.equal(r.body.code, 'CODE_INVALIDE');
    }
    const r = await http()
      .post('/auth/otp/verification')
      .send({ telephone: TEL, code: bon, nom: 'A', conditionsVersion: VERSION_CONDITIONS });
    assert.equal(r.status, 429);
    assert.equal(r.body.code, 'TROP_D_ESSAIS');
  });

  test('un nouveau code remplace l’ancien et remet les essais à zéro', async () => {
    await demanderCode();
    const ancien = m.sms.dernierCode();
    await demanderCode();
    const nouveau = m.sms.dernierCode();
    if (ancien !== nouveau) {
      const r = await http()
        .post('/auth/otp/verification')
        .send({ telephone: TEL, code: ancien, nom: 'A', conditionsVersion: VERSION_CONDITIONS });
      assert.equal(r.body.code, 'CODE_INVALIDE');
    }
    const ok = await http()
      .post('/auth/otp/verification')
      .send({ telephone: TEL, code: nouveau, nom: 'A', conditionsVersion: VERSION_CONDITIONS });
    assert.equal(ok.status, 200);
  });

  test('premier passage sans nom : 400 NOM_REQUIS, et le même code sert ensuite', async () => {
    await demanderCode();
    const code = m.sms.dernierCode();
    const sansNom = await http().post('/auth/otp/verification').send({ telephone: TEL, code });
    assert.equal(sansNom.status, 400);
    assert.equal(sansNom.body.code, 'NOM_REQUIS');
    const ok = await http()
      .post('/auth/otp/verification')
      .send({ telephone: TEL, code, nom: 'Awa', conditionsVersion: VERSION_CONDITIONS });
    assert.equal(ok.status, 200);
  });

  test('le code est à usage unique', async () => {
    await demanderCode();
    const code = m.sms.dernierCode();
    await http()
      .post('/auth/otp/verification')
      .send({ telephone: TEL, code, nom: 'Awa', conditionsVersion: VERSION_CONDITIONS });
    const r = await http().post('/auth/otp/verification').send({ telephone: TEL, code });
    assert.equal(r.body.code, 'CODE_EXPIRE');
  });

  test('crée un compte client, publie comptes.utilisateur.cree, puis reconnecte le même compte', async () => {
    const s = await sessionParSms();
    assert.deepEqual(s.utilisateur.roles, ['client']);
    assert.equal(s.utilisateur.telephone, TEL);
    assert.equal(s.utilisateur.langue, 'fr');
    assert.equal(m.utilisateurs.outbox.length, 1);
    const e = m.utilisateurs.outbox[0]!;
    assert.equal(e.sujet, 'comptes.utilisateur.cree');
    assert.deepEqual(e.donnees, {
      utilisateurId: s.utilisateur.id,
      roles: ['client'],
      langue: 'fr',
    });

    await demanderCode();
    const r = await http()
      .post('/auth/otp/verification')
      .send({ telephone: TEL, code: m.sms.dernierCode(), role: 'restaurateur' });
    assert.equal(r.status, 200);
    assert.equal(r.body.utilisateur.id, s.utilisateur.id);
    assert.deepEqual(r.body.utilisateur.roles, ['client'], 'le rôle ne compte qu’à la création');
    assert.equal(m.utilisateurs.outbox.length, 1);
  });

  test('role restaurateur à la création par SMS', async () => {
    const s = await sessionParSms({ role: 'restaurateur' });
    assert.deepEqual(s.utilisateur.roles, ['client', 'restaurateur']);
  });

  test('role admin refusé : 400 VALIDATION', async () => {
    await demanderCode();
    const r = await http().post('/auth/otp/verification').send({
      telephone: TEL,
      code: m.sms.dernierCode(),
      nom: 'X',
      conditionsVersion: VERSION_CONDITIONS,
      role: 'admin',
    });
    assert.equal(r.status, 400);
    assert.equal(r.body.details.champ, 'role');
  });
});

describe('inscription et connexion par e-mail', () => {
  const inscription = {
    email: 'Chef@Exemple.cm',
    motDePasse: 'motdepasse1',
    nom: 'Chef Paul',
    conditionsVersion: VERSION_CONDITIONS,
  };

  test('inscription : 201, session, e-mail normalisé, rôle restaurateur si demandé', async () => {
    const r = await http()
      .post('/auth/inscription')
      .set('Accept-Language', 'en-US')
      .send({ ...inscription, role: 'restaurateur' });
    assert.equal(r.status, 201);
    assert.equal(r.body.utilisateur.email, 'chef@exemple.cm');
    assert.deepEqual(r.body.utilisateur.roles, ['client', 'restaurateur']);
    assert.equal(r.body.utilisateur.langue, 'en');
    assert.equal(r.body.expireDans, 900);
    assert.equal(r.body.utilisateur.hashMotDePasse, undefined);
  });

  test('mot de passe trop court : 400', async () => {
    const r = await http()
      .post('/auth/inscription')
      .send({ ...inscription, motDePasse: 'court' });
    assert.equal(r.status, 400);
    assert.equal(r.body.details.champ, 'motDePasse');
  });

  test('e-mail déjà utilisé : 409 EMAIL_DEJA_UTILISE', async () => {
    await http().post('/auth/inscription').send(inscription);
    const r = await http()
      .post('/auth/inscription')
      .send({ ...inscription, email: 'chef@exemple.cm' });
    assert.equal(r.status, 409);
    assert.equal(r.body.code, 'EMAIL_DEJA_UTILISE');
  });

  test('téléphone déjà utilisé par un compte SMS : 409 TELEPHONE_DEJA_UTILISE', async () => {
    await sessionParSms();
    const r = await http()
      .post('/auth/inscription')
      .send({ ...inscription, telephone: TEL });
    assert.equal(r.status, 409);
    assert.equal(r.body.code, 'TELEPHONE_DEJA_UTILISE');
  });

  test('connexion : 200 ; mauvais mot de passe ou e-mail inconnu : même 401', async () => {
    await http().post('/auth/inscription').send(inscription);
    const ok = await http()
      .post('/auth/connexion')
      .send({ email: 'chef@exemple.cm', motDePasse: 'motdepasse1' });
    assert.equal(ok.status, 200);
    const faux = await http()
      .post('/auth/connexion')
      .send({ email: 'chef@exemple.cm', motDePasse: 'autre' });
    const inconnu = await http()
      .post('/auth/connexion')
      .send({ email: 'x@exemple.cm', motDePasse: 'motdepasse1' });
    for (const r of [faux, inconnu]) {
      assert.equal(r.status, 401);
      assert.equal(r.body.code, 'IDENTIFIANTS_INVALIDES');
    }
  });

  test('message d’erreur selon Accept-Language', async () => {
    const fr = await http()
      .post('/auth/connexion')
      .send({ email: 'x@exemple.cm', motDePasse: 'a' });
    const en = await http()
      .post('/auth/connexion')
      .set('Accept-Language', 'en')
      .send({ email: 'x@exemple.cm', motDePasse: 'a' });
    assert.equal(fr.body.message, 'E-mail ou mot de passe incorrect.');
    assert.equal(en.body.message, 'Incorrect email or password.');
  });
});

describe('jetons', () => {
  test('jeton d’accès EdDSA de 15 min avec sub et roles', async () => {
    const s = await sessionParSms();
    const maintenant = Math.floor(m.horloge.maintenant().getTime() / 1000);
    const attendu = { iss: JWT.EMETTEUR, aud: JWT.AUDIENCE };
    const c = verifierJwt(s.jetonAcces, CLES.publicKey, attendu, maintenant);
    assert.ok(c);
    assert.equal(c.sub, s.utilisateur.id);
    assert.deepEqual(c.roles, ['client']);
    assert.equal(c.exp - c.iat, 900);
    assert.equal(verifierJwt(s.jetonAcces, CLES.publicKey, attendu, maintenant + 900), null);
  });

  test('rafraîchissement : nouvelle session, l’ancien jeton ne sert plus', async () => {
    const s = await sessionParSms();
    const r1 = await http()
      .post('/auth/rafraichir')
      .send({ jetonRafraichissement: s.jetonRafraichissement });
    assert.equal(r1.status, 200);
    assert.notEqual(r1.body.jetonRafraichissement, s.jetonRafraichissement);
    assert.equal(r1.body.utilisateur.id, s.utilisateur.id);
  });

  test('réutiliser un jeton consommé révoque toute la famille', async () => {
    const s = await sessionParSms();
    const r1 = await http()
      .post('/auth/rafraichir')
      .send({ jetonRafraichissement: s.jetonRafraichissement });
    const vol = await http()
      .post('/auth/rafraichir')
      .send({ jetonRafraichissement: s.jetonRafraichissement });
    assert.equal(vol.status, 401);
    assert.equal(vol.body.code, 'JETON_INVALIDE');
    const legitime = await http()
      .post('/auth/rafraichir')
      .send({ jetonRafraichissement: r1.body.jetonRafraichissement });
    assert.equal(legitime.status, 401, 'le jeton le plus récent est révoqué aussi');
  });

  test('une autre session du même utilisateur n’est pas touchée', async () => {
    const a = await sessionParSms();
    const b = await sessionParSms();
    await http().post('/auth/rafraichir').send({ jetonRafraichissement: a.jetonRafraichissement });
    await http().post('/auth/rafraichir').send({ jetonRafraichissement: a.jetonRafraichissement });
    const r = await http()
      .post('/auth/rafraichir')
      .send({ jetonRafraichissement: b.jetonRafraichissement });
    assert.equal(r.status, 200);
  });

  test('jeton de rafraîchissement expiré après 30 jours', async () => {
    const s = await sessionParSms();
    m.horloge.avancer(30 * 24 * 3600);
    const r = await http()
      .post('/auth/rafraichir')
      .send({ jetonRafraichissement: s.jetonRafraichissement });
    assert.equal(r.status, 401);
    assert.equal(r.body.code, 'JETON_INVALIDE');
  });

  test('jeton inconnu : 401 JETON_INVALIDE', async () => {
    const r = await http().post('/auth/rafraichir').send({ jetonRafraichissement: 'inconnu' });
    assert.equal(r.status, 401);
  });

  test('jeton stocké haché uniquement', async () => {
    const s = await sessionParSms();
    const stockes = [...m.jetons.jetons.values()];
    assert.equal(stockes.length, 1);
    assert.notEqual(stockes[0]!.hash, s.jetonRafraichissement);
    assert.match(stockes[0]!.hash, /^[0-9a-f]{64}$/);
  });

  test('déconnexion : 204, puis le jeton est refusé ; jeton inconnu : 204', async () => {
    const s = await sessionParSms();
    const d = await http()
      .post('/auth/deconnexion')
      .send({ jetonRafraichissement: s.jetonRafraichissement });
    assert.equal(d.status, 204);
    const r = await http()
      .post('/auth/rafraichir')
      .send({ jetonRafraichissement: s.jetonRafraichissement });
    assert.equal(r.status, 401);
    const inconnu = await http()
      .post('/auth/deconnexion')
      .send({ jetonRafraichissement: 'inconnu' });
    assert.equal(inconnu.status, 204);
  });
});

describe('profil /moi', () => {
  test('sans X-Utilisateur-Id : 401 NON_AUTHENTIFIE', async () => {
    const r = await http().get('/moi');
    assert.equal(r.status, 401);
    assert.equal(r.body.code, 'NON_AUTHENTIFIE');
  });

  test('lecture et modification du nom et de la langue', async () => {
    const s = await sessionParSms();
    const id = s.utilisateur.id;
    const lu = await http().get('/moi').set('X-Utilisateur-Id', id);
    assert.equal(lu.status, 200);
    assert.deepEqual(lu.body, s.utilisateur);
    const modifie = await http()
      .patch('/moi')
      .set('X-Utilisateur-Id', id)
      .send({ nom: 'Awa N.', langue: 'en' });
    assert.equal(modifie.status, 200);
    assert.equal(modifie.body.nom, 'Awa N.');
    assert.equal(modifie.body.langue, 'en');
  });

  test('langue inconnue : 400', async () => {
    const s = await sessionParSms();
    const r = await http()
      .patch('/moi')
      .set('X-Utilisateur-Id', s.utilisateur.id)
      .send({ langue: 'de' });
    assert.equal(r.status, 400);
    assert.equal(r.body.details.champ, 'langue');
  });

  test('les rôles ne sont pas modifiables par PATCH', async () => {
    const s = await sessionParSms();
    const r = await http()
      .patch('/moi')
      .set('X-Utilisateur-Id', s.utilisateur.id)
      .send({ roles: ['admin'] });
    assert.deepEqual(r.body.roles, ['client']);
  });
});

describe('comptes de démo', () => {
  test('ids fixes attendus par le service Restaurants, e-mails et téléphones valides', async () => {
    const { COMPTES_DEMO } = await import('../src/outils/comptes-demo.js');
    assert.deepEqual(
      COMPTES_DEMO.map((c) => [c.id, c.roles]),
      [
        ['00000000-0000-4000-8000-000000000101', ['client', 'restaurateur']],
        ['00000000-0000-4000-8000-000000000102', ['client', 'admin']],
        ['00000000-0000-4000-8000-000000000103', ['client']],
      ],
    );
    for (const c of COMPTES_DEMO) {
      assert.match(c.telephone, /^\+237[0-9]{9}$/);
      assert.ok(c.motDePasse.length >= 8);
    }
  });

  test('un compte créé avec un id fixe se connecte par e-mail', async () => {
    const { COMPTES_DEMO } = await import('../src/outils/comptes-demo.js');
    const { ComptesService } = await import('../src/domaine/comptes.service.js');
    const bcrypt = (await import('bcryptjs')).default;
    const c = COMPTES_DEMO[0]!;
    await m.app
      .get(ComptesService)
      .creer({ ...c, hashMotDePasse: await bcrypt.hash(c.motDePasse, 4) }, { langue: 'fr' });
    const r = await http()
      .post('/auth/connexion')
      .send({ email: c.email, motDePasse: c.motDePasse });
    assert.equal(r.status, 200);
    assert.equal(r.body.utilisateur.id, c.id);
    assert.deepEqual(r.body.utilisateur.roles, ['client', 'restaurateur']);
  });
});
