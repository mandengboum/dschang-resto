import { after, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { VERSION_CONDITIONS } from '@resto/contracts';
import { generateKeyPairSync, sign } from 'node:crypto';
import request from 'supertest';
import bcrypt from 'bcryptjs';
import {
  EnvoyeurEmailBrevo,
  EnvoyeurEmailResend,
  creerEnvoyeurEmail,
  lireExpediteur,
} from '../src/infra/email.js';
import { VerificateurGoogleHttp, audiencesGoogle } from '../src/infra/google.js';
import { monterEnMemoire } from './montage.js';

type Monte = Awaited<ReturnType<typeof monterEnMemoire>>;
const EMAIL = 'awa@exemple.cm';

let m: Monte;
const http = () => request(m.app.getHttpServer());

beforeEach(async () => {
  await m?.app.close();
  m = await monterEnMemoire();
});
after(async () => m?.app.close());

async function demander(email = EMAIL) {
  return http().post('/auth/email/demande').send({ email });
}

describe('connexion par code e-mail', () => {
  test('demande : 204, un e-mail avec un code à 6 chiffres', async () => {
    const res = await demander('  Awa@Exemple.CM ');
    assert.equal(res.status, 204);
    assert.equal(m.emails.envois.length, 1);
    assert.equal(m.emails.envois[0]!.a, EMAIL, 'adresse normalisée');
    assert.match(m.emails.dernierCode(EMAIL), /^\d{6}$/);
    assert.match(m.emails.envois[0]!.sujet, /code/);
  });

  test('premier passage : NOM_REQUIS, puis le même code crée le compte', async () => {
    await demander();
    const code = m.emails.dernierCode(EMAIL);
    const r1 = await http().post('/auth/email/verification').send({ email: EMAIL, code });
    assert.equal(r1.status, 400);
    assert.equal(r1.body.code, 'NOM_REQUIS');
    const r2 = await http().post('/auth/email/verification').send({
      email: EMAIL,
      code,
      nom: 'Awa',
      conditionsVersion: VERSION_CONDITIONS,
      role: 'restaurateur',
      telephone: '+237690000011',
    });
    assert.equal(r2.status, 200, JSON.stringify(r2.body));
    assert.deepEqual(r2.body.utilisateur.roles, ['client', 'restaurateur']);
    assert.equal(r2.body.utilisateur.email, EMAIL);
    assert.equal(r2.body.utilisateur.telephone, '+237690000011');
    assert.ok(r2.body.jetonAcces);
    // Code consommé : il ne sert pas deux fois.
    const r3 = await http().post('/auth/email/verification').send({ email: EMAIL, code });
    assert.equal(r3.body.code, 'CODE_EXPIRE');
  });

  test('compte existant : simple connexion, le nom est ignoré', async () => {
    await demander();
    await http()
      .post('/auth/email/verification')
      .send({
        email: EMAIL,
        code: m.emails.dernierCode(EMAIL),
        nom: 'Awa',
        conditionsVersion: VERSION_CONDITIONS,
      });
    await demander();
    const r = await http()
      .post('/auth/email/verification')
      .send({ email: EMAIL, code: m.emails.dernierCode(EMAIL) });
    assert.equal(r.status, 200);
    assert.equal(r.body.utilisateur.nom, 'Awa');
    assert.equal(m.utilisateurs.utilisateurs.size, 1);
  });

  test('mauvais code : 401 CODE_INVALIDE, 5 essais max ; 3 envois max par 15 min', async () => {
    await demander();
    const bon = m.emails.dernierCode(EMAIL);
    const faux = bon === '000000' ? '111111' : '000000';
    for (let i = 0; i < 5; i++) {
      const r = await http()
        .post('/auth/email/verification')
        .send({ email: EMAIL, code: faux, nom: 'A', conditionsVersion: VERSION_CONDITIONS });
      assert.equal(r.body.code, 'CODE_INVALIDE');
    }
    const bloque = await http()
      .post('/auth/email/verification')
      .send({ email: EMAIL, code: bon, nom: 'A', conditionsVersion: VERSION_CONDITIONS });
    assert.equal(bloque.body.code, 'TROP_D_ESSAIS');
    assert.equal((await demander()).status, 204);
    assert.equal((await demander()).status, 204);
    assert.equal((await demander()).status, 429);
  });

  test('code expiré après 10 min', async () => {
    await demander();
    m.horloge.avancer(10 * 60 + 1);
    const r = await http()
      .post('/auth/email/verification')
      .send({
        email: EMAIL,
        code: m.emails.dernierCode(EMAIL),
        nom: 'A',
        conditionsVersion: VERSION_CONDITIONS,
      });
    assert.equal(r.body.code, 'CODE_EXPIRE');
  });

  test('compte admin : aucun code envoyé, et la vérification exige le mot de passe', async () => {
    m.utilisateurs.utilisateurs.set('a', {
      id: 'a',
      nom: 'Admin',
      email: 'admin@gmail.com',
      roles: ['admin'],
      langue: 'fr',
      hashMotDePasse: await bcrypt.hash('mot-de-passe-admin', 4),
    });
    const r = await demander('admin@gmail.com');
    assert.equal(r.status, 204, 'même réponse, rien ne révèle le compte');
    assert.equal(m.emails.envois.length, 0);
    const c = await http()
      .post('/auth/connexion')
      .send({ email: 'admin@gmail.com', motDePasse: 'mot-de-passe-admin' });
    assert.equal(c.status, 200);
    assert.deepEqual(c.body.utilisateur.roles, ['admin']);
  });
});

describe('connexion Google', () => {
  test('nouveau compte créé avec le nom Google, puis retrouvé par identifiant', async () => {
    const r1 = await http()
      .post('/auth/google')
      .send({ idToken: 'google:s1:gina@gmail.com:Gina N.', conditionsVersion: VERSION_CONDITIONS });
    assert.equal(r1.status, 200, JSON.stringify(r1.body));
    assert.equal(r1.body.utilisateur.nom, 'Gina N.');
    assert.deepEqual(r1.body.utilisateur.roles, ['client']);
    const r2 = await http().post('/auth/google').send({ idToken: 'google:s1:gina@gmail.com' });
    assert.equal(r2.body.utilisateur.id, r1.body.utilisateur.id);
    assert.equal(m.utilisateurs.utilisateurs.size, 1);
  });

  test('compte existant avec le même e-mail : lié, pas de doublon', async () => {
    await demander();
    const a = await http()
      .post('/auth/email/verification')
      .send({
        email: EMAIL,
        code: m.emails.dernierCode(EMAIL),
        nom: 'Awa',
        conditionsVersion: VERSION_CONDITIONS,
      });
    const g = await http()
      .post('/auth/google')
      .send({ idToken: `google:s2:${EMAIL}` });
    assert.equal(g.status, 200);
    assert.equal(g.body.utilisateur.id, a.body.utilisateur.id);
  });

  test('rôle restaurateur à la création ; jeton refusé : 401 GOOGLE_JETON_INVALIDE', async () => {
    const r = await http().post('/auth/google').send({
      idToken: 'google:s3:resto@gmail.com:Chez Lili',
      role: 'restaurateur',
      conditionsVersion: VERSION_CONDITIONS,
    });
    assert.deepEqual(r.body.utilisateur.roles, ['client', 'restaurateur']);
    const k = await http().post('/auth/google').send({ idToken: 'faux' });
    assert.equal(k.status, 401);
    assert.equal(k.body.code, 'GOOGLE_JETON_INVALIDE');
  });

  test('compte admin : Google refusé (403 MOT_DE_PASSE_REQUIS)', async () => {
    m.utilisateurs.utilisateurs.set('a', {
      id: 'a',
      nom: 'Admin',
      email: 'admin@gmail.com',
      roles: ['admin'],
      langue: 'fr',
    });
    const r = await http().post('/auth/google').send({ idToken: 'google:x:admin@gmail.com' });
    assert.equal(r.status, 403);
    assert.equal(r.body.code, 'MOT_DE_PASSE_REQUIS');
  });
});

describe('profil enrichi (PATCH /moi)', () => {
  test('photo, quartier, adresse et téléphone ; null efface', async () => {
    await demander();
    const s = await http()
      .post('/auth/email/verification')
      .send({
        email: EMAIL,
        code: m.emails.dernierCode(EMAIL),
        nom: 'Awa',
        conditionsVersion: VERSION_CONDITIONS,
      });
    const id = s.body.utilisateur.id;
    const r = await http().patch('/moi').set('x-utilisateur-id', id).send({
      photoUrl: '/api/v1/images/0b6d3c4e-1f2a-4b5c-8d9e-0f1a2b3c4d5e',
      quartier: 'foto',
      adresse: 'Face pharmacie du marché',
      telephone: '+237690000099',
    });
    assert.equal(r.status, 200, JSON.stringify(r.body));
    assert.equal(r.body.quartier, 'foto');
    assert.equal(r.body.telephone, '+237690000099');
    const e = await http().patch('/moi').set('x-utilisateur-id', id).send({ photoUrl: null });
    assert.equal(e.body.photoUrl, undefined);
    assert.equal(e.body.quartier, 'foto');
    const q = await http()
      .patch('/moi')
      .set('x-utilisateur-id', id)
      .send({ quartier: 'Nkong bas' });
    assert.equal(q.body.quartier, 'Nkong bas', 'quartier écrit à la main');
    const k = await http()
      .patch('/moi')
      .set('x-utilisateur-id', id)
      .send({ photoUrl: 'http://x.cm/a.jpg' });
    assert.equal(k.status, 400);
    assert.equal(k.body.details.champ, 'photoUrl');
  });
});

describe('vérification des jetons Google (signature RS256)', () => {
  const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const jwk = { ...publicKey.export({ format: 'jwk' }), kid: 'k1', alg: 'RS256', use: 'sig' };
  const maintenant = 1_800_000_000;
  const fauxFetch = (async () =>
    new Response(JSON.stringify({ keys: [jwk] }), {
      headers: { 'cache-control': 'public, max-age=600' },
    })) as unknown as typeof fetch;
  const jeton = (claims: Record<string, unknown>, kid = 'k1') => {
    const e = Buffer.from(JSON.stringify({ alg: 'RS256', kid })).toString('base64url');
    const c = Buffer.from(JSON.stringify(claims)).toString('base64url');
    const s = sign('RSA-SHA256', Buffer.from(`${e}.${c}`), privateKey).toString('base64url');
    return `${e}.${c}.${s}`;
  };
  const base = {
    iss: 'https://accounts.google.com',
    aud: 'client-web.apps.googleusercontent.com',
    sub: '1234',
    email: 'Gina@Gmail.com',
    email_verified: true,
    name: 'Gina',
    exp: maintenant + 3600,
    iat: maintenant,
  };
  const v = new VerificateurGoogleHttp(['client-web.apps.googleusercontent.com', 'autre'], {
    envoyer: fauxFetch,
    maintenant: () => maintenant * 1000,
  });

  test('jeton valide : identité lue, e-mail en minuscules', async () => {
    const id = await v.verifier(jeton(base));
    assert.deepEqual(id, { sub: '1234', email: 'gina@gmail.com', nom: 'Gina' });
  });

  test('audience, émetteur, expiration, e-mail non vérifié, signature : refusés', async () => {
    for (const claims of [
      { ...base, aud: 'pirate' },
      { ...base, iss: 'https://evil.example' },
      { ...base, exp: maintenant - 3600 },
      { ...base, email_verified: false },
    ])
      await assert.rejects(v.verifier(jeton(claims)), { code: 'GOOGLE_JETON_INVALIDE' });
    const t = jeton(base);
    await assert.rejects(v.verifier(t.slice(0, -4) + 'AAAA'), { code: 'GOOGLE_JETON_INVALIDE' });
    await assert.rejects(v.verifier(jeton(base, 'inconnue')), { code: 'GOOGLE_JETON_INVALIDE' });
    await assert.rejects(v.verifier('abc'), { code: 'GOOGLE_JETON_INVALIDE' });
  });

  test('non configuré : 503 SERVICE_INDISPONIBLE', async () => {
    const nc = new VerificateurGoogleHttp(audiencesGoogle({}));
    assert.equal(nc.configure, false);
    await assert.rejects(nc.verifier(jeton(base)), { code: 'SERVICE_INDISPONIBLE' });
    assert.deepEqual(audiencesGoogle({ GOOGLE_CLIENT_IDS: ' a , b,' }), ['a', 'b']);
  });
});

describe('fournisseurs d’e-mail', () => {
  test('expéditeur « Nom <adresse> »', () => {
    assert.deepEqual(lireExpediteur('Dschang Saveurs <no-reply@ds.cm>'), {
      nom: 'Dschang Saveurs',
      email: 'no-reply@ds.cm',
    });
    assert.deepEqual(lireExpediteur('a@b.cm'), { email: 'a@b.cm' });
  });

  test('Brevo et Resend : requêtes conformes ; refus → erreur', async () => {
    const appels: Array<{ url: string; init: RequestInit }> = [];
    const ok = (async (url: string, init: RequestInit) => {
      appels.push({ url, init });
      return new Response('{}', { status: 201 });
    }) as unknown as typeof fetch;
    const m1 = { a: 'x@y.cm', sujet: 'S', texte: 'T 123456' };
    await new EnvoyeurEmailBrevo({ cle: 'k', expediteur: 'DS <n@ds.cm>', envoyer: ok }).envoyer(m1);
    await new EnvoyeurEmailResend({ cle: 'r', expediteur: 'DS <n@ds.cm>', envoyer: ok }).envoyer(
      m1,
    );
    assert.equal(appels[0]!.url, 'https://api.brevo.com/v3/smtp/email');
    assert.equal((appels[0]!.init.headers as Record<string, string>)['api-key'], 'k');
    const corpsBrevo = JSON.parse(appels[0]!.init.body as string);
    assert.deepEqual(corpsBrevo.sender, { email: 'n@ds.cm', name: 'DS' });
    assert.deepEqual(corpsBrevo.to, [{ email: 'x@y.cm' }]);
    assert.equal(appels[1]!.url, 'https://api.resend.com/emails');
    assert.equal((appels[1]!.init.headers as Record<string, string>).authorization, 'Bearer r');
    const ko = (async () => new Response('non', { status: 401 })) as unknown as typeof fetch;
    await assert.rejects(
      new EnvoyeurEmailBrevo({ cle: 'k', expediteur: 'n@ds.cm', envoyer: ko }).envoyer(m1),
    );
  });

  test('choix par EMAIL_FOURNISSEUR ; clés manquantes et nom inconnu refusés', () => {
    assert.equal(creerEnvoyeurEmail({}).constructor.name, 'EnvoyeurEmailConsole');
    assert.throws(() => creerEnvoyeurEmail({ EMAIL_FOURNISSEUR: 'brevo' }), /BREVO_CLE_API/);
    assert.throws(() => creerEnvoyeurEmail({ EMAIL_FOURNISSEUR: 'smtp' }), /SMTP_HOTE/);
    assert.throws(() => creerEnvoyeurEmail({ EMAIL_FOURNISSEUR: 'pigeon' }), /inconnu/);
    assert.equal(
      creerEnvoyeurEmail({
        EMAIL_FOURNISSEUR: 'resend',
        RESEND_CLE_API: 'r',
        EMAIL_EXPEDITEUR: 'a@b.cm',
      }).constructor.name,
      'EnvoyeurEmailResend',
    );
  });
});

describe('compte administrateur par défaut', () => {
  test('admin@gmail.com créé si ADMIN_EMAIL est vide ; rien sans mot de passe', async () => {
    const { amorcer } = await import('../src/outils/amorcage.js');
    const journal: string[] = [];
    await amorcer(m.app, { ADMIN_EMAIL: '' }, (x) => journal.push(x));
    assert.equal(m.utilisateurs.utilisateurs.size, 0);
    assert.match(journal[0]!, /ADMIN_MOT_DE_PASSE vide/);
    await amorcer(m.app, { ADMIN_MOT_DE_PASSE: 'un-mot-de-passe-long' }, (x) => journal.push(x));
    const admin = await m.utilisateurs.parEmail('admin@gmail.com');
    assert.deepEqual(admin?.roles, ['client', 'admin']);
    const c = await http()
      .post('/auth/connexion')
      .send({ email: 'admin@gmail.com', motDePasse: 'un-mot-de-passe-long' });
    assert.equal(c.status, 200);
    await assert.rejects(
      amorcer(m.app, { ADMIN_MOT_DE_PASSE: 'court' }, () => undefined),
      /12 caractères/,
    );
  });

  test('mot de passe changé dans la configuration : le nouveau remplace l’ancien, une seule fois', async () => {
    const { amorcer } = await import('../src/outils/amorcage.js');
    const journal: string[] = [];
    const demarrer = (motDePasse: string) =>
      amorcer(m.app, { ADMIN_MOT_DE_PASSE: motDePasse }, (x) => journal.push(x));
    const connexion = async (motDePasse: string) =>
      (await http().post('/auth/connexion').send({ email: 'admin@gmail.com', motDePasse })).status;

    await demarrer('ancien-mot-de-passe');
    await demarrer('nouveau-mot-de-passe');
    assert.equal(await connexion('ancien-mot-de-passe'), 401);
    assert.equal(await connexion('nouveau-mot-de-passe'), 200);
    assert.equal(m.utilisateurs.utilisateurs.size, 1);

    const lignes = journal.length;
    await demarrer('nouveau-mot-de-passe');
    assert.equal(journal.length, lignes, 'rien ne change au redémarrage suivant');
    assert.ok(!journal.join().includes('nouveau-mot-de-passe'), 'jamais écrit dans le journal');
  });

  test('mot de passe changé dans l’app : gardé au redémarrage, sauf si la variable change', async () => {
    const { amorcer } = await import('../src/outils/amorcage.js');
    const demarrer = (motDePasse: string) =>
      amorcer(m.app, { ADMIN_MOT_DE_PASSE: motDePasse }, () => undefined);
    const connecter = (motDePasse: string) =>
      http().post('/auth/connexion').send({ email: 'admin@gmail.com', motDePasse });

    await demarrer('mot-de-passe-render');
    const session = (await connecter('mot-de-passe-render')).body;
    const changer = (corps: object) =>
      http().post('/moi/mot-de-passe').set('x-utilisateur-id', session.utilisateur.id).send(corps);

    const faux = await changer({ actuel: 'pas-le-bon', nouveau: 'choisi-dans-l-app' });
    assert.equal(faux.status, 403);
    assert.equal(faux.body.code, 'MOT_DE_PASSE_INCORRECT');
    const court = await changer({ actuel: 'mot-de-passe-render', nouveau: 'onze-lettre' });
    assert.equal(court.status, 400, '12 caractères pour un administrateur');

    const ok = await changer({ actuel: 'mot-de-passe-render', nouveau: 'choisi-dans-l-app' });
    assert.equal(ok.status, 200, JSON.stringify(ok.body));
    assert.ok(ok.body.jetonAcces && ok.body.jetonRafraichissement);
    assert.equal(ok.body.utilisateur.hashMotDePasse, undefined, 'jamais le hash');

    await demarrer('mot-de-passe-render');
    assert.equal((await connecter('choisi-dans-l-app')).status, 200, 'gardé au redémarrage');
    assert.equal((await connecter('mot-de-passe-render')).status, 401);

    await demarrer('nouvelle-variable-render');
    assert.equal((await connecter('nouvelle-variable-render')).status, 200, 'secours si oublié');
    assert.equal((await connecter('choisi-dans-l-app')).status, 401);
  });

  test('changer de mot de passe : refusé sans connexion et pour un compte sans mot de passe', async () => {
    const corps = { actuel: 'x', nouveau: 'un-mot-de-passe-long' };
    assert.equal((await http().post('/moi/mot-de-passe').send(corps)).status, 401);
    const id = '11111111-1111-4111-8111-111111111111';
    await m.utilisateurs.creer(
      { id, nom: 'Awa', email: 'awa@exemple.cm', roles: ['client'], langue: 'fr' },
      {} as never,
    );
    const r = await http().post('/moi/mot-de-passe').set('x-utilisateur-id', id).send(corps);
    assert.equal(r.body.code, 'MOT_DE_PASSE_INCORRECT');
  });

  test('compte créé avant par code e-mail : devient admin et peut se connecter', async () => {
    const { amorcer } = await import('../src/outils/amorcage.js');
    await m.utilisateurs.creer(
      { id: 'u1', nom: 'Awa', email: 'awa@exemple.cm', roles: ['client'], langue: 'fr' },
      {} as never,
    );
    await amorcer(
      m.app,
      { ADMIN_EMAIL: 'awa@exemple.cm', ADMIN_MOT_DE_PASSE: 'un-mot-de-passe-long' },
      () => undefined,
    );
    const c = await http()
      .post('/auth/connexion')
      .send({ email: 'awa@exemple.cm', motDePasse: 'un-mot-de-passe-long' });
    assert.equal(c.status, 200);
    assert.ok(c.body.utilisateur.roles.includes('admin'));
  });
});
