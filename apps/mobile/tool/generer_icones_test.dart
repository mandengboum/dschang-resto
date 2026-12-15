// Génère les icônes Android, iOS et web à partir du monogramme (lib/ui/logo.dart, d'après design/logo/).
// Usage : flutter test tool/generer_icones_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dschang_saveurs/ui/logo.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> ecrire(String chemin, int taille, {bool arrondi = true, double echelle = 1, bool blanc = false}) async {
  final enregistreur = ui.PictureRecorder();
  final canvas = ui.Canvas(enregistreur);
  PeintreLogo(
    monochrome: blanc,
    coinsArrondis: arrondi,
    echelleMotif: echelle,
  ).paint(canvas, ui.Size.square(taille.toDouble()));
  final image = await enregistreur.endRecording().toImage(taille, taille);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File(chemin)
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  test('icônes', () async {
    // Android (icônes classiques, coins arrondis du logo).
    const android = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};
    for (final e in android.entries) {
      await ecrire('android/app/src/main/res/mipmap-${e.key}/ic_launcher.png', e.value);
    }
    // iOS : carré plein, le système arrondit ; pas de transparence.
    final ios = Directory('ios/Runner/Assets.xcassets/AppIcon.appiconset');
    for (final f in ios.listSync().whereType<File>().where((f) => f.path.endsWith('.png'))) {
      final m = RegExp(r'Icon-App-([\d.]+)x[\d.]+@(\d)x\.png$').firstMatch(f.path)!;
      final taille = (double.parse(m.group(1)!) * int.parse(m.group(2)!)).round();
      await ecrire(f.path, taille, arrondi: false);
    }
    // Web : favicon et icônes PWA ; « maskable » = plein cadre, motif dans la zone sûre (80 %).
    await ecrire('web/favicon.png', 32);
    await ecrire('web/icons/Icon-192.png', 192);
    await ecrire('web/icons/Icon-512.png', 512);
    await ecrire('web/icons/Icon-maskable-192.png', 192, arrondi: false, echelle: 0.8);
    await ecrire('web/icons/Icon-maskable-512.png', 512, arrondi: false, echelle: 0.8);
    // Écran de lancement natif : logo blanc sur fond indigo.
    await ecrire('android/app/src/main/res/drawable-nodpi/logo_demarrage.png', 288, blanc: true);
    for (final (suffixe, taille) in [('', 96), ('@2x', 192), ('@3x', 288)]) {
      await ecrire('ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage$suffixe.png', taille, blanc: true);
    }
  });
}
