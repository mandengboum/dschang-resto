import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { signatureValide } from '../src/domaine/signature.js';
import { RAISON_REFUS_SIMULE, Simulateur } from '../src/fournisseurs/simulateur.js';
import { attendreQue } from './doubles.js';

const SECRET = 'secret-simulateur';

function simulateur(delaiMs = 30) {
  const envois: { url: string; corps: string; enTetes: Record<string, string> }[] = [];
  const s = new Simulateur({
    secret: SECRET,
    urlNotification: 'http://paiements/paiements/notifications/simulateur',
    delaiMs,
    envoyer: async (url, corps, enTetes) => {
      envois.push({ url, corps, enTetes });
      return 200;
    },
  });
  return { s, envois };
}

const demande = (telephone: string) => ({
  paiementId: randomUUID(),
  montant: 3500,
  operateur: 'mtn' as const,
  telephone,
});

test('numéro ne finissant pas par 0 : notification signée « reussi » après le délai', async () => {
  const { s, envois } = simulateur();
  const d = demande('+237690120123');
  const { referenceAgregateur } = await s.initier(d);
  assert.match(referenceAgregateur, /^SIM-/);
  assert.equal(envois.length, 0, 'rien avant le délai');
  assert.deepEqual(await s.lireStatut(referenceAgregateur), { statut: 'en_attente' });

  await attendreQue(() => envois.length > 0);
  assert.equal(envois.length, 1);
  const [e] = envois;
  assert.equal(e!.url, 'http://paiements/paiements/notifications/simulateur');
  assert.ok(signatureValide(e!.corps, e!.enTetes['x-signature'], SECRET));
  assert.deepEqual(JSON.parse(e!.corps), {
    reference: referenceAgregateur,
    referenceMarchand: d.paiementId,
    statut: 'reussi',
    montant: 3500,
  });
  assert.deepEqual(await s.lireStatut(referenceAgregateur), { statut: 'reussi' });
});

test('numéro finissant par 0 : notification « echoue »', async () => {
  const { s, envois } = simulateur();
  const { referenceAgregateur } = await s.initier(demande('+237690120120'));
  await attendreQue(() => envois.length > 0);
  const corps = JSON.parse(envois[0]!.corps);
  assert.equal(corps.statut, 'echoue');
  assert.equal(corps.raison, RAISON_REFUS_SIMULE);
  assert.deepEqual(await s.lireStatut(referenceAgregateur), {
    statut: 'echoue',
    raison: RAISON_REFUS_SIMULE,
  });
});

test('délai de 5 s par défaut', async () => {
  const s = new Simulateur({
    secret: SECRET,
    urlNotification: 'http://x',
    envoyer: async () => 200,
  });
  const { referenceAgregateur } = await s.initier(demande('+237690120123'));
  assert.deepEqual(await s.lireStatut(referenceAgregateur), { statut: 'en_attente' });
  s.arreter();
});

test('verifierNotification lit une notification qu’il a signée et refuse une altération', async () => {
  const { s, envois } = simulateur();
  const d = demande('+237690120123');
  await s.initier(d);
  await attendreQue(() => envois.length > 0);
  const { corps, enTetes } = envois[0]!;
  const n = s.verifierNotification(Buffer.from(corps), enTetes);
  assert.equal(n?.paiementId, d.paiementId);
  assert.equal(n?.statut, 'reussi');
  assert.equal(
    s.verifierNotification(Buffer.from(corps.replace('reussi', 'echoue')), enTetes),
    null,
  );
  assert.equal(s.verifierNotification(Buffer.from(corps), {}), null);
});

test('réessaie la notification si le service répond 5xx', async () => {
  let appels = 0;
  const s = new Simulateur({
    secret: SECRET,
    urlNotification: 'http://x',
    delaiMs: 1,
    envoyer: async () => (++appels === 1 ? 503 : 200),
  });
  await s.initier(demande('+237690120123'));
  await attendreQue(() => appels >= 2);
  assert.equal(appels, 2);
});

test('référence inconnue : échec', async () => {
  const { s } = simulateur();
  assert.equal((await s.lireStatut('SIM-inconnue')).statut, 'echoue');
});

test('le secret est obligatoire', () => {
  assert.throws(() => new Simulateur({ secret: '', urlNotification: 'http://x' }));
});
