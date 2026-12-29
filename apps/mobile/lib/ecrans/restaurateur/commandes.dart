import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/avis.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../client/commun_client.dart' show libelleDe;
import '../../etat/donnees_client.dart' show categoriesProvider;
import '../../ui/adaptatif.dart';
import '../../ui/notifications.dart';
import '../pro/commun_pro.dart';
import '../pro/deblocage_code.dart';
import 'etat_restaurateur.dart';

/// Les trois files de l'écran 10.
enum FileCommandes { nouvelles, enCours, pretes }

FileCommandes? fileDe(StatutCommande s) => switch (s) {
  StatutCommande.recue => FileCommandes.nouvelles,
  StatutCommande.acceptee || StatutCommande.enPreparation => FileCommandes.enCours,
  StatutCommande.prete || StatutCommande.enRoute => FileCommandes.pretes,
  _ => null,
};

bool estAujourdhui(DateTime d, [DateTime? maintenant]) {
  final a = d.toLocal();
  final m = (maintenant ?? DateTime.now()).toLocal();
  return a.year == m.year && a.month == m.month && a.day == m.day;
}

/// 10 · Commandes en direct.
class EcranCommandesResto extends ConsumerStatefulWidget {
  const EcranCommandesResto({super.key});

  @override
  ConsumerState<EcranCommandesResto> createState() => _EtatCommandesResto();
}

class _EtatCommandesResto extends ConsumerState<EcranCommandesResto> {
  FileCommandes _file = FileCommandes.nouvelles;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final resto = ref.watch(monRestaurantProvider).value;
    final commandes = ref.watch(commandesRestoProvider);
    final aujourdhui = DateTime.now();
    final resaJour = ref
        .watch(reservationsAVenirProvider)
        .value
        ?.where((r) => r.date == aujourdhui.toIso8601String().substring(0, 10))
        .length;

    return Column(
      children: [
        EnTetePro(
          surtitre: l.restoEspace,
          intitule: resto?.nom ?? '',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (resto != null)
                Etiquette(
                  libelle: resto.ouvertMaintenant ? l.restaurantOuvert : l.restaurantFerme,
                  fond: resto.ouvertMaintenant ? Couleurs.feuilleClair : Couleurs.brume,
                  couleur: resto.ouvertMaintenant ? Couleurs.feuilleTexte : Couleurs.gris,
                ),
              if (!estLarge(context)) ...[
                const SizedBox(width: Espace.e8),
                const BoutonNotifications(espace: Role.restaurateur),
              ],
              const SizedBox(width: Espace.e8),
              BoutonIcone(
                icone: Icons.person_outline_rounded,
                libelle: l.ongletProfil,
                taille: 40,
                onPressed: () => context.push('/restaurateur/profil'),
              ),
            ],
          ),
        ),
        Expanded(
          child: asynchrone(context, commandes, () => ref.invalidate(commandesRestoProvider), (liste) {
            final duJour = liste.where(
              (c) =>
                  estAujourdhui(c.creeLe) &&
                  c.statut != StatutCommande.refusee &&
                  c.statut != StatutCommande.annulee &&
                  // Non remise : elle ne compte que si elle est payée.
                  (c.statut != StatutCommande.nonRemise || c.statutPaiement == StatutPaiementCommande.reussi),
            );
            final nombre = {for (final f in FileCommandes.values) f: liste.where((c) => fileDe(c.statut) == f).length};
            final visibles = liste.where((c) => fileDe(c.statut) == _file).toList();
            if (_file != FileCommandes.nouvelles) visibles.sort((a, b) => a.creeLe.compareTo(b.creeLe));
            return ListView(
              padding: const EdgeInsets.all(Espace.e16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TuileChiffre(valeur: '${duJour.length}', libelle: l.restoTuileCommandes),
                    ),
                    const SizedBox(width: Espace.e8),
                    Expanded(
                      child: TuileChiffre(
                        valeur: formaterXaf(context, duJour.fold(0, (s, c) => s + c.total)).replaceAll(' FCFA', ''),
                        libelle: l.restoTuileChiffre,
                      ),
                    ),
                    const SizedBox(width: Espace.e8),
                    Expanded(
                      child: TuileChiffre(valeur: '${resaJour ?? '–'}', libelle: l.restoTuileReservations),
                    ),
                  ],
                ),
                const SizedBox(height: Espace.e16),
                Wrap(
                  spacing: Espace.e8,
                  runSpacing: Espace.e8,
                  children: [
                    for (final f in FileCommandes.values)
                      Puce(
                        libelle: '${_libelleFile(l, f)} · ${nombre[f]}',
                        active: f == _file,
                        onTap: () => setState(() => _file = f),
                      ),
                  ],
                ),
                const SizedBox(height: Espace.e16),
                if (visibles.isEmpty)
                  VidePro(
                    icone: Icons.receipt_long_outlined,
                    titreVide: l.restoCommandesVide,
                    aide: l.restoCommandesVideAide,
                  )
                else
                  for (final c in visibles) CarteCommandeResto(commande: c),
              ],
            );
          }),
        ),
      ],
    );
  }

  String _libelleFile(AppLocalizations l, FileCommandes f) => switch (f) {
    FileCommandes.nouvelles => l.restoFileNouvelles,
    FileCommandes.enCours => l.restoFileEnCours,
    FileCommandes.pretes => l.restoFilePretes,
  };
}

