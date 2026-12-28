import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dschang_saveurs/api/api_http.dart';
import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/erreur_api.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/etat/fichiers.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/ui/photos.dart';
import 'package:dschang_saveurs/ui/videos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'api_http_test.dart' show FauxAdaptateur, FauxJetons, json;
import 'inscription_test.dart' show SelecteurPhotoFactice, chargerPolice, pngTest;

/// En-tête d'un MP4, suffisant pour l'envoi en mode démo.
final mp4Test = Uint8List.fromList([0, 0, 0, 24, ...'ftypisom'.codeUnits, 0, 0]);

/// Deux photos au contenu différent, donc deux adresses différentes en démo.
class DeuxPhotos extends SelecteurPhotoFactice {
  @override
  Future<List<PhotoChoisie>> choisirPlusieurs({required int max}) async => [
    PhotoChoisie(pngTest, 'image/png'),
    PhotoChoisie(Uint8List.fromList([...pngTest, 0, 0, 0]), 'image/png'),
  ];
}

class SelecteurVideoFactice implements SelecteurVideo {
  Object? erreur;

  @override
  Future<VideoChoisie?> choisir({bool camera = false}) async {
    if (erreur != null) throw erreur!;
    return VideoChoisie(mp4Test, 'video/mp4');
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await chargerPolice('Outfit', 'assets/fonts/Outfit.ttf');
    await chargerPolice('DM Sans', 'assets/fonts/DMSans.ttf');
  });

  late ApiSimulee api;
  late SelecteurVideoFactice videos;
  late ProviderContainer conteneur;

  Future<void> ouvrirFiche(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    api = ApiSimulee(latence: Duration.zero, pasSuivi: const Duration(hours: 1));
    videos = SelecteurVideoFactice();
    conteneur = ProviderContainer(
      overrides: [
        apiProvider.overrideWithValue(api),
        stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
        preferencesProvider.overrideWithValue(PreferencesMemoire({ClesPreferences.bienvenueVue: 'oui'})),
        enregistreurFichiersProvider.overrideWithValue(EnregistreurMemoire()),
        selecteurPhotoProvider.overrideWithValue(DeuxPhotos()),
        selecteurVideoProvider.overrideWithValue(videos),
      ],
    );
    addTearDown(conteneur.dispose);
    await t.pumpWidget(UncontrolledProviderScope(container: conteneur, child: const AppDschang()));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Restaurateur'));
    await t.pumpAndSettle();
    await t.tap(find.text('Restaurateur'));
    await t.pumpAndSettle();
    await t.tap(find.text('Carte').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Ma fiche'));
    await t.pumpAndSettle();
  }

  Future<void> toucher(WidgetTester t, Finder f) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> fermer(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  testWidgets('le restaurateur ajoute cuisine, photos et vidéo ; le client les voit', (t) async {
    await ouvrirFiche(t);
    final avant = (await t.runAsync(() => api.lireRestaurant(ApiSimulee.restaurantDemo)))!;

    // Type de cuisine : nom trop court refusé, puis ajouté et sélectionné.
    await toucher(t, find.text('Ajouter un type'));
    final champ = find.widgetWithText(TextField, 'Type de cuisine');
    await t.enterText(champ, 'x');
    await t.tap(find.text('Ajouter').last);
    await t.pumpAndSettle();
    expect(find.textContaining('2 à 40 lettres'), findsOneWidget);
    await t.enterText(champ, 'sénégalaise');
    await t.tap(find.text('Ajouter').last);
    await t.pumpAndSettle();
    expect(t.widget<FilterChip>(find.widgetWithText(FilterChip, 'Sénégalaise')).selected, isTrue);

    // Deux photos d'un coup, à la suite de celle de la démo ; la première ajoutée passe en couverture.
    await toucher(t, find.bySemanticsLabel('Ajouter : Ajouter une photo'));
    await t.tap(find.text('Choisir dans la galerie'));
    await t.pumpAndSettle();
    expect(find.text('Couverture'), findsOneWidget);
    expect(find.text('Photo 3'), findsOneWidget);
    await toucher(t, find.byTooltip('Mettre en couverture').first);

    // Vidéo trop lourde : message clair ; puis une vidéo valide.
    videos.erreur = const ErreurApi('FICHIER_TROP_LOURD');
    await toucher(t, find.text('Ajouter une vidéo'));
    await t.tap(find.text('Choisir dans la galerie'));
    await t.pumpAndSettle();
    expect(find.textContaining('dépasse 20 Mo'), findsOneWidget);
    videos.erreur = null;
    await t.pump(const Duration(seconds: 5)); // Le message disparaît et libère le bouton.
    await t.pumpAndSettle();
    await toucher(t, find.text('Ajouter une vidéo'));
    await t.tap(find.text('Choisir dans la galerie'));
    await t.pumpAndSettle();
    expect(find.text('Regarder la vidéo'), findsOneWidget);

    await toucher(t, find.text('Enregistrer'));
    final r = (await t.runAsync(() => api.lireRestaurant(ApiSimulee.restaurantDemo)))!;
    expect(r.cuisines, [...avant.cuisines, 'senegalaise']);
    expect(r.photos, hasLength(3));
    expect(r.photos[1], avant.photos.single);
    expect(r.photos.first, startsWith('data:image/png;base64,'));
    expect(r.photoUrl, r.photos.first);
    expect(r.videoUrl, startsWith('data:video/mp4;base64,'));
    expect(
      r.horaires.map((h) => '${h.jour} ${h.ouverture} ${h.fermeture}'),
      avant.horaires.map((h) => '${h.jour} ${h.ouverture} ${h.fermeture}'),
      reason: 'horaires différents selon le jour : non modifiés, donc gardés',
    );

    // Côté client (le message « enregistrée » disparaît d'abord).
    await t.pump(const Duration(seconds: 5));
    await t.runAsync(() => conteneur.read(sessionProvider.notifier).deconnecter());
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Client'));
    await t.pumpAndSettle();
    await t.tap(find.text('Client'));
    await t.pumpAndSettle();
    await toucher(t, find.text('Chez Mama Ngo').first);
    await t.pumpAndSettle();
    expect(find.text('Sénégalaise'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Ouvrir la photo 2 sur 4'));
    await t.pumpAndSettle();
    expect(find.text('2 / 4'), findsOneWidget);
    await t.tap(find.byTooltip('Suivant'));
    await t.pumpAndSettle();
    expect(find.text('3 / 4'), findsOneWidget);
    await t.tap(find.byTooltip('Suivant'));
    await t.pumpAndSettle();
    expect(find.text('4 / 4'), findsOneWidget);
    expect(find.byTooltip('Suivant'), findsNothing);
    await t.tap(find.byTooltip('Fermer'));
    await t.pumpAndSettle();

    // Le lecteur natif n'existe pas en test : la vidéo s'ouvre et l'échec est expliqué.
    await t.tap(find.bySemanticsLabel('Regarder la vidéo'));
    await t.pumpAndSettle();
    expect(find.text('Impossible de lire la vidéo.'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('la vidéo est facultative et se retire', (t) async {
    await ouvrirFiche(t);
    await toucher(t, find.text('Ajouter une vidéo'));
    await t.tap(find.text('Filmer'));
    await t.pumpAndSettle();
    await toucher(t, find.byTooltip('Retirer la vidéo'));
    expect(find.text('Ajouter une vidéo'), findsOneWidget);
    await toucher(t, find.text('Enregistrer'));
    final r = (await t.runAsync(() => api.lireRestaurant(ApiSimulee.restaurantDemo)))!;
    expect(r.videoUrl, isNull);
    await fermer(t);
  });

  test('envoyerVideo envoie le fichier brut avec son type, et lit l\'adresse', () async {
    final dio = Dio();
    final faux = FauxAdaptateur((_) => json({'id': 'v', 'url': '/api/v1/videos/v'}, 201));
    dio.httpClientAdapter = faux;
    final http = ApiHttp(urlBase: 'https://t/api/v1', jetons: FauxJetons('j'), langue: () => 'fr', dio: dio);
    expect(await http.envoyerVideo(mp4Test, type: 'video/mp4'), '/api/v1/videos/v');
    final q = faux.requetes.single;
    expect(q.uri.path, '/api/v1/videos');
    expect(q.headers[Headers.contentTypeHeader], 'video/mp4');
    expect(q.data, mp4Test);
  });

  test('type de vidéo d\'après le contenu', () {
    expect(typeVideo(mp4Test), 'video/mp4');
    expect(typeVideo(Uint8List.fromList([0x1a, 0x45, 0xdf, 0xa3, 0, 0])), 'video/webm');
    expect(typeVideo(Uint8List.fromList(List.filled(20, 1))), isNull);
  });
}
