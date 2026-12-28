import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../auth/cadre_auth.dart' show MessageErreurFormulaire, normaliserTelephone;

const _uuid = Uuid();
const _pasSuivi = Duration(seconds: 2);

/// Fait payer une réservation par Mobile Money. Vrai si le paiement est reçu ; faux si le client
/// ferme la feuille avant : sa demande reste à payer dans l'onglet Réservations.
Future<bool> payerReservation(BuildContext context, Reservation reservation) async {
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  final paye = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FeuillePaiement(reservation: reservation),
  );
  return paye ?? false;
}

class _FeuillePaiement extends ConsumerStatefulWidget {
  const _FeuillePaiement({required this.reservation});
  final Reservation reservation;

  @override
  ConsumerState<_FeuillePaiement> createState() => _EtatFeuillePaiement();
}

class _EtatFeuillePaiement extends ConsumerState<_FeuillePaiement> {
  late final _tel = TextEditingController(
    text: (widget.reservation.clientTelephone ?? ref.read(sessionProvider).utilisateur?.telephone)?.replaceFirst(
      '+237',
      '',
    ),
  );
  Operateur _operateur = Operateur.mtn;
  String? _erreurTel;
  String? _erreur;

  /// Vrai du premier envoi jusqu'à la réponse de l'opérateur.
  bool _enCours = false;
  Timer? _suivi;

  /// Gardée pour renvoyer la même demande après une coupure ; renouvelée si le paiement change.
  String _cle = _uuid.v4();

  @override
  void dispose() {
    _suivi?.cancel();
    _tel.dispose();
    super.dispose();
  }

  Future<void> _payer() async {
    final l = AppLocalizations.of(context);
    final telephone = normaliserTelephone(_tel.text);
    if (telephone == null) return setState(() => _erreurTel = l.erreurTelephoneFormat);
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      final p = await ref
          .read(apiProvider)
          .initierPaiement(
            reservationId: widget.reservation.id,
            operateur: _operateur,
            telephone: telephone,
            cleIdempotence: _cle,
          );
      if (mounted) _suivre(p);
    } catch (e) {
      if (!mounted) return;
      if (e is ErreurApi && e.code == 'PAIEMENT_DEJA_REUSSI') return Navigator.of(context).pop(true);
      setState(() {
        _enCours = false;
        _erreur = messageErreur(l, e);
      });
    }
  }

  void _suivre(Paiement p) {
    switch (p.statut) {
      case StatutPaiement.reussi:
        Navigator.of(context).pop(true);
      case StatutPaiement.enAttente:
        _suivi = Timer(_pasSuivi, () => _relire(p));
      case StatutPaiement.echoue || StatutPaiement.rembourse:
        setState(() {
          _enCours = false;
          _erreur = AppLocalizations.of(context).erreurPaiementEchoue;
          _cle = _uuid.v4();
        });
    }
  }

  Future<void> _relire(Paiement p) async {
    Paiement suivant;
    try {
      suivant = await ref.read(apiProvider).lirePaiement(p.id);
    } catch (_) {
      // Coupure passagère : le paiement continue chez l'opérateur, on relit au prochain tour.
      suivant = p;
    }
    if (mounted) _suivre(suivant);
  }

  void _choisir(Operateur o) => setState(() {
    _operateur = o;
    _cle = _uuid.v4();
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = widget.reservation;
    final montant = formaterXaf(context, r.prix);
    final limite = r.payerAvant;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, MediaQuery.viewInsetsOf(context).bottom + Espace.e16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.reservationPayerTitre, style: titre(Typo.section)),
            const SizedBox(height: Espace.e4),
            Text(
              [if (r.restaurantNom != null) r.restaurantNom!, ?r.typeTable, montant].join(' · '),
              style: texte(15, graisse: 600),
            ),
            const SizedBox(height: Espace.e16),
            if (_enCours) ...[
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: Espace.e16),
              Text(l.reservationValiderTelephone, textAlign: TextAlign.center, style: texte(15, graisse: 600)),
              const SizedBox(height: Espace.e4),
              Text(
                l.reservationValiderTelephoneAide,
                textAlign: TextAlign.center,
                style: texte(13, couleur: Couleurs.gris),
              ),
            ] else ...[
              SegmentedButton<Operateur>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: Operateur.mtn, label: Text(l.paiementMtn)),
                  ButtonSegment(value: Operateur.orange, label: Text(l.paiementOrange)),
                ],
                selected: {_operateur},
                onSelectionChanged: (s) => _choisir(s.first),
              ),
              const SizedBox(height: Espace.e16),
              TextField(
                key: const ValueKey('numero-paiement'),
                controller: _tel,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +]'))],
                onChanged: (_) => setState(() {
                  _erreurTel = null;
                  _cle = _uuid.v4();
                }),
                decoration: InputDecoration(
                  labelText: l.paiementNumeroMomo,
                  prefixText: '+237 ',
                  hintText: '6XX XX XX XX',
                  errorText: _erreurTel,
                ),
              ),
              const SizedBox(height: Espace.e12),
              Text(l.reservationNonRemboursee, style: texte(13, couleur: Couleurs.gris)),
              if (limite != null) ...[
                const SizedBox(height: Espace.e4),
                Text(
                  l.reservationPayerAvant(DateFormat.Hm(l.localeName).format(limite.toLocal())),
                  style: texte(13, couleur: Couleurs.gris),
                ),
              ],
              const SizedBox(height: Espace.e16),
              if (_erreur != null) ...[MessageErreurFormulaire(_erreur!), const SizedBox(height: Espace.e16)],
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(Tailles.boutonPrincipal)),
                onPressed: _payer,
                child: Text(l.actionPayer(montant)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