class CarteCommandeResto extends ConsumerWidget {
  const CarteCommandeResto({super.key, required this.commande});
  final Commande commande;

  Future<void> _statut(BuildContext context, WidgetRef ref, StatutCommande s, {String? motif}) =>
      executer(context, () => ref.read(apiProvider).changerStatutCommande(commande.id, s, motif: motif));

  Future<void> _refuser(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final motif = await demanderMotif(
      context,
      intitule: l.restoRefuserTitre(commande.numero),
      rapides: [l.restoMotifRupture, l.restoMotifTropDeCommandes, l.restoMotifFermeture],
      avertissement:
          commande.modePaiement == ModePaiement.mobileMoney && commande.statutPaiement == StatutPaiementCommande.reussi
          ? l.restoRefusPayee(formaterXaf(context, commande.total))
          : null,
    );
    if (motif != null && context.mounted) await _statut(context, ref, StatutCommande.refusee, motif: motif);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = commande;
    final nouvelle = c.statut == StatutCommande.recue;
    final cat = ref.watch(categoriesProvider).value;
    final paiement = c.modePaiement == ModePaiement.especes
        ? l.restoPaiementEspeces
        : c.statutPaiement == StatutPaiementCommande.reussi
        ? l.restoPaiementMomoPaye
        : l.restoPaiementMomoAttente;
    final lieu = switch (c.mode) {
      ModeCommande.livraison => libelleDe(cat?.quartiers, c.livraison?.quartier ?? '', l.localeName),
      ModeCommande.emporter => l.modeEmporter,
      ModeCommande.surPlace => l.modeSurPlace,
    };

    return CartePro(
      miseEnAvant: nouvelle,
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(c.numero, style: texte(16, graisse: 700)),
              const SizedBox(width: Espace.e8),
              Etiquette(libelle: libelleMode(l, c.mode), fond: Couleurs.indigoClair, couleur: Couleurs.indigo),
              const SizedBox(width: Espace.e8),
              Expanded(
                child: Text(
                  ilYA(l, c.creeLe),
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: texte(13, graisse: 600, couleur: nouvelle ? Couleurs.pimentTexte : Couleurs.gris),
                ),
              ),
            ],
          ),
          const SizedBox(height: Espace.e8),
          Text(c.lignes.map((li) => '${li.quantite} × ${li.nom}').join(', '), style: texte(15)),
          const SizedBox(height: Espace.e8),
          Row(
            children: [
              Expanded(child: Meta([lieu, paiement])),
              Text(formaterXaf(context, c.total), style: texte(16, graisse: 700)),
            ],
          ),
          const SizedBox(height: Espace.e12),
          ..._actions(context, ref, l),
        ],
      ),
    );
  }

  List<Widget> _actions(BuildContext context, WidgetRef ref, AppLocalizations l) {
    final c = commande;
    switch (c.statut) {
      case StatutCommande.recue:
        return [
          PaireBoutons(
            secondaire: l.actionRefuser,
            onSecondaire: () => _refuser(context, ref),
            principal: l.actionAccepter,
            onPrincipal: () => _statut(context, ref, StatutCommande.acceptee),
          ),
        ];
      case StatutCommande.acceptee:
        return [
          PaireBoutons(
            principal: l.restoLancerPreparation,
            onPrincipal: () => _statut(context, ref, StatutCommande.enPreparation),
          ),
        ];
      case StatutCommande.enPreparation:
        return [
          PaireBoutons(
            principal: l.restoMarquerPrete,
            principalSafran: true,
            onPrincipal: () => _statut(context, ref, StatutCommande.prete),
          ),
        ];
      case StatutCommande.prete:
        return switch (c.mode) {
          ModeCommande.livraison => [_LivreurDeLaCommande(commande: c)],
          ModeCommande.emporter => [
            PaireBoutons(
              principal: l.restoRemiseClient,
              onPrincipal: () => _statut(context, ref, StatutCommande.servie),
            ),
          ],
          ModeCommande.surPlace => [
            PaireBoutons(principal: l.restoServie, onPrincipal: () => _statut(context, ref, StatutCommande.servie)),
          ],
        };
      case StatutCommande.enRoute:
        return [_LivreurDeLaCommande(commande: c), DeblocageCode(commandeId: c.id)];
      default:
        return const [];
    }
  }
}

