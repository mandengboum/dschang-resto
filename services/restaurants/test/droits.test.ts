import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomBytes, randomUUID } from 'node:crypto';
import { Binary } from '@resto/base-mongo';
import request from 'supertest';
import type { DocImage } from '../src/db/collections.js';
import { repondre } from '../src/nats/requetes-internes.js';
import {
  ADMIN,
  AUTRE_RESTO,
  CLIENT,
  demarrer,
  DEMO,
  evenements,
  PROPRIO_DEMO,
  type Contexte,
} from './aide.js';

let ctx: Contexte;
const http = () => request(ctx.app.getHttpServer());

before(async () => {
  ctx = await demarrer();
});
after(async () => {
  await ctx.fermer();
});

const saisie = {
  nom: 'Le Nouveau Goût',
  description: 'Cuisine de l’Ouest.',
  adresse: 'Rue de Tsinkop',
  quartier: 'tsinkop',
  telephone: '+237690112233',
  cuisines: ['camerounaise'],
  photos: ['https://example.org/photo.jpg'],
  position: { lat: 5.4523, lng: 10.059 },
  horaires: [{ jour: 3, ouverture: '10:00', fermeture: '21:00' }],
  services: {
    livraison: true,
    fraisLivraison: 500,
    zoneLivraison: ['tsinkop'],
    delaiPreparationMinutes: 30,
  },
};

describe('inscription d’un restaurant', () => {
  test('exige le rôle restaurateur', async () => {
    const anonyme = await http().post('/restaurants').send(saisie);
    assert.equal(anonyme.status, 401);
    const client = await http().post('/restaurants').set(CLIENT).send(saisie);
    assert.equal(client.status, 403);
    assert.equal(client.body.code, 'ROLE_REQUIS');
  });

  test('refuse une saisie incomplète ou des codes inconnus', async () => {
    const r = await http().post('/restaurants').set(AUTRE_RESTO).send({ nom: 'X' });
    assert.equal(r.status, 400);
    assert.equal(r.body.code, 'VALIDATION');
    assert.equal(r.body.details.champs.adresse, 'REQUIS');
    assert.equal(r.body.details.champs.position, 'REQUIS');
    assert.equal(r.body.details.champs.horaires, 'REQUIS');
    const q = await http()
      .post('/restaurants')
      .set(AUTRE_RESTO)
      .send({ ...saisie, quartier: 'atlantide', cuisines: ['martienne'] });
    assert.equal(q.status, 400);
    assert.deepEqual(q.body.details.champs, {
      quartier: 'QUARTIER_INCONNU',
      cuisines: 'CODE_INCONNU',
    });
  });

  test('crée en_attente, publie soumis, reste invisible du public', async () => {
    const r = await http().post('/restaurants').set(AUTRE_RESTO).send(saisie);
    assert.equal(r.status, 201);
    assert.equal(r.body.statut, 'en_attente');
    assert.equal(r.body.proprietaireId, AUTRE_RESTO['x-utilisateur-id']);
    assert.equal(r.body.services.delaiPreparationMinutes, 30);
    assert.equal(r.body.services.emporter, false);
    assert.deepEqual(r.body.position, saisie.position);
    assert.deepEqual(r.body.horaires, saisie.horaires);
    assert.equal(r.body.photoUrl, 'https://example.org/photo.jpg');
    const id = r.body.id as string;

    const ev = await evenements(ctx.base, 'restaurants.restaurant.soumis');
    assert.equal(ev.length, 1);
    assert.deepEqual(ev[0]!.enveloppe.donnees, {
      restaurantId: id,
      proprietaireId: AUTRE_RESTO['x-utilisateur-id'],
      nom: 'Le Nouveau Goût',
    });

    assert.equal((await http().get(`/restaurants/${id}`)).status, 404);
    assert.equal((await http().get(`/restaurants/${id}`).set(CLIENT)).status, 404);
    assert.equal((await http().get(`/restaurants/${id}`).set(AUTRE_RESTO)).status, 200);
    assert.equal((await http().get(`/restaurants/${id}`).set(ADMIN)).status, 200);
    assert.equal((await http().get('/restaurants')).body.total, 5);

    const mes = await http().get('/restaurants/mes-restaurants').set(AUTRE_RESTO);
    assert.deepEqual(
      mes.body.map((x: { id: string }) => x.id),
      [id],
    );
    assert.equal((await http().get('/restaurants/mes-restaurants').set(CLIENT)).status, 403);
  });
});

