import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/donnees_client.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/squelettes.dart';
import '../auth/cadre_auth.dart' show normaliserTelephone;
import 'commun_client.dart';
import 'onglets_a_venir.dart' show mesReservationsProvider;
import 'paiement_reservation.dart';

const _uuid = Uuid();
const personnesMax = 50;

/// Jours proposés d'un geste ; au-delà, le calendrier.
const joursRapides = 14;

/// Dernier jour réservable dans le calendrier, à partir d'aujourd'hui.
const joursMax = 90;

String dateApi(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// 06 · Réservation de table.
class EcranReservation extends ConsumerStatefulWidget {
  const EcranReservation({super.key, required this.restaurantId, this.aujourdhui});
  final String restaurantId;

  /// Date de départ du sélecteur (tests) ; aujourd'hui par défaut.
  final DateTime? aujourdhui;

  @override
  ConsumerState<EcranReservation> createState() => _EtatReservation();
}

class _EtatReservation extends ConsumerState<EcranReservation> {
  late final DateTime _debut = DateUtils.dateOnly(widget.aujourdhui ?? DateTime.now());
  late DateTime _date = _debut;
  String? _heure;
  String? _typeId;
  int _personnes = 2;
  final _note = TextEditingController();
  late final TextEditingController _nom;
  late final TextEditingController _tel;
  bool _tente = false;
  Future<List<Creneau>>? _creneaux;
  bool _enCours = false;

  /// Demande déjà créée mais pas payée (feuille de paiement fermée).
  Reservation? _aPayer;

  /// Clé d'idempotence de la demande ; renouvelée quand un choix change, gardée pour un renvoi.
  String _cle = _uuid.v4();

  @override
  void initState() {
    super.initState();
    final u = ref.read(sessionProvider).utilisateur;
    _nom = TextEditingController(text: u?.nom);
    _tel = TextEditingController(text: u?.telephone?.replaceFirst('+237', ''));
    _charger();
  }

  @override
  void dispose() {
    _note.dispose();
    _nom.dispose();
    _tel.dispose();
    super.dispose();
  }

  void _charger() {
    _creneaux = ref.read(apiProvider).listerCreneaux(widget.restaurantId, date: dateApi(_date), personnes: _personnes);
    _creneaux!.then((liste) {
      if (!mounted) return;
      final h = _heure;
      if (h != null && !liste.any((c) => c.heure == h && _places(c) >= _personnes)) {
        setState(() => _heure = null);
      }
    }, onError: (_) {});
  }

  /// Places du créneau pour le type choisi, sinon pour le type qui en a le plus.
  int _places(Creneau c) =>
      c.typesTable.where((t) => t.id == _typeId).firstOrNull?.placesRestantes ?? c.placesRestantes;

  void _changer(VoidCallback f, {bool recharger = false}) {
    setState(() {
      f();
      _cle = _uuid.v4();
      if (recharger) _charger();
    });
  }

  Future<void> _reserver(Restaurant r, TypeTable type) async {
    final l = AppLocalizations.of(context);
    final nom = _nom.text.trim();
    final telephone = normaliserTelephone(_tel.text);
    if (nom.length < 2 || telephone == null) {
      setState(() => _tente = true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l.reservationCompleterInfos)));
      return;
    }
    setState(() => _enCours = true);
    try {
      final api = ref.read(apiProvider);
      final avant = _aPayer;
      if (avant != null && (avant.payerAvant?.isBefore(DateTime.now()) ?? false)) {
        // Trop tard pour payer la demande d'avant : on en refait une.
        _aPayer = null;
        _cle = _uuid.v4();
      }
      final res = await api.reserver(
        ReservationSaisie(
          restaurantId: r.id,
          date: dateApi(_date),
          heure: _heure!,
          personnes: _personnes,
          clientNom: nom,
          clientTelephone: telephone,
          typeTableId: type.id,
          note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        ),
        cleIdempotence: _cle,
      );
      if (_aPayer != null && _aPayer!.id != res.id) {
        // Les choix ont changé : la demande d'avant, jamais payée, rend ses places sans attendre.
        unawaited(api.changerStatutReservation(_aPayer!.id, StatutReservation.annulee).then((_) {}, onError: (_) {}));
      }
      _aPayer = res;
      ref.invalidate(mesReservationsProvider);
      if (!mounted) return;
      setState(() => _enCours = false);
      final paye = await payerReservation(context, res);
      if (!mounted) return;
      ref.invalidate(mesReservationsProvider);
      if (!paye) {
        final limite = res.payerAvant?.toLocal();
        if (limite != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l.reservationResteAPayer(DateFormat.Hm(l.localeName).format(limite)))));
        }
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.check_circle_rounded, color: Couleurs.feuille, size: 40),
                const SizedBox(height: Espace.e12),
                Text(l.reservationEnvoyee, textAlign: TextAlign.center, style: titre(Typo.section)),
                const SizedBox(height: Espace.e8),
                Text(
                  l.reservationEnvoyeeAide(r.nom, _libelleDate(l, _date, court: false), res.heure, res.personnes),
                  textAlign: TextAlign.center,
                  style: texte(15, couleur: Couleurs.gris),
                ),
                const SizedBox(height: Espace.e8),
                Text(
                  '${l.reservationAuNom(nom)} · $telephone',
                  textAlign: TextAlign.center,
                  style: texte(15, graisse: 600),
                ),
                const SizedBox(height: Espace.e4),
                Text(
                  '${type.nom} · ${l.reservationPayee(formaterXaf(c, res.prix))}',
                  textAlign: TextAlign.center,
                  style: texte(15, graisse: 600),
                ),
                const SizedBox(height: Espace.e16),
                ElevatedButton(onPressed: () => Navigator.of(c).pop(), child: Text(l.actionCompris)),
              ],
            ),
          ),
        ),
      );
      if (mounted) context.canPop() ? context.pop() : context.go('/client/accueil');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(messageErreur(l, e))));
      if (e is! ErreurApi) return;
      if (e.code == 'CRENEAU_COMPLET') _changer(() => _heure = null, recharger: true);
      if (e.code == 'TYPE_TABLE_INVALIDE') _changer(() => _typeId = null, recharger: true);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  Future<void> _autreDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _debut,
      lastDate: _debut.add(const Duration(days: joursMax)),
    );
    if (d != null && mounted) _changer(() => _date = d, recharger: true);
  }

  /// Ajoute une demande courante au texte libre, ou l'en retire.
  void _basculerDemande(String demande) => _changer(() {
    final parties = _note.text.split(', ').where((x) => x.trim().isNotEmpty).toList();
    parties.contains(demande) ? parties.remove(demande) : parties.add(demande);
    _note.text = parties.join(', ');
  });

  String _libelleDate(AppLocalizations l, DateTime d, {bool court = true}) =>
      DateFormat(court ? 'E d' : 'EEEE d MMMM', l.localeName).format(d);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final fiche = ref.watch(restaurantProvider(widget.restaurantId));
    final cat = ref.watch(categoriesProvider).value;

    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: fiche.when(
        loading: () => const SqueletteListe(),
        error: (e, _) => SafeArea(
          child: BlocErreur(
            message: messageErreur(l, e),
            onReessayer: () => ref.invalidate(restaurantProvider(widget.restaurantId)),
          ),
        ),
        data: (r) => Column(
          children: [
            EnTeteSimple(
              intitule: l.reservationTitre,
              sousTitre: '${r.nom} · ${libelleDe(cat?.quartiers, r.quartier, l.localeName)}',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e16),
                children: [
                  LayoutBuilder(
                    builder: (_, c) =>
                        Visuel(url: r.photoUrl, largeur: c.maxWidth, hauteur: 120, rayon: Rayons.carte, graine: r.nom),
                  ),
                  const SizedBox(height: Espace.e20),
                  Text(l.reservationDate, style: texte(15, graisse: 700)),
                  const SizedBox(height: Espace.e12),
                  SizedBox(
                    height: 68,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: joursRapides,
                      separatorBuilder: (_, _) => const SizedBox(width: Espace.e8),
                      itemBuilder: (_, i) =>
                          SizedBox(width: 62, child: _caseDate(l, DateUtils.addDaysToDate(_debut, i))),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(child: Text(_libelleDate(l, _date, court: false), style: texte(14, graisse: 600))),
                      TextButton.icon(
                        onPressed: _autreDate,
                        icon: const Icon(Icons.calendar_month_outlined, size: 18),
                        label: Text(l.reservationAutreDate),
                      ),
                    ],
                  ),
                  const SizedBox(height: Espace.e20),
                  Text(l.reservationHeure, style: texte(15, graisse: 700)),
                  const SizedBox(height: Espace.e12),
                  FutureBuilder(
                    future: _creneaux,
                    builder: (_, s) {
                      if (s.hasError) {
                        return Text(messageErreur(l, s.error!), style: texte(13, couleur: Couleurs.pimentTexte));
                      }
                      if (!s.hasData) return const LinearProgressIndicator();
                      return _creneauxWidget(l, s.data!);
                    },
                  ),
                  const SizedBox(height: Espace.e20),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: Espace.e14),
                    decoration: BoxDecoration(
                      color: Couleurs.brume,
                      borderRadius: BorderRadius.circular(Rayons.bouton),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(l.reservationPersonnes, style: texte(15, graisse: 700))),
                        BoutonIcone(
                          icone: Icons.remove_rounded,
                          libelle: l.actionRetirerUn,
                          taille: 40,
                          onPressed: _personnes > 1 ? () => _changer(() => _personnes--, recharger: true) : null,
                        ),
                        SizedBox(
                          width: 48,
                          child: Text('$_personnes', textAlign: TextAlign.center, style: titre(20)),
                        ),
                        BoutonIcone(
                          icone: Icons.add_rounded,
                          libelle: l.actionAjouterUn,
                          taille: 40,
                          fond: Couleurs.indigo,
                          couleur: Couleurs.blanc,
                          onPressed: _personnes < personnesMax
                              ? () => _changer(() => _personnes++, recharger: true)
                              : null,
                        ),
                      ],
                    ),
                  ),
                  FutureBuilder(future: _creneaux, builder: (_, s) => _typesWidget(l, s.data ?? const [])),
                  const SizedBox(height: Espace.e20),
                  Text(l.reservationVosInfos, style: texte(15, graisse: 700)),
                  const SizedBox(height: Espace.e4),
                  Text(l.reservationVosInfosAide, style: texte(13, couleur: Couleurs.gris)),
                  const SizedBox(height: Espace.e12),
                  TextField(
                    controller: _nom,
                    maxLength: 100,
                    autofillHints: const [AutofillHints.name],
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => _changer(() {}),
                    decoration: InputDecoration(
                      labelText: l.reservationNom,
                      counterText: '',
                      errorText: _tente && _nom.text.trim().length < 2 ? l.erreurNomRequis : null,
                    ),
                  ),
                  const SizedBox(height: Espace.e12),
                  TextField(
                    controller: _tel,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumberNational],
                    onChanged: (_) => _changer(() {}),
                    decoration: InputDecoration(
                      labelText: l.profilTelephone,
                      prefixText: '+237 ',
                      hintText: '6XX XX XX XX',
                      errorText: _tente && normaliserTelephone(_tel.text) == null ? l.erreurTelephoneFormat : null,
                    ),
                  ),
                  const SizedBox(height: Espace.e20),
                  Wrap(
                    spacing: Espace.e8,
                    runSpacing: Espace.e8,
                    children: [
                      for (final d in [
                        l.reservationRapideAnniversaire,
                        l.reservationRapideBebe,
                        l.reservationRapideTerrasse,
                        l.reservationRapideAcces,
                      ])
                        Puce(libelle: d, active: _note.text.split(', ').contains(d), onTap: () => _basculerDemande(d)),
                    ],
                  ),
                  const SizedBox(height: Espace.e12),
                  TextField(
                    controller: _note,
                    maxLength: 300,
                    minLines: 1,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => _changer(() {}),
                    decoration: InputDecoration(labelText: l.reservationDemande, hintText: l.reservationDemandeExemple),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                Espace.e16,
                Espace.e12,
                Espace.e16,
                Espace.e12 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FutureBuilder(
                    future: _creneaux,
                    builder: (_, s) {
                      final type = _typeChoisi(s.data ?? const []);
                      return ElevatedButton(
                        style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(Tailles.boutonPrincipal)),
                        onPressed: _heure == null || type == null || _enCours ? null : () => _reserver(r, type),
                        child: _enCours
                            ? const SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Couleurs.blanc),
                              )
                            : Text(
                                _heure == null
                                    ? l.reservationChoisirHeure
                                    : type == null
                                    ? l.reservationChoisirType
                                    : l.actionReserverPayer(formaterXaf(context, type.prix)),
                              ),
                      );
                    },
                  ),
                  const SizedBox(height: Espace.e8),
                  Text(
                    l.reservationNonRemboursee,
                    textAlign: TextAlign.center,
                    style: texte(12, graisse: 500, couleur: Couleurs.gris),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _caseDate(AppLocalizations l, DateTime d) {
    final choisie = DateUtils.isSameDay(d, _date);
    return Semantics(
      selected: choisie,
      button: true,
      child: Material(
        color: choisie ? Couleurs.indigo : Couleurs.blanc,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Rayons.bouton),
          side: choisie ? BorderSide.none : const BorderSide(color: Couleurs.ligne),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Rayons.bouton),
          onTap: () => _changer(() => _date = d, recharger: true),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                Text(
                  DateFormat('E', l.localeName).format(d).replaceAll('.', ''),
                  style: texte(12, graisse: 500, couleur: choisie ? texteSurIndigo : Couleurs.gris),
                ),
                const SizedBox(height: 2),
                Text('${d.day}', style: titre(20, couleur: choisie ? Couleurs.blanc : Couleurs.encre)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Types proposés : ceux du créneau choisi, sinon ceux du jour (mêmes noms et mêmes prix).
  List<TypeTable> _types(List<Creneau> liste) =>
      (liste.where((c) => c.heure == _heure).firstOrNull ?? liste.firstOrNull)?.typesTable ?? const [];

  /// Un seul type : rien à choisir.
  TypeTable? _typeChoisi(List<Creneau> liste) {
    final types = _types(liste);
    return types.length == 1 ? types.single : types.where((t) => t.id == _typeId).firstOrNull;
  }

  Widget _typesWidget(AppLocalizations l, List<Creneau> liste) {
    final types = _types(liste);
    if (types.isEmpty) return const SizedBox.shrink();
    final choisi = _typeChoisi(liste);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Espace.e20),
        Text(l.reservationTypeTable, style: texte(15, graisse: 700)),
        const SizedBox(height: Espace.e4),
        Text(l.reservationTypeTableAide, style: texte(13, couleur: Couleurs.gris)),
        const SizedBox(height: Espace.e12),
        for (final t in types) ...[_caseType(l, t, choisi: t.id == choisi?.id), const SizedBox(height: Espace.e8)],
      ],
    );
  }

  Widget _caseType(AppLocalizations l, TypeTable t, {required bool choisi}) {
    // Sans heure choisie, les places restantes ne veulent encore rien dire.
    final restantes = _heure == null ? null : t.placesRestantes;
    final complet = (restantes ?? t.places) < _personnes;
    final encre = complet ? Couleurs.gris : Couleurs.encre;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: choisi,
      enabled: !complet,
      child: Material(
        color: complet ? Couleurs.brume : (choisi ? Couleurs.indigoClair : Couleurs.blanc),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Rayons.bouton),
          side: BorderSide(color: choisi ? Couleurs.indigo : Couleurs.ligne, width: choisi ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Rayons.bouton),
          onTap: complet ? null : () => _changer(() => _typeId = t.id),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Espace.e12, horizontal: Espace.e14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.nom, style: texte(15, graisse: 600, couleur: encre)),
                      const SizedBox(height: 2),
                      Text(
                        restantes == null ? l.reservationTypeCapacite(t.places) : l.reservationTypePlaces(restantes),
                        style: texte(12, couleur: Couleurs.gris),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Espace.e12),
                Text(formaterXaf(context, t.prix), style: texte(15, graisse: 700, couleur: encre)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _creneauxWidget(AppLocalizations l, List<Creneau> liste) {
    if (liste.isEmpty) return Text(l.reservationAucunCreneau, style: texte(13, couleur: Couleurs.gris));
    final complets = liste.where((c) => _places(c) < _personnes).map((c) => c.heure).toList();
    // Les places restantes se lisent sur chaque type de table.
    final aide = complets.isEmpty ? '' : l.reservationComplet(complets.join(', '));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (_, c) {
            final largeur = (c.maxWidth - Espace.e8 * 3) / 4;
            return Wrap(
              spacing: Espace.e8,
              runSpacing: Espace.e8,
              children: [
                for (final cr in liste)
                  SizedBox(
                    width: largeur,
                    child: _caseHeure(l, cr, complet: complets.contains(cr.heure)),
                  ),
              ],
            );
          },
        ),
        if (aide.isNotEmpty) ...[
          const SizedBox(height: Espace.e12),
          Text(aide, style: texte(12, couleur: Couleurs.gris)),
        ],
      ],
    );
  }

  Widget _caseHeure(AppLocalizations l, Creneau c, {required bool complet}) {
    final choisi = c.heure == _heure;
    return Semantics(
      selected: choisi,
      enabled: !complet,
      button: true,
      child: Material(
        color: choisi ? Couleurs.indigo : (complet ? Couleurs.brume : Couleurs.blanc),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Rayons.champ),
          side: choisi || complet ? BorderSide.none : const BorderSide(color: Couleurs.ligne),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Rayons.champ),
          onTap: complet ? null : () => _changer(() => _heure = c.heure),
          child: SizedBox(
            height: 52,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  c.heure,
                  style: texte(
                    15,
                    graisse: 700,
                    couleur: choisi ? Couleurs.blanc : (complet ? const Color(0xFF9A9EB2) : Couleurs.encre),
                  ),
                ),
                if (c.fin != null)
                  Text(
                    l.reservationHeureFin(c.fin!),
                    style: texte(11, couleur: choisi ? texteSurIndigo : Couleurs.gris),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
