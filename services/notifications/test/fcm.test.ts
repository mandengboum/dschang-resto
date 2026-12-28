import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createVerify, generateKeyPairSync } from 'node:crypto';
import { EnvoyeurFcm, lireCompteService, type CompteService } from '../src/push/envoyeur-fcm.js';

const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const compte: CompteService = {
  project_id: 'dschang-resto-test',
  client_email: 'push@dschang-resto-test.iam.gserviceaccount.com',
  private_key: privateKey.export({ type: 'pkcs8', format: 'pem' }).toString(),
};
const message = { titre: 'Suivi', texte: 'Prête', donnees: { type: 'commande_statut' } };

/** Faux Google : jeton OAuth puis envoi FCM, réponses programmables. */
function fauxGoogle(reponseEnvoi: () => Response) {
  const appels: { url: string; corps: string; auth?: string }[] = [];
  const fetcher = (async (url: string | URL, init?: RequestInit) => {
    appels.push({
      url: String(url),
      corps: String(init?.body),
      auth: (init?.headers as Record<string, string>)?.authorization,
    });
    if (String(url).includes('oauth2')) {
      return Response.json({ access_token: 'acces-1', expires_in: 3600 });
    }
    return reponseEnvoi();
  }) as typeof fetch;
  return { appels, fetcher };
}

test('OAuth : JWT RS256 signé par le compte de service, jeton gardé entre deux envois', async () => {
  const google = fauxGoogle(() => Response.json({ name: 'projects/x/messages/1' }));
  const fcm = new EnvoyeurFcm(compte, google.fetcher);
  assert.equal(await fcm.envoyer('jeton-a', message), 'ok');
  assert.equal(await fcm.envoyer('jeton-b', message), 'ok');
  assert.equal(google.appels.filter((a) => a.url.includes('oauth2')).length, 1);

  const assertion = new URLSearchParams(google.appels[0]!.corps).get('assertion')!;
  const [entete, corps, signature] = assertion.split('.');
  const verif = createVerify('RSA-SHA256').update(`${entete}.${corps}`);
  assert.ok(verif.verify(publicKey, Buffer.from(signature!, 'base64url')));
  const revendications = JSON.parse(Buffer.from(corps!, 'base64url').toString());
  assert.equal(revendications.iss, compte.client_email);
  assert.equal(revendications.scope, 'https://www.googleapis.com/auth/firebase.messaging');

  const envoi = google.appels[1]!;
  assert.equal(
    envoi.url,
    'https://fcm.googleapis.com/v1/projects/dschang-resto-test/messages:send',
  );
  assert.equal(envoi.auth, 'Bearer acces-1');
  assert.deepEqual(JSON.parse(envoi.corps), {
    message: {
      token: 'jeton-a',
      notification: { title: 'Suivi', body: 'Prête' },
      data: { type: 'commande_statut' },
      android: { priority: 'HIGH', notification: { sound: 'default' } },
      apns: { payload: { aps: { sound: 'default' } } },
      webpush: { headers: { Urgency: 'high' }, notification: { icon: 'icons/Icon-192.png' } },
    },
  });
});

test('UNREGISTERED : jeton_invalide ; autre erreur : echec', async () => {
  const refus = new EnvoyeurFcm(
    compte,
    fauxGoogle(() =>
      Response.json(
        {
          error: {
            status: 'NOT_FOUND',
            details: [
              {
                '@type': 'type.googleapis.com/google.firebase.fcm.v1.FcmError',
                errorCode: 'UNREGISTERED',
              },
            ],
          },
        },
        { status: 404 },
      ),
    ).fetcher,
  );
  assert.equal(await refus.envoyer('perime', message), 'jeton_invalide');
  const panne = new EnvoyeurFcm(
    compte,
    fauxGoogle(() => new Response('oups', { status: 503 })).fetcher,
  );
  assert.equal(await panne.envoyer('jeton', message), 'echec');
});

test('FCM_COMPTE_SERVICE : absent, JSON brut ou base64', () => {
  assert.equal(lireCompteService(undefined), null);
  assert.equal(lireCompteService('  '), null);
  const json = JSON.stringify(compte);
  assert.equal(lireCompteService(json)!.project_id, 'dschang-resto-test');
  assert.equal(
    lireCompteService(Buffer.from(json).toString('base64'))!.client_email,
    compte.client_email,
  );
  assert.throws(() => lireCompteService('{"project_id":"x"}'));
});
