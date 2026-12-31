import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/avis.dart';
import '../../etat/estimation.dart';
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
                        valeur: formaterXaf(
                          context,
                          duJour.fold(0, (s, c) => s + c.total + c.reduction),
                        ).replaceAll(' FCFA', ''),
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

  /// Un seul choix accepte la commande : le temps de préparation donne l'heure annoncée au client.
  Future<void> _accepter(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final minutes = await choisirMinutes(
      context,
      intitule: l.restoTempsTitre,
      aide: commande.mode == ModeCommande.livraison ? l.restoTempsAide : null,
      choix: const [10, 20, 30, 45],
      libelle: l.restoTempsMinutes,
    );
    if (minutes == null || !context.mounted) return;
    await executer(
      context,
      () => ref
          .read(apiProvider)
          .changerStatutCommande(commande.id, StatutCommande.acceptee, preparationMinutes: minutes),
    );
  }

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
              // Le bon du client ne diminue pas ce que touche le restaurant.
              Text(formaterXaf(context, c.total + c.reduction), style: texte(16, graisse: 700)),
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
            onPrincipal: () => _accepter(context, ref),
          ),
        ];
      case StatutCommande.acceptee:
        return [
          _HeurePrevue(commande: c),
          PaireBoutons(
            principal: l.restoLancerPreparation,
            onPrincipal: () => _statut(context, ref, StatutCommande.enPreparation),
          ),
        ];
      case StatutCommande.enPreparation:
        return [
          _HeurePrevue(commande: c),
          // Le livreur peut être prévenu avant la fin de la cuisson : il arrive quand le plat est prêt.
          if (c.mode == ModeCommande.livraison) ...[
            _LivreurDeLaCommande(commande: c),
            const SizedBox(height: Espace.e8),
          ],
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

/// Feuille de choix d'une durée, en un seul geste.
Future<int?> choisirMinutes(
  BuildContext context, {
  required String intitule,
  required List<int> choix,
  required String Function(int) libelle,
  String? aide,
}) => showModalBottomSheet<int>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (c) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(intitule, style: titre(Typo.section)),
          if (aide != null) ...[
            const SizedBox(height: Espace.e4),
            Text(aide, style: texte(14, couleur: Couleurs.gris)),
          ],
          for (final m in choix) ...[
            const SizedBox(height: Espace.e8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(Tailles.zoneTactileMin, 52),
                foregroundColor: Couleurs.indigo,
                side: const BorderSide(color: Couleurs.indigo, width: 1.5),
              ),
              onPressed: () => Navigator.of(c).pop(m),
              child: Text(libelle(m)),
            ),
          ],
        ],
      ),
    ),
  ),
);

/// Heure annoncée pour le plat, et bouton pour prévenir le client qu'il faut plus de temps.
class _HeurePrevue extends ConsumerWidget {
  const _HeurePrevue({required this.commande});
  final Commande commande;

  Future<void> _ajouter(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final minutes = await choisirMinutes(
      context,
      intitule: l.restoAjouterTempsTitre,
      aide: l.restoAjouterTempsAide,
      choix: const [5, 10, 15, 20],
      libelle: l.restoTempsPlus,
    );
    if (minutes == null || !context.mounted) return;
    await executer(context, () => ref.read(apiProvider).ajouterTempsPreparation(commande.id, minutes));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final prete = commande.preteVers;
    // Commande acceptée avant les estimations : pas d'heure à tenir.
    if (prete == null) return const SizedBox.shrink();
    ref.watch(horlogeProvider);
    final retard = DateTime.now().isAfter(prete);
    final heure = DateFormat.Hm(l.localeName).format(prete.toLocal());
    return Row(
      children: [
        Icon(Icons.schedule_rounded, size: 18, color: retard ? Couleurs.pimentTexte : Couleurs.gris),
        const SizedBox(width: Espace.e8),
        Expanded(
          child: Text(
            retard ? l.restoPretEnRetard(heure) : l.restoPretPour(heure),
            style: texte(14, graisse: 600, couleur: retard ? Couleurs.pimentTexte : Couleurs.encre),
          ),
        ),
        TextButton(onPressed: () => _ajouter(context, ref), child: Text(l.restoAjouterTemps)),
      ],
    );
  }
}

/// Livreur d'une commande en livraison, en préparation ou prête : attribué (avec son statut) ou bouton pour en choisir un.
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.restoChoisirLivreur, style: titre(Typo.section)),
                  Text(
                    l.restoCourseGain(formaterXaf(context, course.fraisLivraison ?? 0)),
                    style: texte(13, couleur: Couleurs.gris),
                  ),
                ],
              ),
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
          if (commande.statut != StatutCommande.enPreparation) {
            return PaireBoutons(principal: l.restoAttribuerLivreur, onPrincipal: () => _attribuer(context, ref, k));
          }
          ref.watch(horlogeProvider);
          final prete = commande.preteVers;
          final bientot = prete != null && prete.difference(DateTime.now()).inMinutes <= 10;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (bientot) ...[
                Text(l.restoMomentLivreur, style: texte(13, couleur: Couleurs.gris)),
                const SizedBox(height: Espace.e8),
              ],
              // Secondaire : le bouton principal reste « Marquer prête ».
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(Tailles.zoneTactileMin, 48),
                  foregroundColor: Couleurs.indigo,
                  side: const BorderSide(color: Couleurs.indigo, width: 1.5),
                ),
                onPressed: () => _attribuer(context, ref, k),
                child: Text(l.restoAttribuerLivreur),
              ),
            ],
          );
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
        final ligne = Container(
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
        final remise = _remise(context, ref, l, k);
        if (remise.isEmpty) return ligne;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ligne,
            const SizedBox(height: Espace.e8),
            ...remise,
          ],
        );
      },
    );
  }

  /// Double confirmation : le restaurant dit « remis », le livreur dit « récupéré ».
  List<Widget> _remise(BuildContext context, WidgetRef ref, AppLocalizations l, Course k) {
    Widget info(String t) => Text(t, style: texte(13, graisse: 600, couleur: Couleurs.gris));
    Future<void> confirmer() => executer(context, () async {
      await ref.read(apiProvider).confirmerRemiseLivreur(k.id);
      ref.invalidate(courseCommandeProvider(commande.id));
    });
    final remis = k.platRemisLe;
    final pret = k.platPret ?? commande.statut != StatutCommande.enPreparation;
    return switch (k.statut) {
      StatutCourse.acceptee when remis != null => [
        info(l.restoPlatRemisAttente(DateFormat.Hm(l.localeName).format(remis.toLocal()))),
      ],
      StatutCourse.acceptee when pret => [PaireBoutons(principal: l.restoPlatRemis, onPrincipal: confirmer)],
      StatutCourse.recuperee when remis != null => [info(l.restoPlatRemisConfirme)],
      // `platPret` absent : course d'avant la double confirmation, rien à demander.
      StatutCourse.recuperee when k.platPret != null => [
        info(l.restoPlatRemisOubli),
        const SizedBox(height: Espace.e8),
        PaireBoutons(principal: l.restoPlatRemis, onPrincipal: confirmer),
      ],
      _ => const [],
    };
  }
}
