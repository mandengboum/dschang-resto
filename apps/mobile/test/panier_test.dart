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
  services: Services(emporter: true, livraison: true, fraisLivraison: 300),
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
    ctrl().choisirMode(resto, ModeCommande.emporter);
    expect(p().total, 5500);
  });

  test('la livraison est un prix unique du restaurant, quel que soit le nombre de plats', () {
    for (var i = 0; i < 5; i++) {
      ctrl().ajouter(resto, ndole);
    }
    ctrl().ajouter(resto, jus);
    expect(p().fraisLivraison, 500);
  });

  test('plusieurs restaurants : une part, un mode et des frais pour chacun', () {
    ctrl()
      ..ajouter(resto, ndole)
      ..ajouter(autre, soya)
      ..ajouter(autre, soya);
    expect(p().groupes.map((g) => g.restaurant.id), ['r1', 'r2']);
    expect((p().nombre, p().sousTotal, p().fraisLivraison, p().total), (3, 5500, 800, 6300));
    ctrl().choisirMode(autre, ModeCommande.emporter);
    expect(p().groupe('r1')!.mode, ModeCommande.livraison);
    expect(p().groupe('r2')!.mode, ModeCommande.emporter);
    expect(p().total, 6000);
  });

  test('la clé d\'idempotence d\'un restaurant ne change qu\'avec sa part du panier', () {
    ctrl().ajouter(resto, ndole);
    final cle = p().groupe('r1')!.cleIdempotence;
    ctrl().ajouter(autre, soya);
    expect(p().groupe('r1')!.cleIdempotence, cle);
    expect(p().groupe('r2')!.cleIdempotence, isNot(cle));
    ctrl().ajouter(resto, ndole);
    expect(p().groupe('r1')!.cleIdempotence, isNot(cle));
  });

  test('retirer jusqu\'à zéro retire le restaurant, puis vide le panier', () {
    ctrl()
      ..ajouter(resto, ndole)
      ..ajouter(autre, soya)
      ..retirer('p1');
    expect(p().groupes.single.restaurant.id, 'r2');
    ctrl().retirer('p3');
    expect(p().vide, isTrue);
  });
}
