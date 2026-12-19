import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../pro/commun_pro.dart';
import 'etat_restaurateur.dart';

/// 12 · Livreurs du restaurant et demandes de collaboration.
class EcranLivreursResto extends ConsumerWidget {
  const EcranLivreursResto({super.key});

  Future<void> _decider(BuildContext context, WidgetRef ref, Collaboration c, StatutCollaboration s) =>
      executer(context, () async {
        await ref.read(apiProvider).changerStatutCollaboration(c.id, s);
        ref.invalidate(collaborationsRestoProvider);
        ref.invalidate(livreursRestoProvider);
      });

  Future<void> _ajouter(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final r = await ref.read(monRestaurantProvider.future);
    if (!context.mounted) return;
    final nom = TextEditingController();
    final tel = TextEditingController(text: '+237');
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, MediaQuery.viewInsetsOf(c).bottom + Espace.e16),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.restoAjouterLivreur, style: titre(Typo.section)),
              const SizedBox(height: Espace.e4),
              Text(l.restoAjouterLivreurAide, style: texte(13, couleur: Couleurs.gris)),
              const SizedBox(height: Espace.e16),
              TextField(
                controller: nom,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: l.restoChampNomLivreur),
              ),
              const SizedBox(height: Espace.e12),
              TextField(
                controller: tel,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: l.profilTelephone),
              ),
              const SizedBox(height: Espace.e16),
              ElevatedButton(onPressed: () => Navigator.of(c).pop(true), child: Text(l.restoAjouterLivreur)),
            ],
          ),
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await executer(context, () async {
        await ref.read(apiProvider).ajouterLivreurRestaurant(r.id, nom: nom.text.trim(), telephone: tel.text.trim());
        ref.invalidate(livreursRestoProvider);
      });
    }
    nom.dispose();
    tel.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final livreurs = ref.watch(livreursRestoProvider);
    final demandes = ref.watch(collaborationsRestoProvider).value ?? const <Collaboration>[];
    return Column(
      children: [
        TitreEcranPro(
          intitule: l.restoLivreursTitre,
          action: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(44, 44),
              side: const BorderSide(color: Couleurs.indigo, width: 1.5),
            ),
            onPressed: () => _ajouter(context, ref),
            icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
            label: Text(l.actionAjouter),
          ),
        ),
        Expanded(
          child: asynchrone(context, livreurs, () => ref.invalidate(livreursRestoProvider), (ls) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e24),
              children: [
                if (demandes.isNotEmpty) ...[
                  titreSection(l.restoDemandesCollaboration),
                  for (final c in demandes)
                    CartePro(
                      miseEnAvant: true,
                      enfant: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Avatar(nom: c.livreurNom ?? '?'),
                              const SizedBox(width: Espace.e12),
                              Expanded(child: Text(c.livreurNom ?? '', style: texte(16, graisse: 700))),
                            ],
                          ),
                          if (c.message != null) ...[
                            const SizedBox(height: Espace.e8),
                            Text('« ${c.message} »', style: texte(14, couleur: Couleurs.gris)),
                          ],
                          const SizedBox(height: Espace.e12),
                          PaireBoutons(
                            secondaire: l.actionRefuser,
                            onSecondaire: () => _decider(context, ref, c, StatutCollaboration.refusee),
                            principal: l.actionAccepter,
                            onPrincipal: () => _decider(context, ref, c, StatutCollaboration.acceptee),
                          ),
                        ],
                      ),
                    ),
                ],
                titreSection(l.restoMesLivreurs),
                if (ls.isEmpty)
                  VidePro(
                    icone: Icons.two_wheeler_outlined,
                    titreVide: l.restoLivreursVide,
                    aide: l.restoLivreursVideAide,
                  )
                else
                  for (final lv in ls) LigneLivreur(livreur: lv),
              ],
            );
          }),
        ),
      ],
    );
  }
}

/// Ligne d'un livreur : initiales, nom, téléphone, type et disponibilité.
class LigneLivreur extends StatelessWidget {
  const LigneLivreur({super.key, required this.livreur, this.fin});
  final Livreur livreur;
  final Widget? fin;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lv = livreur;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Espace.e12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Couleurs.ligne)),
      ),
      child: Row(
        children: [
          Avatar(nom: lv.nom),
          const SizedBox(width: Espace.e12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(lv.nom, style: texte(15, graisse: 700)),
                Meta([
                  ?lv.telephone,
                  lv.type == TypeLivreur.independant ? l.proLivreurIndependant : l.proLivreurRestaurant,
                  if (lv.moyen != null) libelleMoyen(l, lv.moyen!),
                ]),
              ],
            ),
          ),
          fin ??
              Etiquette(
                libelle: lv.disponible ? l.proDisponible : l.proIndisponible,
                fond: lv.disponible ? Couleurs.feuilleClair : Couleurs.brume,
                couleur: lv.disponible ? Couleurs.feuilleTexte : Couleurs.gris,
              ),
        ],
      ),
    );
  }
}

String libelleMoyen(AppLocalizations l, String moyen) => switch (moyen) {
  'moto' => l.proMoyenMoto,
  'velo' => l.proMoyenVelo,
  'voiture' => l.proMoyenVoiture,
  'pied' => l.proMoyenPied,
  _ => moyen,
};
