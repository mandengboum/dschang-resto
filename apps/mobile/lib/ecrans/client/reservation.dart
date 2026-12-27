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
  int _personnes = 2;
  final _note = TextEditingController();
  late final TextEditingController _nom;
  late final TextEditingController _tel;
  bool _tente = false;
  Future<List<Creneau>>? _creneaux;
  bool _enCours = false;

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
      if (h != null && !liste.any((c) => c.heure == h && c.placesRestantes >= _personnes)) {
        setState(() => _heure = null);
      }
    }, onError: (_) {});
  }

  void _changer(VoidCallback f, {bool recharger = false}) {
    setState(() {
      f();
      _cle = _uuid.v4();
      if (recharger) _charger();
    });
  }

  Future<void> _reserver(Restaurant r) async {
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
      final res = await ref
          .read(apiProvider)
          .reserver(
            ReservationSaisie(
              restaurantId: r.id,
              date: dateApi(_date),
              heure: _heure!,
              personnes: _personnes,
              clientNom: nom,
              clientTelephone: telephone,
              note: _note.text.trim().isEmpty ? null : _note.text.trim(),
            ),
            cleIdempotence: _cle,
          );
      if (!mounted) return;
      setState(() => _enCours = false);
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
      if (e is ErreurApi && e.code == 'CRENEAU_COMPLET') _changer(() => _heure = null, recharger: true);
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
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(Tailles.boutonPrincipal)),
                    onPressed: _heure == null || _enCours ? null : () => _reserver(r),
                    child: _enCours
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Couleurs.blanc),
                          )
                        : Text(
                            _heure == null
                                ? l.reservationChoisirHeure
                                : l.actionReserverPour(DateFormat('E d', l.localeName).format(_date), _heure!),
                          ),
                  ),
                  const SizedBox(height: Espace.e8),
                  Text(
                    l.reservationGratuit,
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

  Widget _creneauxWidget(AppLocalizations l, List<Creneau> liste) {
    if (liste.isEmpty) return Text(l.reservationAucunCreneau, style: texte(13, couleur: Couleurs.gris));
    final complets = liste.where((c) => c.placesRestantes < _personnes).map((c) => c.heure).toList();
    final choisi = liste.where((c) => c.heure == _heure).firstOrNull;
    final aide = [
      if (complets.isNotEmpty) l.reservationComplet(complets.join(', ')),
      if (choisi != null) l.reservationPlacesRestantes(choisi.placesRestantes, choisi.heure),
    ].join(' · ');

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
                    child: _caseHeure(cr, complet: complets.contains(cr.heure)),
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

  Widget _caseHeure(Creneau c, {required bool complet}) {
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
            height: 46,
            child: Center(
              child: Text(
                c.heure,
                style: texte(
                  15,
                  graisse: 700,
                  couleur: choisi ? Couleurs.blanc : (complet ? const Color(0xFF9A9EB2) : Couleurs.encre),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
