import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../api/modeles.dart';
import '../ecrans/admin/tableau.dart' show restaurantsAdminProvider, statsGlobalesProvider;
import '../ecrans/client/onglets_a_venir.dart' show mesCommandesProvider, mesReservationsProvider;
import '../ecrans/livreur/courses.dart' show coursesActivesProvider;
import '../ecrans/restaurateur/etat_restaurateur.dart' show livreursRestoProvider, reservationsAVenirProvider;
import '../etat/fournisseurs.dart';
import '../etat/panier.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import 'composants.dart';
import 'logo.dart';
import 'mouvement.dart';
import 'notifications.dart';

/// Largeur à partir de laquelle l'app prend une mise en page de site web
/// (barre de navigation en haut, contenu centré) au lieu de la barre d'onglets du bas.
const largeurSiteWeb = 900.0;

/// Largeur maximale du contenu sur grand écran.
const largeurContenuMax = 1180.0;

bool estLarge(BuildContext context) => MediaQuery.sizeOf(context).width >= largeurSiteWeb;

/// Chemin d'accueil de chaque espace.
String accueilDuRole(Role r) => switch (r) {
  Role.client => '/client/accueil',
  Role.restaurateur => '/restaurateur/commandes',
  Role.livreur => '/livreur/courses',
  Role.admin => '/admin/tableau',
};

/// Chemin du profil de chaque espace.
String profilDuRole(Role r) => switch (r) {
  Role.client => '/client/profil',
  Role.restaurateur => '/restaurateur/profil',
  Role.livreur => '/livreur/profil',
  Role.admin => '/admin/profil',
};

String libelleRoleCourt(AppLocalizations l, Role r) => switch (r) {
  Role.client => l.roleClient,
  Role.restaurateur => l.roleRestaurateur,
  Role.livreur => l.roleLivreur,
  Role.admin => l.roleAdmin,
};

IconData iconeRole(Role r) => switch (r) {
  Role.client => Icons.restaurant_menu_rounded,
  Role.restaurateur => Icons.storefront_outlined,
  Role.livreur => Icons.two_wheeler_outlined,
  Role.admin => Icons.admin_panel_settings_outlined,
};

/// Onglet d'un espace : il sert à la barre du bas (mobile) comme à la barre du haut (web).
class OngletEspace {
  const OngletEspace({required this.icone, required this.libelle, required this.chemin});
  final IconData icone;
  final String libelle;
  final String chemin;
}

/// Liens de la barre du haut, dans l'ordre (sans le profil, qui a son menu à droite).
List<OngletEspace> liensEspace(Role r, AppLocalizations l) => switch (r) {
  Role.client => [
    OngletEspace(icone: Icons.home_outlined, libelle: l.ongletAccueil, chemin: '/client/accueil'),
    OngletEspace(icone: Icons.search_rounded, libelle: l.ongletRecherche, chemin: '/client/recherche'),
    OngletEspace(icone: Icons.shopping_bag_outlined, libelle: l.ongletCommandes, chemin: '/client/commandes'),
    OngletEspace(icone: Icons.calendar_today_outlined, libelle: l.ongletReservations, chemin: '/client/reservations'),
  ],
  Role.restaurateur => [
    OngletEspace(
      icone: Icons.receipt_long_outlined,
      libelle: l.restoOngletCommandes,
      chemin: '/restaurateur/commandes',
    ),
    OngletEspace(icone: Icons.menu_book_outlined, libelle: l.restoOngletCarte, chemin: '/restaurateur/carte'),
    OngletEspace(
      icone: Icons.calendar_today_outlined,
      libelle: l.ongletReservations,
      chemin: '/restaurateur/reservations',
    ),
    OngletEspace(icone: Icons.two_wheeler_outlined, libelle: l.restoOngletLivreurs, chemin: '/restaurateur/livreurs'),
    OngletEspace(icone: Icons.bar_chart_rounded, libelle: l.restoOngletStats, chemin: '/restaurateur/stats'),
  ],
  Role.livreur => [
    OngletEspace(icone: Icons.two_wheeler_outlined, libelle: l.livreurOngletCourses, chemin: '/livreur/courses'),
    OngletEspace(icone: Icons.history_rounded, libelle: l.livreurHistorique, chemin: '/livreur/historique'),
  ],
  Role.admin => [
    OngletEspace(icone: Icons.dashboard_outlined, libelle: l.adminOngletTableau, chemin: '/admin/tableau'),
    OngletEspace(icone: Icons.storefront_outlined, libelle: l.adminOngletRestaurants, chemin: '/admin/restaurants'),
    OngletEspace(icone: Icons.group_outlined, libelle: l.adminOngletComptes, chemin: '/admin/comptes'),
    OngletEspace(icone: Icons.receipt_long_outlined, libelle: l.ongletCommandes, chemin: '/admin/commandes'),
    OngletEspace(icone: Icons.picture_as_pdf_outlined, libelle: l.adminOngletRapports, chemin: '/admin/rapports'),
  ],
};

