import { test } from 'node:test';
import assert from 'node:assert/strict';
import { creerEnvoyeurSms } from '../src/infra/sms.js';
import { EnvoyeurSmsConsole } from '../src/infra/sms.console.js';
import { EnvoyeurSmsTwilio } from '../src/infra/sms.twilio.js';

test('SMS : console par défaut, Twilio incomplet refusé au démarrage, fournisseur inconnu refusé', () => {
  assert.ok(creerEnvoyeurSms({}) instanceof EnvoyeurSmsConsole);
  assert.throws(() => creerEnvoyeurSms({ SMS_FOURNISSEUR: 'twilio' }), /TWILIO_COMPTE_SID/);
  assert.throws(() => creerEnvoyeurSms({ SMS_FOURNISSEUR: 'pigeon' }), /inconnu/);
  assert.ok(
    creerEnvoyeurSms({
      SMS_FOURNISSEUR: 'twilio',
      TWILIO_COMPTE_SID: 'AC1',
      TWILIO_JETON: 't',
      TWILIO_EXPEDITEUR: 'DschangResto',
    }) instanceof EnvoyeurSmsTwilio,
  );
});

test('Twilio : requête authentifiée, expéditeur ou service de messagerie', async () => {
  const appels: { url: string; init: RequestInit }[] = [];
  const faux = (async (url: string, init: RequestInit) => {
    appels.push({ url, init });
    return new Response('{}', { status: 201 });
  }) as unknown as typeof fetch;
  await new EnvoyeurSmsTwilio({
    compte: 'AC1',
    jeton: 'secret',
    expediteur: 'DschangResto',
    envoyer: faux,
  }).envoyer('+237690000001', 'Code 123456');
  assert.equal(appels[0]!.url, 'https://api.twilio.com/2010-04-01/Accounts/AC1/Messages.json');
  assert.equal(
    (appels[0]!.init.headers as Record<string, string>).authorization,
    `Basic ${Buffer.from('AC1:secret').toString('base64')}`,
  );
  const corps = new URLSearchParams(String(appels[0]!.init.body));
  assert.equal(corps.get('To'), '+237690000001');
  assert.equal(corps.get('From'), 'DschangResto');

  await new EnvoyeurSmsTwilio({
    compte: 'AC1',
    jeton: 's',
    expediteur: 'MG123',
    envoyer: faux,
  }).envoyer('+237690000001', 'x');
  assert.equal(
    new URLSearchParams(String(appels[1]!.init.body)).get('MessagingServiceSid'),
    'MG123',
  );
});

test('Twilio : refus → erreur (la demande de code répond 503 au lieu de faire croire à un envoi)', async () => {
  const faux = (async () =>
    new Response('{"message":"bad"}', { status: 400 })) as unknown as typeof fetch;
  const e = new EnvoyeurSmsTwilio({ compte: 'AC1', jeton: 's', expediteur: 'X', envoyer: faux });
  await assert.rejects(e.envoyer('+237690000001', 'x'), /Twilio 400/);
});
