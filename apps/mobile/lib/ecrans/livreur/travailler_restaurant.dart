import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/squelettes.dart';
import '../pro/commun_pro.dart';
import 'courses.dart' show monProfilLivreurProvider;

/// Restaurants ouverts aux livreurs, avec l'état de ma demande pour chacun.
final restaurantsPourLivreurProvider = FutureProvider.autoDispose<List<RestaurantResume>>((ref) async {
  final page = await ref.watch(apiProvider).listerRestaurants(taillePage: 50);
  return page.elements;
});

final mesCollaborationsProvider = FutureProvider.autoDispose<List<Collaboration>>(
  (ref) => ref.watch(apiProvider).listerMesCollaborations(),
);

/// Un livreur indépendant demande à travailler avec un restaurant ; le restaurateur accepte ou
/// refuse depuis son onglet « Livreurs ».
class EcranTravaillerRestaurant extends ConsumerWidget {
  const EcranTravaillerRestaurant({super.key});

  Future<void> _demander(BuildContext context, WidgetRef ref, RestaurantResume r) async {
    final l = AppLocalizations.of(context);
    // null : annulé ; sinon le message (éventuellement vide).
    final texte = await showDialog<String>(
      context: context,
      builder: (_) => _DialogueDemande(nom: r.nom),
    );
    if (texte == null || !context.mounted) return;
    await executer(
      context,
      () => ref.read(apiProvider).demanderCollaboration(r.id, message: texte.isEmpty ? null : texte),
      succes: l.travaillerDemandeEnvoyee,
    );
    ref.invalidate(mesCollaborationsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final restos = ref.watch(restaurantsPourLivreurProvider);
    final collabs = ref.watch(mesCollaborationsProvider).value ?? const <Collaboration>[];
    final valide = ref.watch(monProfilLivreurProvider).value?.statut == StatutLivreur.valide;
    final parResto = {for (final c in collabs) c.restaurantId: c.statut};

    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        children: [
          EnTeteSimple(
            intitule: l.travaillerTitre,
            onRetour: () => context.canPop() ? context.pop() : context.go('/livreur/profil'),
          ),
          Expanded(
            child: restos.when(
              loading: () => const SqueletteListe(),
              error: (e, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(restaurantsPourLivreurProvider),
                  child: Text(l.actionReessayer),
                ),
              ),
              data: (liste) => ListView(
                padding: const EdgeInsets.all(Espace.e16),
                children: [
                  Text(
                    valide ? l.travaillerAide : l.travaillerAttenteValidation,
                    style: texte(14, couleur: Couleurs.gris),
                  ),
                  const SizedBox(height: Espace.e16),
                  for (final r in liste)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Espace.e12),
                      child: Row(
                        children: [
                          Visuel(url: r.photoUrl, largeur: 56, hauteur: 56, rayon: 12, graine: r.id),
                          const SizedBox(width: Espace.e12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.nom, style: texte(15, graisse: 600)),
                                Text(r.quartier, style: texte(13, couleur: Couleurs.gris)),
                              ],
                            ),
                          ),
                          switch (parResto[r.id]) {
                            null => FilledButton.tonal(
                              onPressed: valide ? () => _demander(context, ref, r) : null,
                              child: Text(l.travaillerActionDemander),
                            ),
                            final s => Puce(libelle: _libelleStatut(l, s)),
                          },
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DialogueDemande extends StatefulWidget {
  const _DialogueDemande({required this.nom});
  final String nom;

  @override
  State<_DialogueDemande> createState() => _EtatDialogueDemande();
}

class _EtatDialogueDemande extends State<_DialogueDemande> {
  final _message = TextEditingController();

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.travaillerDemandeTitre(widget.nom)),
      content: TextField(
        controller: _message,
        maxLength: 300,
        maxLines: 3,
        decoration: InputDecoration(labelText: l.travaillerMessageFacultatif),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.actionAnnuler)),
        FilledButton(
          onPressed: () => Navigator.pop(context, _message.text.trim()),
          child: Text(l.travaillerActionEnvoyer),
        ),
      ],
    );
  }
}

String _libelleStatut(AppLocalizations l, StatutCollaboration s) => switch (s) {
  StatutCollaboration.demandee => l.travaillerStatutDemandee,
  StatutCollaboration.acceptee => l.travaillerStatutAcceptee,
  StatutCollaboration.refusee => l.travaillerStatutRefusee,
  StatutCollaboration.terminee => l.travaillerStatutTerminee,
};