/// Listes relues à chaque ouverture de leur onglet (comme avec la barre du bas).
void relireOnglet(WidgetRef ref, String chemin) {
  switch (chemin) {
    case '/client/commandes':
      ref.invalidate(mesCommandesProvider);
    case '/client/reservations':
      ref.invalidate(mesReservationsProvider);
    case '/restaurateur/reservations':
      ref.invalidate(reservationsAVenirProvider);
    case '/restaurateur/livreurs':
      ref.invalidate(livreursRestoProvider);
    case '/livreur/courses':
      ref.invalidate(coursesActivesProvider);
    case '/admin/tableau':
      ref.invalidate(statsGlobalesProvider);
    case '/admin/restaurants':
      ref.invalidate(restaurantsAdminProvider);
  }
}

/// Bouton retour : page précédente s'il y en a une, sinon l'accueil de l'espace courant
/// (cas d'un lien ouvert directement ou d'une page rechargée dans le navigateur).
void retourOuAccueil(BuildContext context) {
  if (context.canPop()) {
    context.pop();
    return;
  }
  final chemin = GoRouterState.of(context).uri.path;
  context.go(accueilDuRole(espaceDuChemin(chemin) ?? Role.client));
}

/// Espace d'un chemin (`/livreur/...` → livreur), ou `null` hors des espaces.
Role? espaceDuChemin(String chemin) {
  for (final r in Role.values) {
    if (chemin == '/${r.valeur}' || chemin.startsWith('/${r.valeur}/')) return r;
  }
  return null;
}

/// Cadre commun des pages connectées. Sur téléphone il ne change rien ; sur grand écran il ajoute
/// une barre de navigation en haut et centre le contenu, comme un site web.
class CadreEspace extends StatelessWidget {
  const CadreEspace({super.key, required this.chemin, required this.child});
  final String chemin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final espace = espaceDuChemin(chemin);
    if (!estLarge(context) || espace == null) return child;
    // Côté client, chaque page occupe toute la largeur et centre elle-même son contenu.
    final pleineLargeur = espace == Role.client;
    return Scaffold(
      backgroundColor: pleineLargeur ? Couleurs.blanc : Couleurs.brume,
      body: Column(
        children: [
          BarreSiteWeb(espace: espace, chemin: chemin),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: pleineLargeur ? double.infinity : largeurContenuMax),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Couleurs.blanc,
                    border: pleineLargeur ? null : const Border.symmetric(vertical: BorderSide(color: Couleurs.ligne)),
                  ),
                  // Les écrans gardent leur propre Scaffold : MediaQuery sans marge haute pour éviter un double SafeArea.
                  child: MediaQuery.removePadding(context: context, removeTop: true, child: child),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Barre du haut sur grand écran : logo, liens de l'espace, panier (client), choix d'espace, langue, compte.
class BarreSiteWeb extends ConsumerWidget {
  const BarreSiteWeb({super.key, required this.espace, required this.chemin});
  final Role espace;
  final String chemin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final u = ref.watch(sessionProvider).utilisateur;
    final liens = liensEspace(espace, l);
    final articles = espace == Role.client ? ref.watch(panierProvider).nombre : 0;
    return Material(
      color: Couleurs.blanc,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Couleurs.ligne)),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 68,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: largeurContenuMax),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Espace.e24),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(Rayons.badge),
                        onTap: () => context.go(accueilDuRole(espace)),
                        child: const Padding(padding: EdgeInsets.all(4), child: LogoComplet(tailleIcone: 36)),
                      ),
                      const SizedBox(width: Espace.e32),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final o in liens)
                                _LienBarre(onglet: o, actif: chemin == o.chemin || chemin.startsWith('${o.chemin}/')),
                            ],
                          ),
                        ),
                      ),
                      if (espace == Role.client) ...[
                        Rebond(
                          valeur: articles,
                          child: Badge(
                            isLabelVisible: articles > 0,
                            label: Text('$articles'),
                            backgroundColor: Couleurs.piment,
                            child: BoutonIcone(
                              icone: Icons.shopping_basket_outlined,
                              libelle: l.panierTitre,
                              fond: Couleurs.brume,
                              onPressed: () => context.push('/client/panier'),
                            ),
                          ),
                        ),
                        const SizedBox(width: Espace.e12),
                      ],
                      BoutonNotifications(espace: espace, taille: 44, fond: Couleurs.brume),
                      const SizedBox(width: Espace.e12),
                      if (u != null && u.roles.length > 1) ...[
                        SelecteurEspace(actuel: espace, roles: u.roles),
                        const SizedBox(width: Espace.e12),
                      ],
                      const _BasculeLangueBarre(),
                      const SizedBox(width: Espace.e12),
                      _MenuCompte(espace: espace),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LienBarre extends ConsumerWidget {
  const _LienBarre({required this.onglet, required this.actif});
  final OngletEspace onglet;
  final bool actif;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.only(right: Espace.e4),
    child: Semantics(
      selected: actif,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Rayons.pilule),
        onTap: () {
          relireOnglet(ref, onglet.chemin);
          context.go(onglet.chemin);
        },
        child: AnimatedContainer(
          duration: duree(context, Mouvement.moyen),
          curve: Mouvement.courbe,
          padding: const EdgeInsets.symmetric(horizontal: Espace.e14, vertical: Espace.e8),
          decoration: BoxDecoration(
            color: actif ? Couleurs.indigoClair : Couleurs.indigoClair.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(Rayons.pilule),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(onglet.icone, size: 18, color: actif ? Couleurs.indigo : Couleurs.gris),
              const SizedBox(width: Espace.e8),
              Text(onglet.libelle, style: texte(14, graisse: 600, couleur: actif ? Couleurs.indigo : Couleurs.encre)),
            ],
          ),
        ),
      ),
    ),
  );
}