/// Livreur d'une commande prête en livraison : attribué (avec son statut) ou bouton pour en choisir un.
class _LivreurDeLaCommande extends ConsumerWidget {
  const _LivreurDeLaCommande({required this.commande});
  final Commande commande;

  Future<void> _attribuer(BuildContext context, WidgetRef ref, Course course) async {
    final l = AppLocalizations.of(context);
    final livreurs = await ref.read(livreursRestoProvider.future);
    // Les étoiles aident à choisir ; sans elles, l'attribution reste possible.
    final moyennes = await ref
        .read(moyennesLivreursProvider(cleMoyennes(livreurs)).future)
        .catchError((_) => const <String, MoyenneLivreur>{});
    if (!context.mounted) return;
    final choix = await showModalBottomSheet<Livreur>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e8),
              child: Text(l.restoChoisirLivreur, style: titre(Typo.section)),
            ),
            if (livreurs.isEmpty)
              Padding(
                padding: const EdgeInsets.all(Espace.e16),
                child: Text(l.restoLivreursVide, style: texte(14, couleur: Couleurs.gris)),
              ),
            for (final lv in livreurs)
              ListTile(
                leading: Avatar(nom: lv.nom, taille: 40),
                title: Text(lv.nom, style: texte(15, graisse: 600)),
                subtitle: Text(lv.disponible ? l.proDisponible : l.proIndisponible),
                trailing: switch (moyennes[lv.id]) {
                  final m? => Note(valeur: m.noteMoyenne, avis: '${m.nombreNotes}'),
                  null => null,
                },
                enabled: lv.disponible,
                onTap: () => Navigator.of(c).pop(lv),
              ),
          ],
        ),
      ),
    );
    if (choix == null || !context.mounted) return;
    await executer(context, () async {
      await ref.read(apiProvider).attribuerCourse(course.id, choix.id);
      ref.invalidate(courseCommandeProvider(commande.id));
    }, succes: l.restoCourseProposee(choix.nom));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final course = ref.watch(courseCommandeProvider(commande.id));
    return course.when(
      loading: () => const SizedBox(height: 48, child: Center(child: LinearProgressIndicator())),
      error: (_, _) => const SizedBox.shrink(),
      data: (k) {
        if (k.livreurNom == null || k.statut == StatutCourse.aAttribuer) {
          return PaireBoutons(principal: l.restoAttribuerLivreur, onPrincipal: () => _attribuer(context, ref, k));
        }
        final p = k.probleme;
        final etat = switch (k.statut) {
          StatutCourse.recuperee when p?.statut == StatutProbleme.attente => l.restoCourseAttente(
            DateFormat.Hm(l.localeName).format(p!.echeance.toLocal()),
          ),
          StatutCourse.proposee => l.restoCourseEnAttente,
          StatutCourse.acceptee => l.restoCourseAcceptee,
          StatutCourse.recuperee => l.restoCourseEnRoute,
          StatutCourse.livree => l.proStatutLivree,
          StatutCourse.nonRemise => l.nonRemiseCourt,
          _ => l.proStatutAnnulee,
        };
        return Container(
          padding: const EdgeInsets.all(Espace.e12),
          decoration: BoxDecoration(color: Couleurs.indigoClair, borderRadius: BorderRadius.circular(Rayons.champ)),
          child: Row(
            children: [
              const Icon(Icons.two_wheeler_rounded, color: Couleurs.indigo, size: 20),
              const SizedBox(width: Espace.e8),
              Expanded(
                child: Text('${k.livreurNom} · $etat', style: texte(14, graisse: 600, couleur: Couleurs.indigo)),
              ),
            ],
          ),
        );
      },
    );
  }
}