describe('droits du propriétaire', () => {
  test('un autre restaurateur ne peut pas modifier la fiche ni la carte', async () => {
    const patch = await http()
      .patch(`/restaurants/${DEMO.mamaNdole}`)
      .set(AUTRE_RESTO)
      .send({ nom: 'Pirate' });
    assert.equal(patch.status, 403);
    assert.equal(patch.body.code, 'NON_PROPRIETAIRE');
    const plat = await http()
      .post(`/restaurants/${DEMO.mamaNdole}/plats`)
      .set(AUTRE_RESTO)
      .send({ nom: 'Intrus', prix: 100 });
    assert.equal(plat.status, 403);
    const del = await http()
      .delete(`/restaurants/${DEMO.mamaNdole}/plats/${DEMO.ndoleCrevettes}`)
      .set(AUTRE_RESTO);
    assert.equal(del.status, 403);
    assert.equal(
      (await http().patch(`/restaurants/${DEMO.mamaNdole}`).send({ nom: 'x' })).status,
      401,
    );
  });

  test('le propriétaire modifie fiche, horaires et services ; services.modifies est publié', async () => {
    const r = await http()
      .patch(`/restaurants/${DEMO.mamaNdole}`)
      .set(PROPRIO_DEMO)
      .send({
        description: 'Nouvelle description',
        horaires: [{ jour: 3, ouverture: '07:00', fermeture: '23:00' }],
        services: { fraisLivraison: 600, delaiPreparationMinutes: 35 },
      });
    assert.equal(r.status, 200);
    assert.equal(r.body.description, 'Nouvelle description');
    assert.equal(r.body.horaires.length, 1);
    assert.equal(r.body.services.fraisLivraison, 600);
    assert.equal(r.body.services.delaiPreparationMinutes, 35);
    assert.equal(r.body.services.livraison, true); // inchangé
    assert.equal(r.body.statut, 'valide');
    const ev = await evenements(ctx.base, 'restaurants.services.modifies');
    assert.equal(ev.length, 1);
    assert.deepEqual(ev[0]!.enveloppe.donnees, {
      restaurantId: DEMO.mamaNdole,
      livraison: true,
      emporter: true,
      reservation: true,
      fraisLivraison: 600,
    });
    // Sans changement de service, pas de nouvel événement.
    await http()
      .patch(`/restaurants/${DEMO.mamaNdole}`)
      .set(PROPRIO_DEMO)
      .send({ nom: 'Chez Mama Ndolé' });
    assert.equal((await evenements(ctx.base, 'restaurants.services.modifies')).length, 1);
  });

  test('réservation : types de table à 500 F au moins et tranches horaires du restaurant', async () => {
    const envoyer = (services: Record<string, unknown>) =>
      http().patch(`/restaurants/${DEMO.mamaNdole}`).set(PROPRIO_DEMO).send({ services });
    const r = await envoyer({
      typesTable: [
        { nom: 'Standard', prix: 500, places: 20 },
        { nom: ' VIP ', prix: 3000, places: 6 },
      ],
      tranchesReservation: [{ jours: [6, 5, 5], debut: '19:00', fin: '21:30' }],
    });
    assert.equal(r.status, 200);
    const [standard, vip] = r.body.services.typesTable;
    assert.deepEqual([vip.nom, vip.prix, vip.places], ['VIP', 3000, 6]);
    assert.equal(r.body.services.placesParCreneau, 26);
    assert.deepEqual(r.body.services.tranchesReservation, [
      { jours: [5, 6], debut: '19:00', fin: '21:30' },
    ]);
    const config = await repondre(ctx.service, 'restaurants.reservation.config', {
      restaurantId: DEMO.mamaNdole,
    });
    assert.ok(!('erreur' in config));
    assert.equal(config.typesTable[1]!.id, vip.id);
    assert.equal(config.tranches.length, 1);

    // L'id envoyé est gardé : les places déjà prises suivent le type renommé.
    const renomme = await envoyer({ typesTable: [{ ...standard, nom: 'Salle' }] });
    assert.equal(renomme.body.services.typesTable[0].id, standard.id);

    for (const [services, champ] of [
      [{ typesTable: [{ nom: 'A', prix: 499, places: 4 }] }, 'services.typesTable[0].prix'],
      [{ typesTable: [{ nom: 'A', prix: 500, places: 0 }] }, 'services.typesTable[0].places'],
      [
        {
          typesTable: [
            { nom: 'A', prix: 500, places: 4 },
            { nom: 'a', prix: 600, places: 4 },
          ],
        },
        'services.typesTable[1].nom',
      ],
      [
        { tranchesReservation: [{ jours: [], debut: '19:00', fin: '21:00' }] },
        'services.tranchesReservation[0]',
      ],
      [
        {
          tranchesReservation: [
            { jours: [5], debut: '19:00', fin: '21:00' },
            { jours: [5, 6], debut: '19:00', fin: '20:00' },
          ],
        },
        'services.tranchesReservation[1]',
      ],
    ] as const) {
      const ko = await envoyer(services);
      assert.equal(ko.status, 400, champ);
      assert.ok(JSON.stringify(ko.body.details).includes(champ), JSON.stringify(ko.body));
    }
  });

  test('plage de 24 h : le filtre de la liste et la fiche sont d’accord', async () => {
    // Boulangerie ouverte 24 h le mercredi (00:00–00:00) ; on regarde mercredi 03:00 à Dschang.
    const p = await http()
      .patch(`/restaurants/${DEMO.boulangerie}`)
      .set(PROPRIO_DEMO)
      .send({ horaires: [{ jour: 3, ouverture: '00:00', fermeture: '00:00' }] });
    assert.equal(p.status, 200);
    ctx.horloge.date = new Date('2026-12-16T02:00:00Z');
    try {
      const ouverts = await http().get('/restaurants?ouvertMaintenant=true');
      assert.ok(ouverts.body.elements.some((e: { id: string }) => e.id === DEMO.boulangerie));
      const fiche = await http().get(`/restaurants/${DEMO.boulangerie}`);
      assert.equal(fiche.body.ouvertMaintenant, true);
      const fermes = await http().get('/restaurants?ouvertMaintenant=false');
      assert.ok(!fermes.body.elements.some((e: { id: string }) => e.id === DEMO.boulangerie));
    } finally {
      ctx.horloge.date = new Date('2026-12-16T11:00:00Z');
    }
  });

  test('l’admin passe le contrôle de propriété', async () => {
    const r = await http()
      .patch(`/restaurants/${DEMO.boulangerie}`)
      .set(ADMIN)
      .send({ adresse: 'Avenue 2' });
    assert.equal(r.status, 200);
    assert.equal(r.body.adresse, 'Avenue 2');
  });

  test('carte : ajout, indisponibilité, suppression logique', async () => {
    const cree = await http()
      .post(`/restaurants/${DEMO.mamaNdole}/plats`)
      .set(PROPRIO_DEMO)
      .send({ nom: 'Okok', prix: 2000, categorie: 'plat' });
    assert.equal(cree.status, 201);
    assert.equal(cree.body.disponible, true);
    const platId = cree.body.id as string;

    const indispo = await http()
      .patch(`/restaurants/${DEMO.mamaNdole}/plats/${platId}`)
      .set(PROPRIO_DEMO)
      .send({ disponible: false, prix: 2200 });
    assert.equal(indispo.status, 200);
    assert.equal(indispo.body.disponible, false);
    assert.equal(indispo.body.prix, 2200);

    // Un plat d'un autre restaurant n'est pas modifiable par ce chemin.
    const ailleurs = await http()
      .patch(`/restaurants/${DEMO.braiseFoto}/plats/${platId}`)
      .set(PROPRIO_DEMO)
      .send({ prix: 1 });
    assert.equal(ailleurs.status, 404);
    assert.equal(ailleurs.body.code, 'PLAT_INTROUVABLE');

    const del = await http()
      .delete(`/restaurants/${DEMO.mamaNdole}/plats/${platId}`)
      .set(PROPRIO_DEMO);
    assert.equal(del.status, 204);
    const fiche = await http().get(`/restaurants/${DEMO.mamaNdole}`);
    assert.ok(!fiche.body.carte.some((p: { id: string }) => p.id === platId));
    const encore = await http()
      .delete(`/restaurants/${DEMO.mamaNdole}/plats/${platId}`)
      .set(PROPRIO_DEMO);
    assert.equal(encore.status, 404);

    const v = await repondre(ctx.service, 'restaurants.carte.verifier', {
      restaurantId: DEMO.mamaNdole,
      platIds: [platId, DEMO.ndoleCrevettes],
    });
    assert.ok(!('erreur' in v));
    const parId = Object.fromEntries(v.plats.map((p) => [p.platId, p]));
    assert.equal(parId[platId]!.disponible, false);
    assert.equal(parId[DEMO.ndoleCrevettes]!.disponible, true);
    assert.equal(parId[DEMO.ndoleCrevettes]!.prix, 2500);
  });
});

