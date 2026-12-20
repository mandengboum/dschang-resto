import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/etat/panier.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const resto = RestaurantResume(
  id: 'r1',
  nom: 'Chez Mama Ngo',
  quartier: 'foreke',
  cuisines: ['local'],
  services: Services(livraison: true, fraisLivraison: 500),
  ouvertMaintenant: true,
);
const autre = RestaurantResume(
  id: 'r2',
  nom: 'Autre',
  quartier: 'centre',
  cuisines: [],
  services: Services(),
  ouvertMaintenant: true,
);
const ndole = Plat(id: 'p1', restaurantId: 'r1', nom: 'Ndolé', prix: 2500, disponible: true);
const jus = Plat(id: 'p2', restaurantId: 'r1', nom: 'Jus', prix: 500, disponible: true);
const soya = Plat(id: 'p3', restaurantId: 'r2', nom: 'Soya', prix: 1500, disponible: true);

void main() {
  late ProviderContainer c;
  setUp(() => c = ProviderContainer(overrides: [preferencesProvider.overrideWithValue(PreferencesMemoire())]));
  tearDown(() => c.dispose());

  Panier p() => c.read(panierProvider);
  ControleurPanier ctrl() => c.read(panierProvider.notifier);

  test('totaux en XAF entiers, frais de livraison seulement en livraison', () {
    ctrl()
      ..ajouter(resto, ndole)
      ..ajouter(resto, ndole)
      ..ajouter(resto, jus);
    expect(p().nombre, 3);
    expect(p().sousTotal, 5500);
    expect(p().total, 6000);
    ctrl().choisirMode(ModeCommande.emporter);
    expect(p().total, 5500);
  });

  test('la clé d\'idempotence est stable tant que le panier ne change pas', () {
    ctrl().ajouter(resto, ndole);
    final cle = p().cleIdempotence;
    expect(c.read(panierProvider).cleIdempotence, cle);
    ctrl().ajouter(resto, ndole);
    expect(p().cleIdempotence, isNot(cle));
  });

  test('un plat d\'un autre restaurant remplace le panier', () {
    ctrl().ajouter(resto, ndole);
    expect(ctrl().changeraitDeRestaurant(autre), isTrue);
    ctrl().ajouter(autre, soya);
    expect(p().restaurant?.id, 'r2');
    expect(p().lignes.single.plat.id, 'p3');
  });

  test('retirer jusqu\'à zéro vide le panier', () {
    ctrl().ajouter(resto, ndole);
    ctrl().retirer('p1');
    expect(p().vide, isTrue);
    expect(p().restaurant, isNull);
  });
}
