import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'modeles.dart';
import 'modeles_sprint2.dart';

const _indigo = PdfColor.fromInt(0xFF22307A);
const _safranClair = PdfColor.fromInt(0xFFFFF4DC);
const _encre = PdfColor.fromInt(0xFF14162B);
const _gris = PdfColor.fromInt(0xFF5B5F77);
const _ligne = PdfColor.fromInt(0xFFE6E8F0);
const _marge = 50.0;

/// Icône de la plateforme, même dessin que `ui/logo.dart`.
const _icone =
    '<svg viewBox="0 0 160 160"><rect width="160" height="160" rx="44" fill="#FFB627"/>'
    '<path d="M40 34 h30 a46 46 0 0 1 0 92 h-30 z" fill="#22307A"/>'
    '<path d="M60 58 l12 22 l-12 22 l-12 -22 z" fill="#FFB627"/>'
    '<path d="M122 44 v72 M131 44 v22 a9 9 0 0 1 -18 0 v-22" stroke="#22307A" stroke-width="7" fill="none" '
    'stroke-linecap="round"/></svg>';

/// Rapport PDF du mode démo, avec la même présentation que le service Avis et rapports
/// (`services/avis-rapports/src/rapports/pdf.ts`) : le restaurant en tête, la plateforme sur chaque page.
/// Sans [restaurant] : rapport global de l'admin.
Future<Uint8List> genererRapportDemo(
  Statistiques stats, {
  Restaurant? restaurant,
  List<Categorie> quartiers = const [],
  List<Categorie> cuisines = const [],
  Langue langue = Langue.fr,
  DateTime? genereLe,
}) {
  final en = langue == Langue.en;
  String t(String fr, String anglais) => en ? anglais : fr;
  String montant(num v) =>
      '${v.toInt().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => en ? ',' : ' ')} FCFA';
  String date(String d) => en ? d : d.split('-').reversed.join('/');

  final source = t(
    'Rapport tiré de la plateforme Dschang Saveurs',
    'Report generated from the Dschang Saveurs platform',
  );
  // Heure de Dschang (UTC+1).
  final maintenant = (genereLe ?? DateTime.now()).toUtc().add(const Duration(hours: 1)).toIso8601String();

  pw.Widget marge(pw.Widget enfant) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: _marge),
    child: enfant,
  );
  pw.Widget section(String s) => marge(
    pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14, bottom: 5),
      child: pw.Text(s, style: _style(13, gras: true, couleur: _indigo)),
    ),
  );
  // Une ligne par widget : le tableau se coupe entre deux lignes d'une page à l'autre.
  pw.Widget ligne(List<String> cellules, List<int> parts, {bool gras = false}) => marge(
    pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _ligne)),
      ),
      child: pw.Row(
        children: [
          for (final (i, c) in cellules.indexed)
            pw.Expanded(
              flex: parts[i],
              child: pw.Text(
                _latin(c),
                maxLines: 1,
                textAlign: i == 0 ? pw.TextAlign.left : pw.TextAlign.right,
                style: _style(10, gras: gras),
              ),
            ),
        ],
      ),
    ),
  );

  final terminees = ['livree', 'servie'].fold(0, (s, k) => s + (stats.commandesParStatut[k] as int? ?? 0));
  final ca = t("Chiffre d'affaires", 'Revenue');
  final commandes = t('Commandes', 'Orders');
  final modes = {
    'sur_place': t('Sur place', 'Dine-in'),
    'emporter': t('À emporter', 'Takeaway'),
    'livraison': t('Livraison', 'Delivery'),
  };

  final doc = pw.Document(
    title: '${t("Rapport d'activité", 'Activity report')} ${restaurant?.nom ?? ''}'.trim(),
    author: 'Dschang Saveurs',
    subject: source,
  );
  doc.addPage(
    pw.MultiPage(
      maxPages: 60,
      pageTheme: const pw.PageTheme(pageFormat: PdfPageFormat.a4, margin: pw.EdgeInsets.only(bottom: 26)),
      header: (c) => pw.SizedBox(height: c.pageNumber == 1 ? 0 : _marge),
      footer: (c) => marge(
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 14),
          child: pw.Row(
            children: [
              pw.SvgImage(svg: _icone, width: 14, height: 14),
              pw.SizedBox(width: 6),
              pw.Expanded(
                child: pw.Text(
                  [source, if (restaurant != null) _latin(restaurant.nom)].join(' - '),
                  maxLines: 1,
                  style: _style(8, couleur: _gris),
                ),
              ),
              pw.Text('Page ${c.pageNumber} / ${c.pagesCount}', style: _style(8, couleur: _gris)),
            ],
          ),
        ),
      ),
      build: (_) => [
        if (restaurant != null) _identite(restaurant, quartiers, cuisines, langue),
        pw.Container(
          color: _safranClair,
          padding: const pw.EdgeInsets.symmetric(horizontal: _marge, vertical: 9),
          child: pw.Row(
            children: [
              pw.SvgImage(svg: _icone, width: 28, height: 28),
              pw.SizedBox(width: 10),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(source, style: _style(11, gras: true, couleur: _indigo)),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    t('Mode démo : chiffres fictifs, sans valeur.', 'Demo mode: sample figures only.'),
                    style: _style(8.5, couleur: _gris),
                  ),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 22),
        marge(pw.Text(t("Rapport d'activité", 'Activity report'), style: _style(18, gras: true, couleur: _indigo))),
        if (restaurant == null)
          marge(pw.Text(t('Toute la plateforme', 'Whole platform'), style: _style(13, gras: true))),
        pw.SizedBox(height: 5),
        marge(
          pw.Text(
            '${t('Période', 'Period')} : ${date(stats.du ?? '')} ${t('au', 'to')} ${date(stats.au ?? '')}',
            style: _style(10),
          ),
        ),
        marge(
          pw.Text(
            '${t('Généré le', 'Generated on')} ${date(maintenant.substring(0, 10))} ${maintenant.substring(11, 16)}',
            style: _style(10, couleur: _gris),
          ),
        ),
        section(t('Totaux', 'Totals')),
        for (final (libelle, valeur) in [
          (t('Commandes reçues', 'Orders received'), '${stats.commandes}'),
          (t('Commandes terminées (livrées ou servies)', 'Completed orders (delivered or served)'), '$terminees'),
          (ca, montant(stats.chiffreAffaires)),
          (t('Panier moyen', 'Average basket'), montant(stats.panierMoyen)),
          (t('Réservations', 'Reservations'), '${stats.reservations}'),
          if (stats.noteMoyenne != null)
            (t('Note moyenne des avis', 'Average review rating'), '${stats.noteMoyenne} / 5'),
          if (stats.restaurantsActifs != null)
            (t('Restaurants actifs', 'Active restaurants'), '${stats.restaurantsActifs}'),
          (t('Commissions de la plateforme', 'Platform commissions'), montant(stats.commissions)),
          (t('Réservations payées', 'Paid reservations'), montant(stats.reservationsMontant)),
          (t('  dont part de la plateforme', '  of which platform share'), montant(stats.reservationsCommissions)),
        ])
          ligne([libelle, valeur], const [7, 3]),
        section(t('Par mode', 'By order type')),
        ligne([t('Mode', 'Type'), commandes, ca], const [40, 25, 35], gras: true),
        for (final m in modes.entries)
          ligne(
            [
              m.value,
              '${(stats.parMode[m.key] as Map?)?['nombre'] ?? 0}',
              montant((stats.parMode[m.key] as Map?)?['montant'] as num? ?? 0),
            ],
            const [40, 25, 35],
          ),
        section(t('Plats les plus vendus', 'Best-selling dishes')),
        if (stats.platsLesPlusVendus.isEmpty)
          marge(pw.Text(t('Aucune vente sur la période.', 'No sales in this period.'), style: _style(10)))
        else
          ligne([t('Plat', 'Dish'), t('Quantité', 'Quantity'), ca], const [50, 20, 30], gras: true),
        for (final p in stats.platsLesPlusVendus.take(10))
          ligne([p.nom, '${p.quantite}', montant(p.chiffreAffaires)], const [50, 20, 30]),
        section(t('Par jour', 'By day')),
        ligne(['Date', commandes, ca], const [40, 25, 35], gras: true),
        for (final j in stats.parJour)
          ligne([date(j.date), '${j.commandes}', montant(j.chiffreAffaires)], const [40, 25, 35]),
      ],
    ),
  );
  return doc.save();
}

