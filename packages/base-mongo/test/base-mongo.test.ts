import assert from 'node:assert/strict';
import { after, before, beforeEach, test } from 'node:test';
import type { Evenement } from '@resto/contracts';
import {
  ajouterEvenement,
  BaseMongo,
  champsEnDouble,
  echapperRegex,
  entier,
  marquerTraite,
  ouNul,
  parmi,
  ReveilOutbox,
  texte,
  urlMongo,
  viderOutbox,
  type Acces,
  type Collection,
} from '../src/index.js';

interface Compte {
  _id: string;
  solde: number;
  statut: string;
  email: string | null;
}

const COLLECTIONS: Collection[] = [
  {
    nom: 'soldes',
    champs: { solde: entier(0), statut: parmi('ouvert', 'ferme'), email: ouNul(texte) },
    index: [
      {
        key: { email: 1 },
        name: 'email_unique',
        unique: true,
        partialFilterExpression: { email: { $type: 'string' } },
      },
    ],
  },
];

const base = new BaseMongo(urlMongo(), 'base_mongo_test', COLLECTIONS);
const soldes = (a: Acces) => a.col<Compte>('soldes');
const compte = (id: string, email: string | null = null): Compte => ({
  _id: id,
  solde: 0,
  statut: 'ouvert',
  email,
});
const evenement = (tx: Acces, n: number) =>
  ajouterEvenement(tx, 'comptes.utilisateur.supprime', { utilisateurId: String(n) } as never);
const numero = (e: Evenement) => (e.donnees as { utilisateurId: string }).utilisateurId;

before(() => base.migrer());
beforeEach(() => base.vider());
after(async () => {
  await base.db.dropDatabase();
  await base.fermer();
});

test('migrer : sans effet la deuxième fois, règles mises à jour si elles changent', async () => {
  assert.deepEqual(await base.migrer(), []);
  const autre = new BaseMongo(urlMongo(), 'base_mongo_test', [
    { ...COLLECTIONS[0]!, champs: { ...COLLECTIONS[0]!.champs, statut: parmi('ouvert', 'gele') } },
  ]);
  await autre.migrer();
  await assert.rejects(soldes(base.acces).inserer({ ...compte('a'), statut: 'ferme' }));
  await soldes(base.acces).inserer({ ...compte('a'), statut: 'gele' });
  await base.migrer();
  await soldes(base.acces).inserer({ ...compte('b'), statut: 'ferme' });
  await autre.fermer();
});

test('un document mal formé est refusé', async () => {
  const c = soldes(base.acces);
  await assert.rejects(c.inserer({ ...compte('a'), solde: -1 }));
  await assert.rejects(c.inserer({ ...compte('a'), solde: 1.5 }));
  const { email: _email, ...sansEmail } = compte('a');
  await assert.rejects(c.inserer(sansEmail as Compte));
  assert.equal(await c.compter({}), 0);
});

test('index unique : doublon signalé avec son champ, plusieurs null permis', async () => {
  const c = soldes(base.acces);
  await c.inserer(compte('a', 'x@y.cm'));
  await c.inserer(compte('b'));
  await c.inserer(compte('c'));
  await assert.rejects(c.inserer(compte('d', 'x@y.cm')), (e) => {
    assert.deepEqual(champsEnDouble(e), ['email']);
    return true;
  });
  assert.equal(champsEnDouble(new Error('autre')), null);
});

test('une erreur annule toute la transaction, événements compris', async () => {
  await assert.rejects(
    base.transaction(async (tx) => {
      await soldes(tx).inserer(compte('a'));
      await evenement(tx, 1);
      throw new Error('stop');
    }),
    /stop/,
  );
  assert.equal(await soldes(base.acces).compter({}), 0);
  assert.equal(await base.acces.col('outbox').compter({}), 0);
});

test('verrouiller : lectures puis écritures concurrentes sans perte', async () => {
  await soldes(base.acces).inserer(compte('a'));
  await Promise.all(
    Array.from({ length: 15 }, () =>
      base.transaction(async (tx) => {
        const lu = (await soldes(tx).verrouiller({ _id: 'a' }))!;
        await soldes(tx).modifier({ _id: 'a' }, { $set: { solde: lu.solde + 1 } });
      }),
    ),
  );
  assert.equal((await soldes(base.acces).un({ _id: 'a' }))!.solde, 15);
});

