import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/routeur.dart';
import 'package:flutter_test/flutter_test.dart';

EtatSession avec(List<Role> roles, {String? accord = versionConditions}) => EtatSession(
  chargee: true,
  session: Session(
    jetonAcces: 'a',
    jetonRafraichissement: 'r',
    expireDans: 900,
    utilisateur: Utilisateur(id: 'u', nom: 'Ange', roles: roles, langue: Langue.fr, conditionsVersion: accord),
  ),
);

void main() {
  test('sans session, tout mène à la connexion', () {
    expect(redirection(const EtatSession(chargee: true), '/client/accueil'), '/connexion');
    expect(redirection(const EtatSession(chargee: true), '/connexion'), isNull);
  });

  test('pendant la lecture du stockage, on attend sur l\'écran de chargement', () {
    expect(redirection(const EtatSession(), '/client/panier'), '/chargement');
  });

  test('chaque rôle arrive dans son espace', () {
    expect(redirection(avec([Role.client]), '/connexion'), '/client/accueil');
    expect(redirection(avec([Role.restaurateur]), '/connexion'), '/restaurateur/commandes');
    expect(redirection(avec([Role.livreur]), '/connexion'), '/livreur/courses');
    expect(redirection(avec([Role.client, Role.admin]), '/connexion'), '/admin/tableau');
  });

  test('un rôle ne peut pas ouvrir l\'espace d\'un autre', () {
    expect(redirection(avec([Role.client]), '/admin'), '/client/accueil');
    expect(redirection(avec([Role.livreur]), '/restaurateur/carte'), '/livreur/courses');
    expect(redirection(avec([Role.livreur]), '/livreur'), '/livreur/courses');
    expect(redirection(avec([Role.client]), '/client/restaurants/abc'), isNull);
  });

  test('restaurateur, livreur et admin ouvrent aussi tout l\'espace client', () {
    for (final r in [Role.restaurateur, Role.livreur, Role.admin]) {
      // Une réponse du serveur sans le rôle client (compte ancien) est complétée par l'app.
      final roles = Utilisateur.fromJson({
        'id': 'u',
        'nom': 'Ange',
        'roles': [r.valeur],
        'langue': 'fr',
      }).roles;
      expect(roles, [Role.client, r]);
      for (final page in ['/client/accueil', '/client/panier', '/client/commandes', '/client/restaurants/abc']) {
        expect(redirection(avec(roles), page), isNull);
      }
      expect(redirection(avec(roles), '/connexion'), accueilDuRole(r));
    }
  });

  test('sans accord aux conditions en vigueur, un compte connecté ne voit que la page d\'accord et les textes', () {
    for (final accord in [null, '2020-01-01']) {
      final etat = avec([Role.client], accord: accord);
      expect(redirection(etat, '/client/accueil'), pageAccord);
      expect(redirection(etat, '/connexion'), pageAccord);
      expect(redirection(etat, pageAccord), isNull);
      for (final page in ['/conditions', '/confidentialite', '/suppression-compte']) {
        expect(redirection(etat, page), isNull);
      }
    }
    expect(redirection(avec([Role.client]), pageAccord), '/client/accueil');
    expect(redirection(const EtatSession(chargee: true), pageAccord), '/connexion');
  });

  test('les règles et la suppression du compte se lisent sans compte', () {
    for (final page in ['/conditions', '/confidentialite', '/suppression-compte']) {
      expect(redirection(const EtatSession(chargee: true), page), isNull);
    }
  });

  test('la création de compte est publique ; une fois connecté, elle renvoie à l\'espace', () {
    expect(redirection(const EtatSession(chargee: true), '/inscription'), isNull);
    expect(redirection(const EtatSession(chargee: true), '/devenir-livreur'), '/connexion');
    expect(redirection(avec([Role.client]), '/inscription'), '/client/accueil');
  });

  test('« devenir livreur » est ouvert au client, inutile pour un livreur', () {
    expect(redirection(avec([Role.client]), '/devenir-livreur'), isNull);
    expect(redirection(avec([Role.client, Role.livreur]), '/devenir-livreur'), '/livreur/courses');
  });
}
