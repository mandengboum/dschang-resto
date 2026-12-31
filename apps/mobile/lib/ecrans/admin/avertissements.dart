import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles_retard.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../livreur/ponctualite.dart' show aspectAvertissement, libelleExcuse;
import '../pro/commun_pro.dart';

/// `true` : seulement les raisons qui attendent une réponse.
final avertissementsAdminProvider = FutureProvider.autoDispose.family<List<Avertissement>, bool>(
  (ref, contestes) => ref.watch(apiProvider).listerAvertissementsAdmin(contestes: contestes),
);

/// Avertissements des livreurs pour grand retard : l'admin accepte ou refuse leurs raisons.
class EcranAvertissementsAdmin extends ConsumerStatefulWidget {
  const EcranAvertissementsAdmin({super.key});

  @override
  ConsumerState<EcranAvertissementsAdmin> createState() => _EtatAvertissements();
}

class _EtatAvertissements extends ConsumerState<EcranAvertissementsAdmin> {
  bool _contestes = true;

  Future<void> _trancher(Avertissement a, bool annuler) async {
    final l = AppLocalizations.of(context);
    await executer(context, () async {
      await ref.read(apiProvider).trancherAvertissement(a.id, annuler: annuler);
      ref.invalidate(avertissementsAdminProvider);
    }, succes: l.adminDecisionEnregistree);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EnTeteSimple(intitule: l.adminAvertissements),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
            child: Wrap(
              spacing: Espace.e8,
              children: [
                for (final (v, libelle) in [(true, l.adminAvertissementsAExaminer), (false, l.adminAvertissementsTous)])
                  Puce(libelle: libelle, active: v == _contestes, onTap: () => setState(() => _contestes = v)),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(avertissementsAdminProvider(_contestes).future),
              child: asynchrone(
                context,
                ref.watch(avertissementsAdminProvider(_contestes)),
                () => ref.invalidate(avertissementsAdminProvider(_contestes)),
                (liste) => ListView(
                  padding: const EdgeInsets.all(Espace.e16),
                  children: [
                    if (liste.isEmpty)
                      VidePro(
                        icone: Icons.timer_outlined,
                        titreVide: l.adminAvertissementsVide,
                        aide: l.adminAvertissementsVideAide,
                      ),
                    for (final a in liste) _carte(l, a),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _carte(AppLocalizations l, Avertissement a) {
    final (libelle, fond, encre) = aspectAvertissement(l, a.statut);
    final conteste = a.statut == StatutAvertissement.conteste;
    return CartePro(
      miseEnAvant: conteste,
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(a.livreurNom ?? '', style: texte(16, graisse: 700))),
              Etiquette(libelle: libelle, fond: fond, couleur: encre),
            ],
          ),
          Text(
            '${l.avertissementRetard(a.minutes)} · ${DateFormat('d MMM · HH:mm', l.localeName).format(a.creeLe.toLocal())}',
            style: texte(13, couleur: Couleurs.gris),
          ),
          if (a.motif != null) ...[
            const SizedBox(height: Espace.e8),
            Text(libelleExcuse(l, a.motif!), style: texte(15, graisse: 600)),
            if (a.description != null) Text('« ${a.description} »', style: texte(14)),
          ],
          if (conteste) ...[
            const SizedBox(height: Espace.e12),
            PaireBoutons(
              secondaire: l.adminAvertissementMaintenir,
              onSecondaire: () => _trancher(a, false),
              principal: l.adminAvertissementAnnuler,
              onPrincipal: () => _trancher(a, true),
            ),
          ],
        ],
      ),
    );
  }
}