class _BasculeLangueBarre extends ConsumerWidget {
  const _BasculeLangueBarre();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(langueProvider).languageCode;
    return Tooltip(
      message: AppLocalizations.of(context).langue,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 40),
          padding: const EdgeInsets.symmetric(horizontal: Espace.e12),
        ),
        onPressed: () => ref.read(langueProvider.notifier).basculer(),
        child: Text(code.toUpperCase(), style: texte(13, graisse: 700, couleur: Couleurs.indigo)),
      ),
    );
  }
}

/// Menu déroulant « Espace : Client ▾ » pour un compte qui a plusieurs rôles.
class SelecteurEspace extends StatelessWidget {
  const SelecteurEspace({super.key, required this.actuel, required this.roles});
  final Role actuel;
  final List<Role> roles;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopupMenuButton<Role>(
      tooltip: l.espacesTitre,
      position: PopupMenuPosition.under,
      onSelected: (r) => context.go(accueilDuRole(r)),
      itemBuilder: (_) => [
        for (final r in Role.values.where(roles.contains))
          PopupMenuItem(
            value: r,
            child: Row(
              children: [
                Icon(iconeRole(r), size: 20, color: r == actuel ? Couleurs.indigo : Couleurs.gris),
                const SizedBox(width: Espace.e12),
                Text(
                  libelleRoleCourt(l, r),
                  style: texte(
                    14,
                    graisse: r == actuel ? 700 : 500,
                    couleur: r == actuel ? Couleurs.indigo : Couleurs.encre,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Espace.e12, vertical: Espace.e8),
        decoration: BoxDecoration(
          border: Border.all(color: Couleurs.ligne),
          borderRadius: BorderRadius.circular(Rayons.pilule),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(iconeRole(actuel), size: 18, color: Couleurs.indigo),
            const SizedBox(width: Espace.e8),
            Text(libelleRoleCourt(l, actuel), style: texte(13, graisse: 600)),
            const Icon(Icons.expand_more_rounded, size: 18, color: Couleurs.gris),
          ],
        ),
      ),
    );
  }
}

class _MenuCompte extends ConsumerWidget {
  const _MenuCompte({required this.espace});
  final Role espace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final u = ref.watch(sessionProvider).utilisateur;
    final initiale = (u?.nom.trim().isNotEmpty ?? false) ? u!.nom.trim()[0].toUpperCase() : '?';
    return PopupMenuButton<String>(
      tooltip: l.ongletProfil,
      position: PopupMenuPosition.under,
      onSelected: (v) {
        if (v == 'profil') context.go(profilDuRole(espace));
        if (v == 'sortir') ref.read(sessionProvider.notifier).deconnecter();
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(u?.nom ?? '', style: texte(14, graisse: 700)),
              if (u?.email != null || u?.telephone != null)
                Text(u!.email ?? u.telephone!, style: texte(12, couleur: Couleurs.gris)),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(value: 'profil', child: Text(l.ongletProfil)),
        PopupMenuItem(value: 'sortir', child: Text(l.actionSeDeconnecter)),
      ],
      child: CircleAvatar(
        radius: 19,
        backgroundColor: Couleurs.indigo,
        child: Text(initiale, style: texte(15, graisse: 700, couleur: Couleurs.blanc)),
      ),
    );
  }
}

/// Page centrée sur grand écran, pour que les formulaires et les listes restent faciles à lire.
/// Sur téléphone, ne change rien.
class ContenuCentre extends StatelessWidget {
  const ContenuCentre({super.key, required this.child, this.largeurMax = 760});
  final Widget child;
  final double largeurMax;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Couleurs.blanc,
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: estLarge(context) ? largeurMax : double.infinity),
        child: child,
      ),
    ),
  );
}

/// Grille de cartes qui s'adapte à la largeur : une colonne sur téléphone, plusieurs sur grand écran.
class GrilleAdaptative extends StatelessWidget {
  const GrilleAdaptative({
    super.key,
    required this.nombre,
    required this.construire,
    this.largeurMin = 320,
    this.espacement = Espace.e20,
  });
  final int nombre;
  final Widget Function(int index, double largeur) construire;
  final double largeurMin;
  final double espacement;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final colonnes = (c.maxWidth / largeurMin).floor().clamp(1, 4);
      final largeur = (c.maxWidth - espacement * (colonnes - 1)) / colonnes;
      return Wrap(
        spacing: espacement,
        runSpacing: espacement,
        children: [for (var i = 0; i < nombre; i++) SizedBox(width: largeur, child: construire(i, largeur))],
      );
    },
  );
}
