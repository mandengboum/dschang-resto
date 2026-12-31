import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/barre_espaces.dart';
import '../../ui/composants.dart';
import '../admin/tableau.dart';
import '../livreur/courses.dart';
import '../livreur/inscription_livreur.dart';
import '../restaurateur/etat_restaurateur.dart';
import '../restaurateur/inscription_restaurant.dart';
import 'commun_pro.dart';

/// Restaurateur : Commandes · Carte · Réservations · Livreurs · Stats.
class CoquilleRestaurateur extends ConsumerWidget {
  const CoquilleRestaurateur({super.key, required this.coquille});
  final StatefulNavigationShell coquille;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return AvecBarreEspaces(
      espace: Role.restaurateur,
      child: PorteRestaurateur(
        construire: (bandeau) => CoquillePro(
          coquille: coquille,
          bandeau: bandeau,
          onglets: [
            (icone: Icons.receipt_long_outlined, libelle: l.restoOngletCommandes),
            (icone: Icons.menu_book_outlined, libelle: l.restoOngletCarte),
            (icone: Icons.calendar_today_outlined, libelle: l.ongletReservations),
            (icone: Icons.two_wheeler_outlined, libelle: l.restoOngletLivreurs),
            (icone: Icons.bar_chart_rounded, libelle: l.restoOngletStats),
          ],
          onChoisir: (i) {
            if (i == 2) ref.invalidate(reservationsAVenirProvider);
            if (i == 3) ref.invalidate(livreursRestoProvider);
          },
        ),
      ),
    );
  }
}

/// Livreur : Courses · Historique · Profil.
class CoquilleLivreur extends ConsumerWidget {
  const CoquilleLivreur({super.key, required this.coquille});
  final StatefulNavigationShell coquille;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return AvecBarreEspaces(
      espace: Role.livreur,
      child: PorteLivreur(
        construire: (bandeau) => CoquillePro(
          coquille: coquille,
          bandeau: bandeau,
          onglets: [
            (icone: Icons.two_wheeler_outlined, libelle: l.livreurOngletCourses),
            (icone: Icons.history_rounded, libelle: l.livreurHistorique),
            (icone: Icons.person_outline_rounded, libelle: l.ongletProfil),
          ],
          onChoisir: (i) {
            if (i == 0) ref.invalidate(coursesActivesProvider);
          },
        ),
      ),
    );
  }
}

/// Administrateur : Tableau · Restaurants · Comptes · Rapports · Profil.
class CoquilleAdmin extends ConsumerWidget {
  const CoquilleAdmin({super.key, required this.coquille});
  final StatefulNavigationShell coquille;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return AvecBarreEspaces(
      espace: Role.admin,
      child: CoquillePro(
        coquille: coquille,
        onglets: [
          (icone: Icons.dashboard_outlined, libelle: l.adminOngletTableau),
          (icone: Icons.storefront_outlined, libelle: l.adminOngletRestaurants),
          (icone: Icons.group_outlined, libelle: l.adminOngletComptes),
          (icone: Icons.picture_as_pdf_outlined, libelle: l.adminOngletRapports),
          (icone: Icons.person_outline_rounded, libelle: l.ongletProfil),
        ],
        onChoisir: (i) {
          if (i == 0) ref.invalidate(statsGlobalesProvider);
          if (i == 1) ref.invalidate(restaurantsAdminProvider);
        },
      ),
    );
  }
}

/// Profil du restaurateur, ouvert depuis l'en-tête des commandes.
class EcranProfilSimple extends StatelessWidget {
  const EcranProfilSimple({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Couleurs.blanc,
    body: Column(
      children: [
        EnTeteSimple(intitule: AppLocalizations.of(context).ongletProfil),
        Expanded(
          child: ProfilPro(
            sansTitre: true,
            lignes: [
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Couleurs.ligne),
                  borderRadius: BorderRadius.circular(Rayons.carte),
                ),
                child: ListTile(
                  leading: const Icon(Icons.storefront_outlined, color: Couleurs.indigo),
                  title: Text(AppLocalizations.of(context).restoMonRestaurant),
                  subtitle: Text(AppLocalizations.of(context).restoMonRestaurantAide),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/restaurateur/mon-restaurant'),
                ),
              ),
              const SizedBox(height: Espace.e12),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Couleurs.ligne),
                  borderRadius: BorderRadius.circular(Rayons.carte),
                ),
                child: ListTile(
                  leading: const Icon(Icons.forum_outlined, color: Couleurs.indigo),
                  title: Text(AppLocalizations.of(context).avisTitre),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/restaurateur/avis'),
                ),
              ),
              const SizedBox(height: Espace.e24),
            ],
          ),
        ),
      ],
    ),
  );
}
