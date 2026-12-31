import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/api_dschang.dart';
import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/donnees_client.dart' show categoriesProvider;
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/champ_quartier.dart';
import '../../ui/composants.dart';
import '../../ui/photos.dart';
import '../auth/cadre_auth.dart' show normaliserTelephone;
import '../restaurateur/livreurs.dart' show libelleMoyen;

/// Saisie du dossier d'un livreur, d'après ce que demandent les plateformes de livraison au
/// Cameroun : photo, CNI (numéro et photo), moyen de transport, permis et immatriculation pour
/// une moto ou une voiture, quartiers desservis, compte Mobile Money et contact d'urgence.
class DonneesLivreur {
  final cni = TextEditingController();
  final permis = TextEditingController();
  final immatriculation = TextEditingController();
  final numeroMomo = TextEditingController();
  final urgenceNom = TextEditingController();
  final urgenceTel = TextEditingController();
  MoyenLivreur moyen = MoyenLivreur.moto;
  OperateurMobileMoney operateur = OperateurMobileMoney.mtn;
  final Set<String> zones = {};

  /// « Autre » coché : quartier écrit à la main.
  bool autreZone = false;
  final nomAutreZone = TextEditingController();
  PhotoChoisie? photo;
  PhotoChoisie? piece;

  bool get motorise => moyen == MoyenLivreur.moto || moyen == MoyenLivreur.voiture;

  void dispose() {
    for (final c in [cni, permis, immatriculation, numeroMomo, urgenceNom, urgenceTel, nomAutreZone]) {
      c.dispose();
    }
  }

  String? erreurCni(AppLocalizations l) =>
      RegExp(r'^[A-Za-z0-9 -]{5,20}$').hasMatch(cni.text.trim()) ? null : l.livreurErreurCni;
  String? erreurZones(AppLocalizations l) => zones.isEmpty && !autreZone ? l.livreurErreurZones : null;
  String? erreurAutreZone(AppLocalizations l) =>
      !autreZone || quartierValide(nomAutreZone.text.trim()) ? null : l.quartierAutreErreur;
  String? erreurMomo(AppLocalizations l) =>
      numeroMomo.text.trim().isEmpty || normaliserTelephone(numeroMomo.text) != null ? null : l.erreurTelephoneFormat;
  String? erreurUrgence(AppLocalizations l) =>
      urgenceTel.text.trim().isEmpty || normaliserTelephone(urgenceTel.text) != null ? null : l.erreurTelephoneFormat;

  /// Vrai si le dossier peut être envoyé.
  bool valide(AppLocalizations l) =>
      [erreurCni(l), erreurZones(l), erreurAutreZone(l), erreurMomo(l), erreurUrgence(l)].every((e) => e == null);

  /// Envoie les photos (le compte doit être connecté) puis construit l'inscription.
  /// Sans numéro Mobile Money saisi, le téléphone du livreur est utilisé.
  Future<InscriptionLivreur> construire(ApiDschang api, {required String nom, required String telephone}) async {
    String? photoUrl;
    String? pieceUrl;
    if (photo != null) photoUrl = await api.envoyerImage(photo!.octets, type: photo!.type);
    if (piece != null) pieceUrl = await api.envoyerImage(piece!.octets, type: piece!.type, privee: true);
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    return InscriptionLivreur(
      nom: nom,
      telephone: telephone,
      moyen: moyen,
      photoUrl: photoUrl,
      pieceIdentiteUrl: pieceUrl,
      zones: {...zones, if (autreZone) resoudreQuartier(const [], nomAutreZone.text)}.toList(),
      dossier: DossierLivreur(
        numeroCni: t(cni),
        numeroPermis: motorise ? t(permis) : null,
        immatriculation: motorise ? t(immatriculation) : null,
        mobileMoney: CompteMobileMoney(operateur: operateur, numero: normaliserTelephone(numeroMomo.text) ?? telephone),
        contactUrgenceNom: t(urgenceNom),
        contactUrgenceTelephone: normaliserTelephone(urgenceTel.text),
      ),
    );
  }
}

/// Champs du dossier livreur. [tente] : afficher les erreurs (après un premier essai d'envoi).
class ChampsLivreur extends ConsumerStatefulWidget {
  const ChampsLivreur({super.key, required this.donnees, required this.tente});
  final DonneesLivreur donnees;
  final bool tente;

  @override
  ConsumerState<ChampsLivreur> createState() => _EtatChampsLivreur();
}

class _EtatChampsLivreur extends ConsumerState<ChampsLivreur> {
  DonneesLivreur get d => widget.donnees;

  Future<void> _photo({required bool piece}) async {
    final p = await demanderPhoto(context, ref);
    if (p == null || !mounted) return;
    setState(() => piece ? d.piece = p : d.photo = p);
  }

