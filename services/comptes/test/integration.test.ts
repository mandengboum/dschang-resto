import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { Redis } from 'ioredis';
import pg from 'pg';
import { connect } from '@nats-io/transport-node';
import { jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux, type Evenement, type Role } from '@resto/contracts';
import { StockageCodesRedis } from '../src/infra/codes.redis.js';
import { DepotJetonsPg } from '../src/infra/depot-jetons.pg.js';
import { DepotUtilisateursPg } from '../src/infra/depot-utilisateurs.pg.js';
import { PublieurOutboxNats } from '../src/infra/outbox.nats.js';
import { migrer } from '../src/infra/pg.js';

// Intégration sur PostgreSQL, Redis et NATS de Docker Compose ou de la CI (voir CONTRIBUTING.md).
// Travaille dans une base jetable `comptes_test`, créée à partir de DATABASE_URL, jamais dans `comptes`.
// Ignorée sans DATABASE_URL, pour que `pnpm test` passe sans infrastructure.
const URL_BASE = process.env.DATABASE_URL;
const ignorer = URL_BASE ? false : 'DATABASE_URL absente';

async function preparerBaseDeTest(): Promise<string> {
  const admin = new pg.Client({ connectionString: URL_BASE });
  await admin.connect();
  const { rowCount } = await admin.query(
    "SELECT 1 FROM pg_database WHERE datname = 'comptes_test'",
  );
  if (!rowCount) await admin.query('CREATE DATABASE comptes_test');
  await admin.end();
  const url = new URL(URL_BASE!);
  url.pathname = '/comptes_test';
  return url.toString();
}