test('verrou nommé : compter puis insérer reste exact en parallèle', async () => {
  await Promise.all(
    Array.from({ length: 8 }, (_, i) =>
      base.transaction(async (tx) => {
        await tx.verrou('places');
        if ((await soldes(tx).compter({})) < 3) await soldes(tx).inserer(compte(`c${i}`));
      }),
    ),
  );
  assert.equal(await soldes(base.acces).compter({}), 3);
});

test('marquerTraite : une seule des transactions concurrentes traite l’événement', async () => {
  const vus = await Promise.all(
    Array.from({ length: 6 }, () => base.transaction((tx) => marquerTraite(tx, 'e1', 'sujet'))),
  );
  assert.equal(vus.filter(Boolean).length, 1);
});

test('insererSiAbsent : une seule insertion en parallèle, même avec un filtre et un index partiel', async () => {
  for (let essai = 0; essai < 15; essai++) {
    const email = `x${essai}@y.cm`;
    const inseres = await Promise.all(
      Array.from({ length: 6 }, (_, i) =>
        base.transaction(async (tx) => {
          await tx.col('outbox').compter({}); // Fige la vue de la transaction avant l'écriture.
          await new Promise((r) => setTimeout(r, i * 3));
          return soldes(tx).insererSiAbsent(compte(`${essai}-${i}`, email), {
            email,
            statut: { $in: ['ouvert', 'ferme'] },
          });
        }),
      ),
    );
    assert.equal(inseres.filter(Boolean).length, 1);
  }
  assert.equal(await soldes(base.acces).compter({ statut: 'ouvert' }), 15);
});

test('outbox : ordre d’écriture, arrêt au premier échec, reprise', async () => {
  await base.transaction(async (tx) => {
    for (let i = 0; i < 20; i++) await evenement(tx, i);
  });
  const publies: string[] = [];
  let echecs = 0;
  const n = await viderOutbox(
    base,
    async (e) => {
      if (publies.length === 5) throw new Error('NATS absent');
      publies.push(numero(e));
    },
    () => echecs++,
  );
  assert.deepEqual([n, echecs], [5, 1]);
  await viderOutbox(base, async (e) => void publies.push(numero(e)), assert.fail);
  assert.deepEqual(
    publies,
    Array.from({ length: 20 }, (_, i) => String(i)),
  );
  assert.equal(await viderOutbox(base, assert.fail as never, assert.fail), 0);
});

test('outbox : deux instances ne publient pas le même événement ; un bail expiré est repris', async () => {
  await base.transaction(async (tx) => {
    for (let i = 0; i < 10; i++) await evenement(tx, i);
  });
  const publies: string[] = [];
  const publier = async (e: Evenement) => {
    await new Promise((r) => setTimeout(r, 5));
    publies.push(numero(e));
  };
  await Promise.all([1, 2, 3].map(() => viderOutbox(base, publier, assert.fail)));
  assert.equal(publies.length, 10);

  await base.transaction((tx) => evenement(tx, 99));
  const verrous = base.acces.col<{ _id: string; jusqua?: Date }>('verrous');
  await verrous.modifier({ _id: 'outbox' }, { $set: { jusqua: new Date(Date.now() + 60_000) } });
  assert.equal(await viderOutbox(base, publier, assert.fail), 0);
  await verrous.modifier({ _id: 'outbox' }, { $set: { jusqua: new Date(Date.now() - 1) } });
  assert.equal(await viderOutbox(base, publier, assert.fail), 1);
});

test('réveil : un événement part dès la transaction validée, sans attendre l’intervalle', async () => {
  const publies: string[] = [];
  const reveil = new ReveilOutbox(base, async (e) => void publies.push(numero(e)), assert.fail);
  reveil.demarrer(60_000);
  await Promise.all([1, 2, 3].map((n) => base.transaction((tx) => evenement(tx, n))));
  for (let i = 0; i < 100 && publies.length < 3; i++) await new Promise((r) => setTimeout(r, 20));
  await reveil.arreter();
  assert.deepEqual(publies.sort(), ['1', '2', '3']);
});

test('echapperRegex : les caractères spéciaux sont cherchés tels quels', () => {
  assert.ok(new RegExp(echapperRegex('a.b*(c)')).test('a.b*(c)'));
  assert.ok(!new RegExp(echapperRegex('a.b')).test('axb'));
});
