import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import {
  ADMIN,
  AUTRE_PROPRIETAIRE,
  AUTRE_RESTAURANT,
  boite,
  CLIENT,
  demarrer,
  evt,
  LIVREUR,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';
import { router } from '../src/evenements/routage.js';
import { composer } from '../src/textes/textes.js';

describe('routage des événements vers les destinataires', () => {
  let ctx: Contexte;
  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.vider();
  });

  const commandeCreee = (commandeId = randomUUID()) =>
    evt('commandes.commande.creee', {
      commandeId,
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      mode: 'livraison',
      modePaiement: 'especes',
      sousTotal: 6000,
      fraisLivraison: 500,
      total: 6500,
      commission: 300,
    });

  const statut = (
    nouveau: 'acceptee' | 'prete' | 'annulee' | 'en_preparation' | 'refusee' | 'servie',
    par = PROPRIETAIRE,
    motif?: string,
  ) =>
    evt('commandes.commande.statut_change', {
      commandeId: '0c000000-0000-4000-8000-000000000001',
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      mode: 'emporter',
      ancien: 'recue',
      nouveau,
      parUtilisateurId: par,
      ...(motif ? { motif } : {}),
    });

  test('gain versé ou bloqué : le livreur est prévenu, avec le montant', async () => {
    const d = {
      courseId: randomUUID(),
      commandeId: randomUUID(),
      livreurId: LIVREUR,
      montant: 500,
    };
    const prime = { primeId: randomUUID(), livreurId: LIVREUR, montant: 500 };
    const contexte = {} as Parameters<typeof router>[1];
    const verse = evt('paiements.versement.reussi', { ...d, operateur: 'mtn' });
    const bloque = evt('paiements.versement.echoue', { ...d, raison: 'COMPTE_MANQUANT' });
    for (const [e, type] of [
      [verse, 'gain_verse'],
      [bloque, 'gain_bloque'],
      [evt('paiements.prime.reussi', { ...prime, operateur: 'mtn' }), 'prime_versee'],
      [evt('paiements.prime.echoue', { ...prime, raison: 'x' }), 'prime_bloquee'],
    ] as const) {
      const [i] = await router(e, contexte);
      assert.equal(i!.utilisateurId, LIVREUR);
      assert.deepEqual(i!.gabarit, { type, montant: 500 });
      assert.match(composer(i!.gabarit, 'fr').texte, /500 FCFA/);
      assert.match(composer(i!.gabarit, 'en').texte, /500 FCFA/);
    }
  });

  test('commande créée : le restaurateur du restaurant est prévenu, en français par défaut', async () => {
    const e = commandeCreee();
    assert.deepEqual(await ctx.traitement.traiter(e), { statut: 'traite', notifications: 1 });
    assert.deepEqual(await boite(ctx.base, PROPRIETAIRE), [
      {
        type: 'commande_nouvelle',
        titre: 'Nouvelle commande',
        texte: 'Commande en livraison de 6 500 FCFA à traiter.',
        lien: `/commandes/${e.donnees.commandeId}`,
      },
    ]);
    assert.deepEqual(await boite(ctx.base, CLIENT), []);
  });

  test('langue de Comptes : un restaurateur anglophone reçoit le texte anglais', async () => {
    ctx.annuaire.langues.set(PROPRIETAIRE, 'en');
    await ctx.traitement.traiter(commandeCreee());
    const [n] = await boite(ctx.base, PROPRIETAIRE);
    assert.equal(n!.titre, 'New order');
    assert.equal(n!.texte, 'A delivery order of 6,500 FCFA is waiting.');
  });

  test('Comptes muet : langue retenue de comptes.utilisateur.cree, sinon français', async () => {
    await ctx.traitement.traiter(
      evt('comptes.utilisateur.cree', { utilisateurId: CLIENT, roles: ['client'], langue: 'en' }),
    );
    ctx.annuaire.comptesEnPanne = true;
    await ctx.traitement.traiter(statut('acceptee'));
    assert.equal(
      (await boite(ctx.base, CLIENT))[0]!.texte,
      'Chez Mama Dschang: your order has been accepted.',
    );
  });

  test('un même événement reçu deux fois ne crée qu’une notification', async () => {
    const e = commandeCreee();
    await ctx.traitement.traiter(e);
    assert.deepEqual(await ctx.traitement.traiter(e), { statut: 'doublon', notifications: 0 });
    assert.equal((await boite(ctx.base, PROPRIETAIRE)).length, 1);
    assert.equal(ctx.envoyeur.envois.length, 0, 'aucun appareil enregistré');
  });

  test('changement de statut : le client est prévenu, avec le nom du restaurant et le motif', async () => {
    await ctx.traitement.traiter(statut('refusee', PROPRIETAIRE, 'Plus de ndolé'));
    assert.deepEqual(await boite(ctx.base, CLIENT), [
      {
        type: 'commande_statut',
        titre: 'Suivi de commande',
        texte: 'Chez Mama Dschang : votre commande a été refusée. Motif : Plus de ndolé',
        lien: '/commandes/0c000000-0000-4000-8000-000000000001',
      },
    ]);
  });

  test('commande à emporter retirée : le texte parle de retrait, pas de service', async () => {
    await ctx.traitement.traiter(statut('servie'));
    assert.equal(
      (await boite(ctx.base, CLIENT))[0]!.texte,
      'Chez Mama Dschang : vous avez récupéré votre commande. Bon appétit !',
    );
  });

  test('annulation par le client : c’est le restaurateur qui est prévenu', async () => {
    await ctx.traitement.traiter(statut('annulee', CLIENT));
    assert.deepEqual(await boite(ctx.base, CLIENT), []);
    assert.equal((await boite(ctx.base, PROPRIETAIRE))[0]!.type, 'commande_annulee_client');
  });

  test('paiement Mobile Money réussi ou échoué : le client ; espèces encaissées : personne', async () => {
    const paiement = (ancien: 'en_attente' | 'a_encaisser', nouveau: 'reussi' | 'echoue') =>
      evt('commandes.commande.paiement_change', {
        commandeId: randomUUID(),
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        ancien,
        nouveau,
      });
    await ctx.traitement.traiter(paiement('en_attente', 'echoue'));
    await ctx.traitement.traiter(paiement('en_attente', 'reussi'));
    await ctx.traitement.traiter(paiement('a_encaisser', 'reussi'));
    assert.deepEqual(
      (await boite(ctx.base, CLIENT)).map((n) => n.type),
      ['paiement_echoue', 'paiement_reussi'],
    );
  });

  test('commande remboursée : le client et le restaurateur sont prévenus', async () => {
    await ctx.traitement.traiter(
      evt('commandes.commande.paiement_change', {
        commandeId: randomUUID(),
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        ancien: 'reussi',
        nouveau: 'rembourse',
      }),
    );
    assert.equal((await boite(ctx.base, CLIENT))[0]!.type, 'paiement_rembourse');
    assert.equal((await boite(ctx.base, PROPRIETAIRE))[0]!.type, 'commande_remboursee');
  });

  test('réservation créée : restaurateur ; confirmée ou refusée : client', async () => {
    const reservationId = randomUUID();
    await ctx.traitement.traiter(
      evt('reservations.reservation.creee', {
        reservationId,
        restaurantId: AUTRE_RESTAURANT,
        clientId: CLIENT,
        date: '2026-12-24',
        heure: '19:30',
        personnes: 4,
      }),
    );
    assert.deepEqual(await boite(ctx.base, AUTRE_PROPRIETAIRE), [
      {
        type: 'reservation_nouvelle',
        titre: 'Nouvelle réservation',
        texte: 'Table pour 4 le 24/12/2026 à 19:30, à confirmer.',
        lien: `/reservations/${reservationId}`,
      },
    ]);
    await ctx.traitement.traiter(
      evt('reservations.reservation.statut_change', {
        reservationId,
        restaurantId: AUTRE_RESTAURANT,
        clientId: CLIENT,
        ancien: 'demandee',
        nouveau: 'confirmee',
        parUtilisateurId: AUTRE_PROPRIETAIRE,
      }),
    );
    assert.equal(
      (await boite(ctx.base, CLIENT))[0]!.texte,
      'Le Foto : votre réservation est confirmée (24/12/2026 à 19:30).',
    );
    await ctx.traitement.traiter(
      evt('reservations.reservation.statut_change', {
        reservationId,
        restaurantId: AUTRE_RESTAURANT,
        clientId: CLIENT,
        ancien: 'confirmee',
        nouveau: 'annulee',
        parUtilisateurId: AUTRE_PROPRIETAIRE,
        rembourse: true,
      }),
    );
    assert.equal(
      (await boite(ctx.base, CLIENT)).at(-1)!.texte,
      'Le Foto : votre réservation a été annulée (24/12/2026 à 19:30). Vous êtes remboursé en entier.',
    );
  });

  test('course proposée : le livreur ; autres statuts de course : personne', async () => {
    const course = (nouveau: 'proposee' | 'acceptee') =>
      evt('livraisons.course.statut_change', {
        courseId: randomUUID(),
        commandeId: '0c000000-0000-4000-8000-000000000002',
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        livreurId: LIVREUR,
        ancien: null,
        nouveau,
      });
    await ctx.traitement.traiter(course('proposee'));
    await ctx.traitement.traiter(course('acceptee'));
    assert.deepEqual(await boite(ctx.base, LIVREUR), [
      {
        type: 'course_proposee',
        titre: 'Nouvelle course',
        texte: 'Chez Mama Dschang : une livraison vous est proposée.',
        lien: '/commandes/0c000000-0000-4000-8000-000000000002/course',
      },
    ]);
  });

  test('nouvelle heure prévue pour le client ; plat remis, à confirmer par le livreur', async () => {
    const d = {
      commandeId: '0c000000-0000-4000-8000-000000000004',
      restaurantId: RESTAURANT,
      clientId: CLIENT,
    };
    const heure = (cause: 'acceptation' | 'ajout' | 'retard') =>
      evt('commandes.commande.estimation_change', {
        ...d,
        mode: 'livraison',
        cause,
        preteVers: '2026-12-29T12:40:00.000Z',
        arriveeVers: '2026-12-29T13:05:00.000Z',
      });
    for (const cause of ['acceptation', 'ajout', 'retard'] as const)
      await ctx.traitement.traiter(heure(cause));
    const textes = (await boite(ctx.base, CLIENT)).map((n) => n.texte).sort();
    assert.deepEqual(textes, [
      'Chez Mama Dschang : le restaurant a besoin de plus de temps. Comptez 14:05.',
      'Chez Mama Dschang : votre commande a du retard. Comptez 14:05.',
    ]);
    const remis = (dejaRecupere: boolean) =>
      evt('livraisons.course.plat_remis', {
        ...d,
        courseId: randomUUID(),
        livreurId: LIVREUR,
        dejaRecupere,
      });
    await ctx.traitement.traiter(remis(true));
    await ctx.traitement.traiter(remis(false));
    assert.deepEqual(
      (await boite(ctx.base, LIVREUR)).map((n) => n.type),
      ['plat_remis'],
    );
  });

  test('grand retard : bon du client, restaurant en faute, avertissement, raison et prime du livreur', async () => {
    const commandeId = '0c000000-0000-4000-8000-000000000005';
    const bon = (aCharge: 'restaurant' | 'plateforme') =>
      evt('commandes.bon.offert', {
        bonId: commandeId,
        commandeId,
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        montant: 200,
        aCharge,
        minutes: 35,
        expireLe: '2027-03-31T12:00:00.000Z',
      });
    await ctx.traitement.traiter(bon('plateforme'));
    assert.equal((await boite(ctx.base, PROPRIETAIRE)).length, 0);
    await ctx.traitement.traiter(bon('restaurant'));
    assert.equal((await boite(ctx.base, PROPRIETAIRE))[0]!.type, 'bon_a_charge');
    const recu = (await boite(ctx.base, CLIENT))[0]!;
    assert.match(recu.titre, /^200.FCFA offerts$/);
    assert.match(recu.texte, /jusqu’au 31 mars\.$/);

    const a = { avertissementId: randomUUID(), commandeId, livreurId: LIVREUR };
    for (const e of [
      evt('livraisons.avertissement.donne', { ...a, minutes: 40, restants: 1, coursesParJour: 3 }),
      evt('livraisons.avertissement.tranche', { ...a, annule: true }),
      evt('livraisons.prime.a_verser', {
        primeId: randomUUID(),
        livreurId: LIVREUR,
        montant: 500,
        livraisons: 20,
      }),
    ])
      await ctx.traitement.traiter(e);
    const textes = (await boite(ctx.base, LIVREUR)).map((n) => n.texte);
    assert.equal(textes.length, 3);
    assert.ok(textes.some((t) => /40 min.*limité à 3 courses par jour\. Au prochain/.test(t)));
    assert.ok(textes.some((t) => /avertissement est annulé/.test(t)));
    assert.ok(textes.some((t) => /20 livraisons à l’heure/.test(t)));
  });

  test('livraison qui se passe mal : client, restaurateur, et réponse de l’admin', async () => {
    const d = {
      courseId: randomUUID(),
      commandeId: '0c000000-0000-4000-8000-000000000003',
      restaurantId: RESTAURANT,
      clientId: CLIENT,
    };
    const types = async (qui: string) => (await boite(ctx.base, qui)).map((n) => n.type);
    await ctx.traitement.traiter(
      evt('livraisons.course.code_bloque', { ...d, livreurId: LIVREUR }),
    );
    assert.deepEqual(await types(PROPRIETAIRE), ['code_bloque']);
    await ctx.traitement.traiter(
      evt('livraisons.probleme.signale', {
        ...d,
        livreurId: LIVREUR,
        type: 'client_absent',
        echeance: '2026-12-27T13:32:00.000Z',
      }),
    );
    assert.equal(
      (await boite(ctx.base, CLIENT))[0]!.texte,
      'Chez Mama Dschang : le livreur est à votre adresse. Donnez-lui votre code avant 14:32, sinon la commande sera notée « non remise ».',
    );
    await ctx.traitement.traiter(
      evt('livraisons.course.statut_change', {
        ...d,
        livreurId: LIVREUR,
        ancien: 'recuperee',
        nouveau: 'non_remise',
        probleme: 'client_absent',
      }),
    );
    await ctx.traitement.traiter(
      evt('livraisons.reclamation.ouverte', {
        ...d,
        reclamationId: randomUUID(),
        motif: 'signalement_injuste',
      }),
    );
    await ctx.traitement.traiter(
      evt('livraisons.reclamation.tranchee', {
        ...d,
        reclamationId: randomUUID(),
        adminId: randomUUID(),
        decision: 'acceptee',
        annulerSignalement: true,
        rembourser: true,
      }),
    );
    assert.deepEqual((await types(CLIENT)).sort(), [
      'livraison_non_remise',
      'livraison_probleme',
      'reclamation_tranchee',
    ]);
    assert.deepEqual((await types(PROPRIETAIRE)).sort(), [
      'code_bloque',
      'course_non_remise',
      'reclamation_ouverte',
    ]);
    assert.deepEqual(await types(LIVREUR), []);
  });

  test('collaboration demandée : restaurateur ; acceptée ou refusée : livreur', async () => {
    const d = { collaborationId: randomUUID(), livreurId: LIVREUR, restaurantId: RESTAURANT };
    await ctx.traitement.traiter(evt('livraisons.collaboration.demandee', d));
    await ctx.traitement.traiter(evt('livraisons.collaboration.refusee', d));
    assert.equal((await boite(ctx.base, PROPRIETAIRE))[0]!.type, 'collaboration_demandee');
    const [n] = await boite(ctx.base, LIVREUR);
    assert.equal(n!.titre, 'Collaboration refusée');
  });

  test('avis publié : le restaurateur', async () => {
    await ctx.traitement.traiter(
      evt('avis.avis.publie', {
        avisId: randomUUID(),
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        note: 5,
        noteMoyenne: 4.5,
        nombreAvis: 12,
      }),
    );
    assert.deepEqual(await boite(ctx.base, PROPRIETAIRE), [
      {
        type: 'avis_publie',
        titre: 'Nouvel avis',
        texte: 'Un client a laissé un avis 5/5.',
        lien: `/restaurants/${RESTAURANT}/avis`,
      },
    ]);
  });

  const commentaire = (d: {
    parentAuteurId?: string;
    auteurId?: string;
    parRestaurant?: boolean;
  }) =>
    evt('avis.commentaire.publie', {
      commentaireId: randomUUID(),
      restaurantId: RESTAURANT,
      auteurId: CLIENT,
      cible: 'plat',
      platNom: 'Ndolé',
      parRestaurant: false,
      ...d,
    });

  test('commentaire d’un client : le restaurateur seulement', async () => {
    await ctx.traitement.traiter(commentaire({}));
    const [n] = await boite(ctx.base, PROPRIETAIRE);
    assert.equal(n!.texte, 'Un client a commenté Ndolé.');
    assert.equal(n!.lien, `/restaurants/${RESTAURANT}/avis`);
    assert.equal((await boite(ctx.base, CLIENT)).length, 0);
  });

  test('réponse du restaurant : l’auteur seulement ; réponse au restaurant : une seule notification', async () => {
    await ctx.traitement.traiter(
      commentaire({ auteurId: PROPRIETAIRE, parentAuteurId: CLIENT, parRestaurant: true }),
    );
    assert.equal((await boite(ctx.base, CLIENT))[0]!.type, 'commentaire_reponse');
    assert.equal((await boite(ctx.base, PROPRIETAIRE)).length, 0);
    await ctx.traitement.traiter(commentaire({ parentAuteurId: PROPRIETAIRE }));
    assert.deepEqual(
      (await boite(ctx.base, PROPRIETAIRE)).map((n) => n.titre),
      ['Nouvelle réponse'],
    );
  });

  test('note du livreur : le livreur ; contenu retiré : son auteur, avec le motif', async () => {
    await ctx.traitement.traiter(
      evt('avis.livreur.note', {
        noteId: randomUUID(),
        courseId: randomUUID(),
        restaurantId: RESTAURANT,
        livreurId: LIVREUR,
        note: 5,
      }),
    );
    const [n] = await boite(ctx.base, LIVREUR);
    assert.equal(n!.type, 'livreur_note');
    assert.match(n!.texte, /vous a noté 5\/5/);
    await ctx.traitement.traiter(
      evt('avis.contenu.retire', {
        type: 'commentaire',
        contenuId: randomUUID(),
        restaurantId: RESTAURANT,
        auteurId: CLIENT,
        motif: 'Insultes',
      }),
    );
    assert.match((await boite(ctx.base, CLIENT))[0]!.texte, /Motif : Insultes/);
  });

  test('propriétaire en cache après restaurants.restaurant.soumis ; validé : cache invalidé', async () => {
    const restaurantId = randomUUID();
    await ctx.traitement.traiter(
      evt('restaurants.restaurant.soumis', {
        restaurantId,
        proprietaireId: PROPRIETAIRE,
        nom: 'Nouveau',
      }),
    );
    const avis = () =>
      evt('avis.avis.publie', {
        avisId: randomUUID(),
        restaurantId,
        clientId: CLIENT,
        note: 4,
        noteMoyenne: 4,
        nombreAvis: 1,
      });
    await ctx.traitement.traiter(avis());
    assert.equal(ctx.annuaire.appelsRestaurant, 0, 'servi par le cache');
    await ctx.traitement.traiter(
      evt('restaurants.restaurant.valide', {
        restaurantId,
        proprietaireId: PROPRIETAIRE,
        adminId: randomUUID(),
      }),
    );
    ctx.annuaire.restaurants.set(restaurantId, { nom: 'Nouveau', proprietaireId: PROPRIETAIRE });
    await ctx.traitement.traiter(avis());
    assert.equal(ctx.annuaire.appelsRestaurant, 1, 'relu par restaurants.restaurant.resume');
    assert.deepEqual(
      (await boite(ctx.base, PROPRIETAIRE)).map((n) => n.type),
      ['avis_publie', 'restaurant_decide', 'avis_publie'],
    );
  });

  test('course refusée par le livreur : le restaurateur ; retirée par le restaurant : personne', async () => {
    const retour = (par?: string) =>
      evt('livraisons.course.statut_change', {
        courseId: randomUUID(),
        commandeId: '0c000000-0000-4000-8000-000000000003',
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        livreurId: LIVREUR,
        ancien: 'proposee',
        nouveau: 'a_attribuer',
        ...(par ? { parUtilisateurId: par } : {}),
      });
    await ctx.traitement.traiter(retour(PROPRIETAIRE));
    await ctx.traitement.traiter(retour());
    assert.deepEqual(await boite(ctx.base, PROPRIETAIRE), []);
    await ctx.traitement.traiter(retour(LIVREUR));
    const [n] = await boite(ctx.base, PROPRIETAIRE);
    assert.equal(n!.type, 'course_refusee');
    assert.equal(n!.lien, '/commandes/0c000000-0000-4000-8000-000000000003');
  });

  test('inscriptions à valider : les admins connus ; décision : l’intéressé, avec le motif', async () => {
    await ctx.traitement.traiter(
      evt('comptes.utilisateur.cree', { utilisateurId: ADMIN, roles: ['admin'], langue: 'fr' }),
    );
    await ctx.traitement.traiter(
      evt('restaurants.restaurant.soumis', {
        restaurantId: RESTAURANT,
        proprietaireId: PROPRIETAIRE,
        nom: 'Chez Mama Dschang',
      }),
    );
    await ctx.traitement.traiter(
      evt('livraisons.livreur.inscrit', { livreurId: LIVREUR, type: 'independant' }),
    );
    // Ajouté par un restaurant : validé d'office, rien à faire pour l'admin.
    await ctx.traitement.traiter(
      evt('livraisons.livreur.inscrit', {
        livreurId: randomUUID(),
        type: 'restaurant',
        restaurantId: RESTAURANT,
      }),
    );
    await ctx.traitement.traiter(
      evt('livraisons.reclamation.ouverte', {
        reclamationId: randomUUID(),
        courseId: randomUUID(),
        commandeId: randomUUID(),
        restaurantId: randomUUID(),
        clientId: CLIENT,
        motif: 'incomplete',
      }),
    );
    assert.deepEqual(
      (await boite(ctx.base, ADMIN)).map((n) => n.type),
      ['restaurant_a_valider', 'livreur_a_valider', 'reclamation_a_trancher'],
    );
    assert.deepEqual(await boite(ctx.base, PROPRIETAIRE), []);

    await ctx.traitement.traiter(
      evt('restaurants.restaurant.refuse', {
        restaurantId: RESTAURANT,
        proprietaireId: PROPRIETAIRE,
        adminId: ADMIN,
        motif: 'NIU illisible',
      }),
    );
    await ctx.traitement.traiter(
      evt('livraisons.livreur.statut_change', {
        livreurId: LIVREUR,
        ancien: 'en_attente',
        nouveau: 'valide',
        parUtilisateurId: ADMIN,
      }),
    );
    assert.equal(
      (await boite(ctx.base, PROPRIETAIRE))[0]!.texte,
      'Chez Mama Dschang : votre restaurant n’a pas été validé. Motif : NIU illisible',
    );
    assert.equal((await boite(ctx.base, LIVREUR))[0]!.titre, 'Profil validé');
  });

  test('réponse à un avis : le client', async () => {
    await ctx.traitement.traiter(
      evt('avis.reponse.publiee', {
        avisId: randomUUID(),
        restaurantId: RESTAURANT,
        clientId: CLIENT,
      }),
    );
    assert.equal((await boite(ctx.base, CLIENT))[0]!.type, 'avis_reponse');
  });

  test('Restaurants muet : l’événement échoue (relivré plus tard) sans être marqué traité', async () => {
    ctx.annuaire.restaurantsEnPanne = true;
    const e = commandeCreee();
    await assert.rejects(ctx.traitement.traiter(e));
    ctx.annuaire.restaurantsEnPanne = false;
    assert.deepEqual(await ctx.traitement.traiter(e), { statut: 'traite', notifications: 1 });
  });

  test('restaurant inconnu : pas de destinataire, événement traité', async () => {
    const e = evt('livraisons.collaboration.demandee', {
      collaborationId: randomUUID(),
      livreurId: LIVREUR,
      restaurantId: randomUUID(),
    });
    assert.deepEqual(await ctx.traitement.traiter(e), { statut: 'traite', notifications: 0 });
  });
});