describe('validation par l’admin', () => {
  test('réservée à l’admin', async () => {
    assert.equal((await http().get('/admin/restaurants').set(PROPRIO_DEMO)).status, 403);
    const d = await http()
      .post(`/admin/restaurants/${DEMO.mamaNdole}/decision`)
      .set(PROPRIO_DEMO)
      .send({ decision: 'suspendu', motif: 'x' });
    assert.equal(d.status, 403);
    assert.equal(d.body.code, 'ROLE_REQUIS');
  });

  test('parcours : en_attente → refuse → modifié → en_attente → valide → suspendu → valide', async () => {
    const attente = await http().get('/admin/restaurants?statut=en_attente').set(ADMIN);
    assert.equal(attente.status, 200);
    assert.equal(attente.body.length, 1);
    const id = attente.body[0].id as string;
    const decider = (corps: object) =>
      http().post(`/admin/restaurants/${id}/decision`).set(ADMIN).send(corps);

    const sansMotif = await decider({ decision: 'refuse' });
    assert.equal(sansMotif.status, 400);
    assert.equal(sansMotif.body.code, 'MOTIF_REQUIS');
    assert.equal((await decider({ decision: 'suspendu', motif: 'x' })).status, 409);
    assert.equal((await decider({ decision: 'inconnue' })).status, 400);

    const refus = await decider({ decision: 'refuse', motif: 'Photos manquantes' });
    assert.equal(refus.status, 200);
    assert.equal(refus.body.statut, 'refuse');
    const ev = await evenements(ctx.base, 'restaurants.restaurant.refuse');
    assert.equal(ev[0]!.enveloppe.donnees.motif, 'Photos manquantes');
    assert.equal(ev[0]!.enveloppe.donnees.adminId, ADMIN['x-utilisateur-id']);
    assert.equal((await decider({ decision: 'valide' })).status, 409);

    const corrige = await http()
      .patch(`/restaurants/${id}`)
      .set(AUTRE_RESTO)
      .send({ photos: ['https://example.org/salle.jpg'] });
    assert.equal(corrige.body.statut, 'en_attente');
    assert.equal((await evenements(ctx.base, 'restaurants.restaurant.soumis')).length, 2);

    const ok = await decider({ decision: 'valide' });
    assert.equal(ok.body.statut, 'valide');
    assert.equal((await http().get(`/restaurants/${id}`)).status, 200);
    assert.equal((await http().get('/restaurants')).body.total, 6);

    assert.equal(
      (await decider({ decision: 'suspendu', motif: 'Plaintes' })).body.statut,
      'suspendu',
    );
    assert.equal((await http().get('/restaurants')).body.total, 5);
    assert.equal((await decider({ decision: 'valide' })).body.statut, 'valide');
    assert.equal((await evenements(ctx.base, 'restaurants.restaurant.valide')).length, 2);
    assert.equal((await evenements(ctx.base, 'restaurants.restaurant.suspendu')).length, 1);
  });

  test('liste admin sans filtre et filtre invalide', async () => {
    const tout = await http().get('/admin/restaurants').set(ADMIN);
    assert.equal(tout.body.length, 6);
    assert.equal((await http().get('/admin/restaurants?statut=ferme').set(ADMIN)).status, 400);
  });
});