/// Bandeau du restaurant : logo (sinon photo, sinon initiales), nom, cuisines, adresse et contacts.
pw.Widget _identite(Restaurant r, List<Categorie> quartiers, List<Categorie> cuisines, Langue langue) {
  String libelle(List<Categorie> l, String code) {
    final c = l.where((c) => c.code == code).firstOrNull;
    return c == null ? code : (langue == Langue.en ? c.libelleEn : c.libelleFr);
  }

  final quartier = libelle(quartiers, r.quartier);
  final adresse = r.adresse ?? '';
  final lignes = [
    r.cuisines.map((c) => libelle(cuisines, c)).join(', '),
    // L'adresse cite souvent déjà le quartier.
    adresse.toLowerCase().contains(quartier.toLowerCase())
        ? adresse
        : [adresse, quartier].where((s) => s.isNotEmpty).join(', '),
    [_telephone(r.telephone), r.email].whereType<String>().join('  |  '),
  ].where((s) => s.isNotEmpty);

  final logo = _image(r.logoUrl);
  final photo = logo == null ? _image(r.photoUrl) : null;
  final initiales = r.nom
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((m) => m.isNotEmpty)
      .take(2)
      .map((m) => m[0].toUpperCase())
      .join();
  return pw.Container(
    color: _indigo,
    padding: const pw.EdgeInsets.symmetric(horizontal: _marge, vertical: 22),
    child: pw.Row(
      children: [
        pw.ClipRRect(
          horizontalRadius: 14,
          verticalRadius: 14,
          child: pw.Container(
            width: 84,
            height: 84,
            color: PdfColors.white,
            alignment: pw.Alignment.center,
            padding: pw.EdgeInsets.all(logo == null ? 0 : 6),
            child: logo != null
                ? pw.Image(logo)
                : photo != null
                ? pw.Image(photo, fit: pw.BoxFit.cover, width: 84, height: 84)
                : pw.Text(_latin(initiales), style: _style(34, gras: true, couleur: _indigo)),
          ),
        ),
        pw.SizedBox(width: 18),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(_latin(r.nom), maxLines: 2, style: _style(20, gras: true, couleur: PdfColors.white)),
              pw.SizedBox(height: 4),
              for (final l in lignes)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 3),
                  child: pw.Text(_latin(l), maxLines: 1, style: _style(10, couleur: PdfColors.white)),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

pw.TextStyle _style(double taille, {bool gras = false, PdfColor couleur = _encre}) =>
    pw.TextStyle(font: gras ? pw.Font.helveticaBold() : pw.Font.helvetica(), fontSize: taille, color: couleur);

String? _telephone(String? t) => t?.replaceFirstMapped(
  RegExp(r'^\+237(\d{3})(\d{2})(\d{2})(\d{2})$'),
  (m) => '+237 ${m[1]} ${m[2]} ${m[3]} ${m[4]}',
);

/// En démo, une photo envoyée est gardée en `data:` ; les autres adresses ne sont pas téléchargées.
pw.ImageProvider? _image(String? url) {
  if (url == null || !url.startsWith('data:')) return null;
  try {
    return pw.MemoryImage(base64Decode(url.substring(url.indexOf(',') + 1)));
  } catch (_) {
    return null;
  }
}

/// La police standard du PDF ne connaît que le Latin-1.
String _latin(String s) => s
    .replaceAll('œ', 'oe')
    .replaceAll('Œ', 'Oe')
    .replaceAll('’', "'")
    .replaceAll(RegExp('[–—]'), '-')
    .replaceAll('…', '...')
    .replaceAll(RegExp(r'[^\x00-\xFF]'), '?');