describe('intégration PostgreSQL / Redis / NATS', { skip: ignorer }, () => {
  let pool: pg.Pool;
  let redis: Redis;

  before(async () => {
    pool = new pg.Pool({ connectionString: await preparerBaseDeTest() });
    await pool.query(
      'DROP TABLE IF EXISTS outbox, jetons_rafraichissement, utilisateurs, schema_migrations',
    );
    redis = new Redis(process.env.REDIS_URL ?? 'redis://localhost:6379');
  });
  after(async () => {
    await pool?.end();
    redis?.disconnect();
  });

  function evenement(utilisateurId: string): Evenement<'comptes.utilisateur.cree'> {
    return {
      id: randomUUID(),
      sujet: 'comptes.utilisateur.cree',
      version: 1,
      produitLe: new Date().toISOString(),
      donnees: { utilisateurId, roles: ['client'], langue: 'fr' },
    };
  }

  test('migrations appliquées une seule fois', async () => {
    assert.deepEqual(await migrer(pool), [
      '001_initial',
      '002_statut_compte',
      '003_profil_google',
      '004_conditions',
      '005_role_client_pour_tous',
    ]);
    assert.deepEqual(await migrer(pool), []);
  });

  test('migration 005 : un compte sans le rôle client le reçoit, avec son événement', async () => {
    const id = randomUUID();
    await pool.query("INSERT INTO utilisateurs (id, nom, email, roles) VALUES ($1, 'A', $2, $3)", [
      id,
      `${id}@ex.cm`,
      ['admin'],
    ]);
    await pool.query("DELETE FROM schema_migrations WHERE version = '005_role_client_pour_tous'");
    await migrer(pool);
    const depot = new DepotUtilisateursPg(pool);
    assert.deepEqual((await depot.parId(id))?.roles, ['client', 'admin']);
    const { rows } = await pool.query('SELECT id, enveloppe FROM outbox WHERE sujet = $1', [
      'comptes.utilisateur.roles_modifies',
    ]);
    assert.equal(rows.length, 1);
    assert.equal(rows[0].enveloppe.id, rows[0].id);
    assert.equal(new Date(rows[0].enveloppe.produitLe).toISOString(), rows[0].enveloppe.produitLe);
    assert.deepEqual(rows[0].enveloppe.donnees, { utilisateurId: id, roles: ['client', 'admin'] });
    await pool.query('DELETE FROM outbox');
  });

  test('utilisateur et outbox dans la même transaction ; doublons traduits en codes métier', async () => {
    const depot = new DepotUtilisateursPg(pool);
    const id = randomUUID();
    const tel = `+2376${Math.floor(Math.random() * 1e8)
      .toString()
      .padStart(8, '0')}`;
    await depot.creer(
      { id, nom: 'Awa', telephone: tel, roles: ['client'], langue: 'fr' },
      evenement(id),
    );
    assert.equal((await depot.parTelephone(tel))?.id, id);
    const { rows } = await pool.query(
      "SELECT sujet FROM outbox WHERE enveloppe->>'id' IS NOT NULL",
    );
    assert.ok(rows.some((r) => r.sujet === 'comptes.utilisateur.cree'));

    const autre = randomUUID();
    const avant = (await pool.query('SELECT count(*)::int AS n FROM outbox')).rows[0].n;
    await assert.rejects(
      depot.creer(
        { id: autre, nom: 'X', telephone: tel, roles: ['client'], langue: 'fr' },
        evenement(autre),
      ),
      { code: 'TELEPHONE_DEJA_UTILISE' },
    );
    const apres = (await pool.query('SELECT count(*)::int AS n FROM outbox')).rows[0].n;
    assert.equal(apres, avant, 'pas d’événement sans utilisateur');

    const e1 = randomUUID();
    await depot.creer(
      { id: e1, nom: 'E', email: 'e@ex.cm', hashMotDePasse: 'h', roles: ['client'], langue: 'fr' },
      evenement(e1),
    );
    const e2 = randomUUID();
    await assert.rejects(
      depot.creer(
        { id: e2, nom: 'E', email: 'e@ex.cm', roles: ['client'], langue: 'fr' },
        evenement(e2),
      ),
      { code: 'EMAIL_DEJA_UTILISE' },
    );
    assert.equal((await depot.parEmail('e@ex.cm'))?.hashMotDePasse, 'h');
    assert.equal((await depot.parId(e1)) && 'hashMotDePasse' in (await depot.parId(e1))!, false);
    const evt = (roles: Role[]): Evenement<'comptes.utilisateur.roles_modifies'> => ({
      id: randomUUID(),
      sujet: 'comptes.utilisateur.roles_modifies',
      version: 1,
      produitLe: new Date().toISOString(),
      donnees: { utilisateurId: e1, roles },
    });
    const avantRoles = (await pool.query('SELECT count(*)::int AS n FROM outbox')).rows[0].n;
    assert.deepEqual(await depot.ajouterRole(e1, 'admin', evt), ['client', 'admin']);
    assert.equal(await depot.ajouterRole(e1, 'admin', evt), null, 'déjà présent : rien');
    assert.equal(
      (await pool.query('SELECT count(*)::int AS n FROM outbox')).rows[0].n,
      avantRoles + 1,
      'un seul roles_modifies',
    );
    assert.deepEqual((await depot.parId(e1))?.roles, ['client', 'admin']);
    const n0 = (await pool.query('SELECT count(*)::int AS n FROM outbox')).rows[0].n;
    const defini = await depot.definirRoles(e1, ['client', 'livreur'], evt);
    assert.deepEqual(defini?.roles, ['client', 'livreur']);
    assert.equal(defini?.statut, 'actif');
    assert.deepEqual((await depot.definirRoles(e1, ['client', 'livreur'], evt))?.roles, [
      'client',
      'livreur',
    ]);
    assert.equal(
      (await pool.query('SELECT count(*)::int AS n FROM outbox')).rows[0].n,
      n0 + 1,
      'inchangé : pas de second événement',
    );
    assert.equal(await depot.definirRoles(randomUUID(), ['client'], evt), null);
  });

  test('profil : photo, quartier, adresse, téléphone ; identifiant Google', async () => {
    const depot = new DepotUtilisateursPg(pool);
    const id = randomUUID();
    const g = randomUUID();
    await depot.creer(
      {
        id,
        nom: 'Gina',
        email: `${id}@ex.cm`,
        roles: ['client'],
        langue: 'fr',
        googleSub: g,
        photoUrl: 'https://ex.cm/p.jpg',
      },
      evenement(id),
    );
    assert.equal((await depot.parGoogle(g))?.id, id);
    assert.equal((await depot.parId(id))?.photoUrl, 'https://ex.cm/p.jpg');
    const tel = `+2376${Math.floor(Math.random() * 1e8)
      .toString()
      .padStart(8, '0')}`;
    const u = await depot.modifier(id, {
      quartier: 'foto',
      adresse: 'Face pharmacie',
      telephone: tel,
      photoUrl: null,
    });
    assert.equal(u?.quartier, 'foto');
    assert.equal(u?.adresse, 'Face pharmacie');
    assert.equal(u?.telephone, tel);
    assert.equal(u?.photoUrl, undefined);
    const autre = randomUUID();
    await depot.creer(
      { id: autre, nom: 'B', email: `${autre}@ex.cm`, roles: ['client'], langue: 'fr' },
      evenement(autre),
    );
    await assert.rejects(depot.modifier(autre, { telephone: tel }), {
      code: 'TELEPHONE_DEJA_UTILISE',
    });
    const sub2 = randomUUID();
    await depot.lierGoogle(autre, sub2);
    assert.equal((await depot.parGoogle(sub2))?.id, autre);
  });

  test('admin : liste filtrée, recherche littérale, suspension', async () => {
    const depot = new DepotUtilisateursPg(pool);
    const marque = `Zz${Date.now()}`;
    const ids = [randomUUID(), randomUUID()];
    for (const [i, id] of ids.entries()) {
      await depot.creer(
        {
          id,
          nom: `${marque} ${i}`,
          email: `${marque.toLowerCase()}${i}@exemple.cm`,
          roles: i ? ['client', 'restaurateur'] : ['client'],
          langue: 'fr',
        },
        evenement(id),
      );
    }
    const r = await depot.lister({ q: marque }, 1, 10);
    assert.equal(r.total, 2);
    assert.equal(r.elements[0]!.statut, 'actif');
    assert.ok(r.elements[0]!.creeLe);
    assert.equal((await depot.lister({ q: marque, role: 'restaurateur' }, 1, 10)).total, 1);
    assert.equal((await depot.lister({ q: '%' + marque }, 1, 10)).total, 0, '% littéral');
    const s = await depot.changerStatut(ids[0]!, 'suspendu', 'motif');
    assert.equal(s?.statut, 'suspendu');
    assert.equal(await depot.statut(ids[0]!), 'suspendu');
    assert.equal((await depot.lister({ q: marque, statut: 'suspendu' }, 1, 10)).total, 1);
    assert.equal(await depot.changerStatut(randomUUID(), 'actif'), null);
  });

  test('admin : modification, contacts en double, Google détaché si l’e-mail change', async () => {
    const depot = new DepotUtilisateursPg(pool);
    const creer = async (champs: { telephone?: string; email?: string; googleSub?: string }) => {
      const id = randomUUID();
      await depot.creer(
        { id, nom: 'À modifier', roles: ['client'], langue: 'fr', ...champs },
        {
          id: randomUUID(),
          sujet: 'comptes.utilisateur.cree',
          version: 1,
          produitLe: new Date().toISOString(),
          donnees: { utilisateurId: id, roles: ['client'], langue: 'fr' },
        },
      );
      return id;
    };
    const autre = await creer({ telephone: '+237699000001', email: 'pris@exemple.cm' });
    const sub = randomUUID();
    const id = await creer({ email: 'avant@exemple.cm', googleSub: sub });

    const nomme = await depot.modifierAdmin(id, { nom: 'Nouveau nom', email: 'avant@exemple.cm' });
    assert.equal(nomme?.nom, 'Nouveau nom');
    assert.equal(nomme?.langue, 'fr');
    assert.equal((await depot.parGoogle(sub))?.id, id, 'même e-mail : lien Google gardé');

    const change = await depot.modifierAdmin(id, {
      email: 'apres@exemple.cm',
      telephone: '+237699000002',
    });
    assert.equal(change?.email, 'apres@exemple.cm');
    assert.equal(change?.telephone, '+237699000002');
    assert.equal(await depot.parGoogle(sub), null);

    const code = (c: string) => ({ code: c });
    await assert.rejects(
      depot.modifierAdmin(id, { email: 'pris@exemple.cm' }),
      code('EMAIL_DEJA_UTILISE'),
    );
    await assert.rejects(
      depot.modifierAdmin(id, { telephone: '+237699000001' }),
      code('TELEPHONE_DEJA_UTILISE'),
    );
    await assert.rejects(
      depot.modifierAdmin(id, { email: null, telephone: null }),
      code('VALIDATION'),
    );
    assert.equal(await depot.modifierAdmin(randomUUID(), { nom: 'X' }), null);
    await pool.query('DELETE FROM utilisateurs WHERE id = ANY($1)', [[id, autre]]);
  });

  test('un jeton de rafraîchissement ne se consomme qu’une fois, même en parallèle', async () => {
    const u = randomUUID();
    await new DepotUtilisateursPg(pool).creer(
      { id: u, nom: 'J', email: `${u}@ex.cm`, roles: ['client'], langue: 'fr' },
      evenement(u),
    );
    const depot = new DepotJetonsPg(pool);
    const id = randomUUID();
    const famille = randomUUID();
    await depot.enregistrer({
      id,
      utilisateurId: u,
      familleId: famille,
      hash: randomUUID(),
      expireLe: new Date(Date.now() + 1e6),
    });
    const resultats = await Promise.all([1, 2, 3, 4].map(() => depot.consommer(id, new Date())));
    assert.equal(resultats.filter(Boolean).length, 1);
    await depot.revoquerFamille(famille, new Date());
    const [{ revoque_le }] = (
      await pool.query('SELECT revoque_le FROM jetons_rafraichissement WHERE id = $1', [id])
    ).rows;
    assert.ok(revoque_le);
  });

  test('accord aux conditions enregistré, puis suppression : compte et jetons effacés', async () => {
    const depot = new DepotUtilisateursPg(pool);
    const id = randomUUID();
    await depot.creer(
      { id, nom: 'A', email: `${id}@ex.cm`, roles: ['client'], langue: 'fr' },
      evenement(id),
    );
    assert.equal((await depot.parId(id))?.conditionsVersion, undefined);
    const accord = { version: '2026-12-27', le: new Date('2026-12-27T10:00:00Z') };
    assert.equal((await depot.accepterConditions(id, accord))?.conditionsVersion, '2026-12-27');
    await new DepotJetonsPg(pool).enregistrer({
      id: randomUUID(),
      utilisateurId: id,
      familleId: randomUUID(),
      hash: randomUUID(),
      expireLe: new Date(Date.now() + 1e6),
    });
    const e = {
      id: randomUUID(),
      sujet: 'comptes.utilisateur.supprime' as const,
      version: 1 as const,
      produitLe: new Date().toISOString(),
      donnees: { utilisateurId: id, restaurantIds: [] },
    };
    assert.equal(await depot.supprimer(id, e), true);
    assert.equal(await depot.supprimer(id, { ...e, id: randomUUID() }), false);
    assert.equal(await depot.parId(id), null);
    const compter = async (sql: string) =>
      Number((await pool.query<{ n: string }>(sql, [id])).rows[0]!.n);
    assert.equal(
      await compter(
        'SELECT count(*) AS n FROM jetons_rafraichissement WHERE utilisateur_id = $1::uuid',
      ),
      0,
    );
    assert.equal(
      await compter(
        "SELECT count(*) AS n FROM outbox WHERE sujet = 'comptes.utilisateur.supprime' AND enveloppe->'donnees'->>'utilisateurId' = $1::text",
      ),
      1,
    );
  });

  test('Redis : code avec TTL de 5 min, essais comptés, fenêtre d’envoi de 15 min', async () => {
    const s = new StockageCodesRedis(redis);
    const tel = `+237699${Date.now() % 1e6}`;
    assert.equal(await s.compterEnvoi(tel, 900), 1);
    assert.equal(await s.compterEnvoi(tel, 900), 2);
    const ttlEnvois = await redis.ttl(`comptes:envois:${tel}`);
    assert.ok(ttlEnvois > 890 && ttlEnvois <= 900);

    assert.equal(await s.essayer(tel, 'h', 5), 'absent');
    await s.enregistrer(tel, 'h', 300);
    const ttl = await redis.ttl(`comptes:code:${tel}`);
    assert.ok(ttl > 290 && ttl <= 300);
    assert.equal(await s.essayer(tel, 'x', 2), 'invalide');
    assert.equal(await s.essayer(tel, 'h', 2), 'ok');
    assert.equal(await s.essayer(tel, 'x', 2), 'invalide');
    assert.equal(await s.essayer(tel, 'h', 2), 'bloque');
    await s.enregistrer(tel, 'h2', 300);
    assert.equal(await s.essayer(tel, 'h2', 2), 'ok', 'nouveau code : essais remis à zéro');
    await s.supprimer(tel);
    assert.equal(await s.essayer(tel, 'h2', 2), 'absent');
  });

  test(
    'requêtes internes par NATS (request/reply, groupe comptes)',
    { skip: process.env.NATS_URL ? false : 'NATS_URL absente' },
    async () => {
      const { DepotUtilisateursPg: D } = await import('../src/infra/depot-utilisateurs.pg.js');
      const { ComptesService } = await import('../src/domaine/comptes.service.js');
      const { ServiceRequetesInternes } = await import('../src/nats/requetes-internes.js');
      const { RepondeurNats } = await import('../src/nats/repondeur.nats.js');
      const depot = new D(pool);
      const comptes = new ComptesService(
        depot,
        {} as never,
        {} as never,
        { maintenant: () => new Date() },
        4,
        {} as never,
        {} as never,
        {} as never,
        {} as never,
      );
      const repondeur = new RepondeurNats(new ServiceRequetesInternes(comptes));
      await repondeur.onApplicationBootstrap();
      const nc = await connect({ servers: process.env.NATS_URL });
      try {
        const tel = `+2376${Math.floor(Math.random() * 1e8)
          .toString()
          .padStart(8, '0')}`;
        let r: { utilisateurId?: string; cree?: boolean; erreur?: unknown } = {};
        for (let i = 0; i < 20; i++) {
          try {
            const msg = await nc.request(
              'comptes.utilisateur.ajouter_role',
              JSON.stringify({ role: 'livreur', telephone: tel, nom: 'Moussa' }),
              { timeout: 2000 },
            );
            r = msg.json();
            break;
          } catch {
            await new Promise((ok) => setTimeout(ok, 100)); // abonnement pas encore prêt
          }
        }
        assert.equal(r.cree, true);
        assert.deepEqual((await depot.parTelephone(tel))?.roles, ['client', 'livreur']);
        const contact = await nc.request(
          'comptes.utilisateur.contact',
          JSON.stringify({ utilisateurId: r.utilisateurId }),
          { timeout: 2000 },
        );
        assert.deepEqual(contact.json(), { langue: 'fr', nom: 'Moussa', telephone: tel });
        const invalide = await nc.request('comptes.utilisateur.contact', 'pas du json', {
          timeout: 2000,
        });
        assert.deepEqual(invalide.json(), { erreur: { code: 'VALIDATION' } });
      } finally {
        await nc.close();
        await repondeur.onModuleDestroy();
      }
    },
  );

  test(
    'flux COMPTES créé au démarrage, sans attendre de publication',
    { skip: process.env.NATS_URL ? false : 'NATS_URL absente' },
    async () => {
      const nc = await connect({ servers: process.env.NATS_URL });
      const jsm = await jetstreamManager(nc);
      await jsm.streams.delete(FLUX.COMPTES).catch(() => undefined);
      const { rows } = await pool.query<{ id: string }>(
        'UPDATE outbox SET publie_le = now() WHERE publie_le IS NULL RETURNING id',
      );
      const publieur = new PublieurOutboxNats(pool);
      try {
        await publieur.onApplicationBootstrap();
        const info = await jsm.streams.info(FLUX.COMPTES);
        assert.deepEqual(info.config.subjects, sujetsDuFlux(FLUX.COMPTES));
        assert.equal(info.state.messages, 0);
      } finally {
        await publieur.onModuleDestroy();
        await pool.query('UPDATE outbox SET publie_le = NULL WHERE id = ANY($1)', [
          rows.map((r) => r.id),
        ]);
        await nc.close();
      }
    },
  );

  test(
    'outbox : publie sur le flux COMPTES avec déduplication par id',
    { skip: process.env.NATS_URL ? false : 'NATS_URL absente' },
    async () => {
      const publieur = new PublieurOutboxNats(pool);
      try {
        let n = 0;
        while ((await publieur.publierLot()) > 0) n++;
        const nc = await connect({ servers: process.env.NATS_URL });
        const jsm = await jetstreamManager(nc);
        const info = await jsm.streams.info(FLUX.COMPTES);
        assert.deepEqual(info.config.subjects, sujetsDuFlux(FLUX.COMPTES));
        const publies = (await pool.query('SELECT id FROM outbox WHERE publie_le IS NOT NULL'))
          .rows;
        assert.ok(publies.length >= 3);
        // Republier le même id (reprise après panne) ne crée pas de doublon.
        const avant = info.state.messages;
        await pool.query('UPDATE outbox SET publie_le = NULL WHERE id = $1', [publies[0].id]);
        assert.equal(await publieur.publierLot(), 1);
        assert.equal((await jsm.streams.info(FLUX.COMPTES)).state.messages, avant);
        await nc.close();
      } finally {
        await publieur.onModuleDestroy();
      }
    },
  );
});