describe('requêtes internes NATS', () => {
  test('carte.verifier : nom, ouverture, services, zone et plats', async () => {
    const r = await repondre(ctx.service, 'restaurants.carte.verifier', {
      restaurantId: DEMO.braiseFoto,
      platIds: [DEMO.ndoleAccompagnement, '20000000-0000-4000-8000-000000000201', 'inconnu'],
    });
    assert.ok(!('erreur' in r));
    assert.equal(r.nom, 'Le Braisé de Foto');
    assert.equal(r.statut, 'valide');
    assert.equal(r.restaurantOuvert, true);
    assert.deepEqual(r.services, { livraison: true, emporter: true, reservation: false });
    assert.equal(r.fraisLivraison, 700);
    assert.deepEqual(r.zoneLivraison, []);
    assert.equal(r.plats.length, 2);
  });

  test('proprietaire', async () => {
    assert.deepEqual(
      await repondre(ctx.service, 'restaurants.restaurant.proprietaire', {
        restaurantId: DEMO.mamaNdole,
        utilisateurId: DEMO.proprietaire,
      }),
      { proprietaire: true },
    );
    assert.deepEqual(
      await repondre(ctx.service, 'restaurants.restaurant.proprietaire', {
        restaurantId: DEMO.mamaNdole,
        utilisateurId: AUTRE_RESTO['x-utilisateur-id'],
      }),
      { proprietaire: false },
    );
  });

  test('reservation.config', async () => {
    const r = await repondre(ctx.service, 'restaurants.reservation.config', {
      restaurantId: DEMO.terrasse,
    });
    assert.ok(!('erreur' in r));
    assert.equal(r.nom, 'La Terrasse de Keleng');
    assert.equal(r.actif, true);
    assert.equal(r.placesParCreneau, 30);
    assert.equal(r.dureeCreneauMinutes, 90);
    assert.equal(r.horaires.length, 14);
    assert.deepEqual(r.horaires[0], { jour: 1, ouverture: '11:30', fermeture: '15:00' });
    assert.deepEqual(r.tranches, []);
    // Sans type créé par le restaurant : « Standard » au prix minimum.
    assert.deepEqual(r.typesTable, [{ id: DEMO.terrasse, nom: 'Standard', prix: 500, places: 30 }]);
  });

  test('restaurant.resume', async () => {
    assert.deepEqual(
      await repondre(ctx.service, 'restaurants.restaurant.resume', { restaurantId: DEMO.campus }),
      {
        nom: 'Campus Express',
        quartier: 'campus',
        quartierLibelle: { fr: 'Campus universitaire', en: 'University campus' },
        proprietaireId: DEMO.proprietaire,
        adresse: "Entrée principale de l'université",
        telephone: '+237670000003',
        cuisines: [
          { fr: 'Restauration rapide', en: 'Fast food' },
          { fr: 'Pizzas', en: 'Pizza' },
        ],
        photoUrl: 'https://picsum.photos/seed/campus-express/800/600',
      },
    );
  });

  test('image.lire : par morceaux, jamais une image privée', async () => {
    const octets = randomBytes(700 * 1024);
    const [publique, privee] = [randomUUID(), randomUUID()];
    for (const [id, secrete] of [
      [publique, false],
      [privee, true],
    ])
      await ctx.base.acces.col<DocImage>('images').inserer({
        _id: id as string,
        proprietaire_id: DEMO.proprietaire,
        type_mime: 'image/png',
        octets: new Binary(octets),
        cloudinary_cloud: null,
        taille: octets.length,
        privee: secrete as boolean,
        cree_le: new Date(),
      });
    const lire = (imageId: string, debut: number) =>
      repondre(ctx.service, 'restaurants.image.lire', { imageId, debut });
    const morceaux: Buffer[] = [];
    for (const debut of [0, 512 * 1024]) {
      const r = await lire(publique, debut);
      assert.ok('contenuBase64' in r);
      assert.equal(r.taille, octets.length);
      morceaux.push(Buffer.from(r.contenuBase64, 'base64'));
    }
    assert.ok(Buffer.concat(morceaux).equals(octets));
    const inconnue = { erreur: { code: 'IMAGE_INTROUVABLE' } };
    assert.deepEqual(await lire(privee, 0), inconnue);
    assert.deepEqual(await lire(randomUUID(), 0), inconnue);
    assert.deepEqual(await lire(publique, -1), inconnue);
  });

  test('restaurant inconnu : { erreur: { code: RESTAURANT_INTROUVABLE } }', async () => {
    for (const sujet of [
      'restaurants.carte.verifier',
      'restaurants.reservation.config',
      'restaurants.restaurant.resume',
    ] as const) {
      const r = await repondre(ctx.service, sujet, {
        restaurantId: '10000000-0000-4000-8000-00000000ffff',
        platIds: [],
      });
      assert.deepEqual(r, { erreur: { code: 'RESTAURANT_INTROUVABLE' } });
    }
    assert.deepEqual(await repondre(ctx.service, 'restaurants.carte.verifier', null), {
      erreur: { code: 'VALIDATION' },
    });
  });
});
