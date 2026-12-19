import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/routeur.dart';
import 'package:flutter_test/flutter_test.dart';

EtatSession avec(List<Role> roles) => EtatSession(
  chargee: true,
  session: Session(
    jetonAcces: 'a',
    jetonRafraichissement: 'r',
    expireDans: 900,
    utilisateur: Utilisateur(id: 'u', nom: 'Ange', roles: roles, langue: Langue.fr),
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
    expect(redirection(avec([Role.restaurateur]), '/connexion'), '/restaurateur');
    expect(redirection(avec([Role.livreur]), '/connexion'), '/livreur');
    expect(redirection(avec([Role.client, Role.admin]), '/connexion'), '/admin');
  });

  test('un rôle ne peut pas ouvrir l\'espace d\'un autre', () {
    expect(redirection(avec([Role.client]), '/admin'), '/client/accueil');
    expect(redirection(avec([Role.restaurateur]), '/client/panier'), '/restaurateur');
    expect(redirection(avec([Role.client]), '/client/restaurants/abc'), isNull);
  });
}
