import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { Redis } from 'ioredis';
import { connect } from '@nats-io/transport-node';
import { jetstreamManager } from '@nats-io/jetstream';
import type { DocOutbox } from '@resto/base-mongo';
import { FLUX, sujetsDuFlux, type Evenement, type Role } from '@resto/contracts';
import { Base } from '../src/db/base.js';
import type { DocJeton, DocUtilisateur } from '../src/db/collections.js';
import { StockageCodesRedis } from '../src/infra/codes.redis.js';
import { DepotJetonsMongo } from '../src/infra/depot-jetons.mongo.js';
import { DepotUtilisateursMongo } from '../src/infra/depot-utilisateurs.mongo.js';
import { PublieurOutboxNats } from '../src/infra/outbox.nats.js';

// Intégration sur MongoDB, Redis et NATS de Docker Compose ou de la CI (voir CONTRIBUTING.md).
// Travaille dans une base jetable `comptes_test`, jamais dans `comptes`.
// Ignorée sans MONGODB_URL, pour que `pnpm test` passe sans infrastructure.
const ignorer = process.env.MONGODB_URL ? false : 'MONGODB_URL absente';

describe('intégration MongoDB / Redis / NATS', { skip: ignorer }, () => {
  let base: Base;
  let redis: Redis;

  before(async () => {
    base = new Base('comptes_test');
    await base.migrer();
    await base.vider();
    redis = new Redis(process.env.REDIS_URL ?? 'redis://localhost:6379');
  });
  after(async () => {
    await base?.fermer();
    redis?.disconnect();
  });

  const outbox = () => base.acces.col<DocOutbox>('outbox');
  const jetons = () => base.acces.col<DocJeton>('jetons_rafraichissement');
  const utilisateurs = () => base.acces.col<DocUtilisateur>('utilisateurs');

  function evenement(utilisateurId: string): Evenement<'comptes.utilisateur.cree'> {
    return {
      id: randomUUID(),
      sujet: 'comptes.utilisateur.cree',
      version: 1,
      produitLe: new Date().toISOString(),
      donnees: { utilisateurId, roles: ['client'], langue: 'fr' },
    };
  }

  test('création des collections rejouable sans effet', async () => {
    await base.migrer();
    await base.migrer();
  });

  test('changer le mot de passe ferme les sessions ouvertes de ce compte seulement', async () => {
    const depot = new DepotUtilisateursMongo(base);
    const depotJetons = new DepotJetonsMongo(base);
    const [id, autre] = [randomUUID(), randomUUID()];
    for (const u of [id, autre]) {
      await depot.creer(
        { id: u, nom: 'Awa', email: `${u}@exemple.cm`, roles: ['client'], langue: 'fr' },
        evenement(u),
      );
      await depotJetons.enregistrer({
        id: randomUUID(),
        utilisateurId: u,
        familleId: randomUUID(),
        hash: `h-${u}`,
        expireLe: new Date(Date.now() + 60_000),
      });
    }
    await depot.definirMotDePasse(id, 'nouveau-hash');
    assert.equal((await depot.parEmail(`${id}@exemple.cm`))?.hashMotDePasse, 'nouveau-hash');
    assert.ok((await depotJetons.parHash(`h-${id}`))?.revoqueLe);
    assert.equal((await depotJetons.parHash(`h-${autre}`))?.revoqueLe, undefined);

    assert.equal(await depot.motDePasseConfigure(id), null);
    await depot.retenirMotDePasseConfigure(id, 'h1');
    await depot.retenirMotDePasseConfigure(id, 'h2');
    assert.equal(await depot.motDePasseConfigure(id), 'h2');
  });

  test('utilisateur et outbox dans la même transaction ; doublons traduits en codes métier', async () => {
    const depot = new DepotUtilisateursMongo(base);
    const id = randomUUID();
    const tel = `+2376${Math.floor(Math.random() * 1e8)
      .toString()
      .padStart(8, '0')}`;
    await depot.creer(
      { id, nom: 'Awa', telephone: tel, roles: ['client'], langue: 'fr' },
      evenement(id),
    );
    assert.equal((await depot.parTelephone(tel))?.id, id);
    const [ecrit] = await outbox().trouver({ 'enveloppe.donnees.utilisateurId': id });
    assert.equal(ecrit?.sujet, 'comptes.utilisateur.cree');
    assert.equal(ecrit.enveloppe.id, ecrit._id);

    const autre = randomUUID();
    const avant = await outbox().compter({});
    await assert.rejects(
      depot.creer(
        { id: autre, nom: 'X', telephone: tel, roles: ['client'], langue: 'fr' },
        evenement(autre),
      ),
      { code: 'TELEPHONE_DEJA_UTILISE' },
    );
    const apres = await outbox().compter({});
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
    const avantRoles = await outbox().compter({});
    assert.deepEqual(await depot.ajouterRole(e1, 'admin', evt), ['client', 'admin']);
    assert.equal(await depot.ajouterRole(e1, 'admin', evt), null, 'déjà présent : rien');
    assert.equal(await outbox().compter({}), avantRoles + 1, 'un seul roles_modifies');
    assert.deepEqual((await depot.parId(e1))?.roles, ['client', 'admin']);
    const n0 = await outbox().compter({});
    const defini = await depot.definirRoles(e1, ['client', 'livreur'], evt);
    assert.deepEqual(defini?.roles, ['client', 'livreur']);
    assert.equal(defini?.statut, 'actif');
    assert.deepEqual((await depot.definirRoles(e1, ['client', 'livreur'], evt))?.roles, [
      'client',
      'livreur',
    ]);
    assert.equal(await outbox().compter({}), n0 + 1, 'inchangé : pas de second événement');
    assert.equal(await depot.definirRoles(randomUUID(), ['client'], evt), null);
  });

  test('profil : photo, quartier, adresse, téléphone ; identifiant Google', async () => {
    const depot = new DepotUtilisateursMongo(base);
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
    const depot = new DepotUtilisateursMongo(base);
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
    const depot = new DepotUtilisateursMongo(base);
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
    await utilisateurs().effacerTous({ _id: { $in: [id, autre] } });
  });

  test('un jeton de rafraîchissement ne se consomme qu’une fois, même en parallèle', async () => {
    const u = randomUUID();
    await new DepotUtilisateursMongo(base).creer(
      { id: u, nom: 'J', email: `${u}@ex.cm`, roles: ['client'], langue: 'fr' },
      evenement(u),
    );
    const depot = new DepotJetonsMongo(base);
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
    assert.ok((await jetons().un({ _id: id }))?.revoque_le);
  });

  test('accord aux conditions enregistré, puis suppression : compte et jetons effacés', async () => {
    const depot = new DepotUtilisateursMongo(base);
    const id = randomUUID();
    await depot.creer(
      { id, nom: 'A', email: `${id}@ex.cm`, roles: ['client'], langue: 'fr' },
      evenement(id),
    );
    assert.equal((await depot.parId(id))?.conditionsVersion, undefined);
    const accord = { version: '2026-12-27', le: new Date('2026-12-27T10:00:00Z') };
    assert.equal((await depot.accepterConditions(id, accord))?.conditionsVersion, '2026-12-27');
    await new DepotJetonsMongo(base).enregistrer({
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
    assert.equal(await jetons().compter({ utilisateur_id: id }), 0);
    assert.equal(
      await outbox().compter({
        sujet: 'comptes.utilisateur.supprime',
        'enveloppe.donnees.utilisateurId': id,
      }),
      1,
    );
    await assert.rejects(
      new DepotJetonsMongo(base).enregistrer({
        id: randomUUID(),
        utilisateurId: id,
        familleId: randomUUID(),
        hash: randomUUID(),
        expireLe: new Date(Date.now() + 1e6),
      }),
      'pas de jeton pour un compte supprimé',
    );
    assert.equal(await jetons().compter({ utilisateur_id: id }), 0);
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
      const { DepotUtilisateursMongo: D } =
        await import('../src/infra/depot-utilisateurs.mongo.js');
      const { ComptesService } = await import('../src/domaine/comptes.service.js');
      const { ServiceRequetesInternes } = await import('../src/nats/requetes-internes.js');
      const { RepondeurNats } = await import('../src/nats/repondeur.nats.js');
      const depot = new D(base);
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
      const ids = (await outbox().trouver({ publie_le: null })).map((e) => e._id);
      await outbox().modifierTous({ _id: { $in: ids } }, { $set: { publie_le: new Date() } });
      const publieur = new PublieurOutboxNats(base);
      try {
        await publieur.onApplicationBootstrap();
        const info = await jsm.streams.info(FLUX.COMPTES);
        assert.deepEqual(info.config.subjects, sujetsDuFlux(FLUX.COMPTES));
        assert.equal(info.state.messages, 0);
      } finally {
        await publieur.onModuleDestroy();
        await outbox().modifierTous({ _id: { $in: ids } }, { $set: { publie_le: null } });
        await nc.close();
      }
    },
  );

  test(
    'outbox : publie sur le flux COMPTES avec déduplication par id',
    { skip: process.env.NATS_URL ? false : 'NATS_URL absente' },
    async () => {
      const publieur = new PublieurOutboxNats(base);
      try {
        let n = 0;
        while ((await publieur.publierLot()) > 0) n++;
        const nc = await connect({ servers: process.env.NATS_URL });
        const jsm = await jetstreamManager(nc);
        const info = await jsm.streams.info(FLUX.COMPTES);
        assert.deepEqual(info.config.subjects, sujetsDuFlux(FLUX.COMPTES));
        const publies = await outbox().trouver({ publie_le: { $ne: null } });
        assert.ok(publies.length >= 3);
        // Republier le même id (reprise après panne) ne crée pas de doublon.
        const avant = info.state.messages;
        await outbox().modifier({ _id: publies[0]!._id }, { $set: { publie_le: null } });
        assert.equal(await publieur.publierLot(), 1);
        assert.equal((await jsm.streams.info(FLUX.COMPTES)).state.messages, avant);
        await nc.close();
      } finally {
        await publieur.onModuleDestroy();
      }
    },
  );
});