  void _maj(String _) => widget.tente ? setState(() {}) : null;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    String? si(String? Function(AppLocalizations) f) => widget.tente ? f(l) : null;
    final cat = ref.watch(categoriesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Titre(l.livreurSectionIdentite),
        Wrap(
          spacing: Espace.e12,
          runSpacing: Espace.e12,
          children: [
            CasePhoto(
              libelle: l.livreurPhotoProfil,
              locale: d.photo,
              rond: true,
              onChoisir: () => _photo(piece: false),
              onRetirer: () => setState(() => d.photo = null),
            ),
            CasePhoto(
              libelle: l.livreurPhotoCni,
              locale: d.piece,
              onChoisir: () => _photo(piece: true),
              onRetirer: () => setState(() => d.piece = null),
            ),
          ],
        ),
        const SizedBox(height: Espace.e8),
        Text(l.livreurPhotosAide, style: texte(12, couleur: Couleurs.gris)),
        const SizedBox(height: Espace.e12),
        TextField(
          controller: d.cni,
          textCapitalization: TextCapitalization.characters,
          onChanged: _maj,
          decoration: InputDecoration(labelText: l.livreurChampCni, errorText: si(d.erreurCni)),
        ),
        _Titre(l.livreurMoyen),
        Wrap(
          spacing: Espace.e8,
          runSpacing: Espace.e8,
          children: [
            for (final m in MoyenLivreur.values)
              Puce(libelle: libelleMoyen(l, m.valeur), active: m == d.moyen, onTap: () => setState(() => d.moyen = m)),
          ],
        ),
        if (d.motorise) ...[
          const SizedBox(height: Espace.e12),
          TextField(
            controller: d.permis,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: l.livreurChampPermis),
          ),
          const SizedBox(height: Espace.e12),
          TextField(
            controller: d.immatriculation,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: l.livreurChampImmatriculation, hintText: 'OU 123 AB'),
          ),
        ],
        _Titre(l.livreurChampZones),
        if (si(d.erreurZones) != null)
          Padding(
            padding: const EdgeInsets.only(bottom: Espace.e8),
            child: Text(si(d.erreurZones)!, style: texte(12, couleur: Couleurs.pimentTexte)),
          ),
        cat.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text(messageErreur(l, e), style: texte(13, couleur: Couleurs.pimentTexte)),
          data: (c) => Wrap(
            spacing: Espace.e8,
            runSpacing: Espace.e8,
            children: [
              for (final q in c.quartiers)
                FilterChip(
                  label: Text(q.libelle(l.localeName)),
                  selected: d.zones.contains(q.code),
                  onSelected: (v) => setState(() => v ? d.zones.add(q.code) : d.zones.remove(q.code)),
                ),
              FilterChip(
                label: Text(l.quartierAutre),
                selected: d.autreZone,
                onSelected: (v) => setState(() => d.autreZone = v),
              ),
            ],
          ),
        ),
        if (d.autreZone) ...[
          const SizedBox(height: Espace.e12),
          TextField(
            controller: d.nomAutreZone,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            onChanged: _maj,
            decoration: InputDecoration(
              labelText: l.quartierAutreNom,
              counterText: '',
              errorText: si(d.erreurAutreZone),
              errorMaxLines: 2,
            ),
          ),
        ],
        _Titre(l.livreurSectionPaiement),
        Text(l.livreurPaiementAide, style: texte(12, couleur: Couleurs.gris)),
        const SizedBox(height: Espace.e8),
        ChoixOperateur(valeur: d.operateur, onChanged: (o) => setState(() => d.operateur = o)),
        const SizedBox(height: Espace.e12),
        TextField(
          controller: d.numeroMomo,
          keyboardType: TextInputType.phone,
          onChanged: _maj,
          decoration: InputDecoration(
            labelText: l.champNumeroMobileMoney,
            helperText: l.livreurMomoAide,
            prefixText: '+237 ',
            errorText: si(d.erreurMomo),
          ),
        ),
        _Titre(l.livreurSectionUrgence),
        TextField(
          controller: d.urgenceNom,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: l.livreurChampUrgenceNom),
        ),
        const SizedBox(height: Espace.e12),
        TextField(
          controller: d.urgenceTel,
          keyboardType: TextInputType.phone,
          onChanged: _maj,
          decoration: InputDecoration(
            labelText: l.livreurChampUrgenceTel,
            prefixText: '+237 ',
            errorText: si(d.erreurUrgence),
          ),
        ),
      ],
    );
  }
}

/// MTN Mobile Money ou Orange Money.
class ChoixOperateur extends StatelessWidget {
  const ChoixOperateur({super.key, required this.valeur, required this.onChanged});
  final OperateurMobileMoney valeur;
  final ValueChanged<OperateurMobileMoney> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SegmentedButton<OperateurMobileMoney>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(value: OperateurMobileMoney.mtn, label: Text(l.operateurMtn)),
        ButtonSegment(value: OperateurMobileMoney.orange, label: Text(l.operateurOrange)),
      ],
      selected: {valeur},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

class _Titre extends StatelessWidget {
  const _Titre(this.t);
  final String t;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Espace.e20, bottom: Espace.e8),
    child: Text(t, style: texte(15, graisse: 700)),
  );
}
