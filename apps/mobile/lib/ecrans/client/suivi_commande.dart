import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/donnees_client.dart';
import '../../etat/estimation.dart';
import '../../etat/fournisseurs.dart';
import '../../etat/localisation.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/carte.dart';
import '../../ui/composants.dart';
import '../../ui/squelettes.dart';
import '../avis/avis_restaurant.dart';
import 'bons.dart';
import 'reclamation.dart';

/// Commande suivie en temps réel : état initial lu par `lireCommande`, puis chaque
/// mise à jour du flux SSE `/commandes/{id}/flux` (la reconnexion est gérée par l'API).
final suiviCommandeProvider = StreamProvider.autoDispose.family<Commande, String>((ref, id) async* {
  final api = ref.watch(apiProvider);
  yield await api.lireCommande(id);
  yield* api.suivreCommande(id);
});

/// Étapes affichées selon le mode de commande.
List<StatutCommande> etapesSuivi(ModeCommande m) => switch (m) {
  ModeCommande.livraison => const [
    StatutCommande.recue,
    StatutCommande.enPreparation,
    StatutCommande.prete,
    StatutCommande.enRoute,
    StatutCommande.livree,
  ],
  ModeCommande.emporter => const [
    StatutCommande.recue,
    StatutCommande.enPreparation,
    StatutCommande.prete,
    StatutCommande.servie,
  ],
  ModeCommande.surPlace => const [
    StatutCommande.recue,
    StatutCommande.enPreparation,
    StatutCommande.prete,
    StatutCommande.servie,
  ],
};

/// Index de l'étape atteinte (`acceptee` reste sur la première étape).
int indexEtape(Commande c) {
  final e = etapesSuivi(c.mode);
  final s = c.statut == StatutCommande.acceptee ? StatutCommande.recue : c.statut;
  final i = e.indexOf(s);
  return i < 0 ? 0 : i;
}

/// Vrai quand un livreur peut être en course : la position est alors relue régulièrement.
bool suitLivreur(Commande c) =>
    c.mode == ModeCommande.livraison && !c.statut.estFinal && c.statut != StatutCommande.recue;

/// 05 · Suivi de commande.
class EcranSuiviCommande extends ConsumerWidget {
  const EcranSuiviCommande({super.key, required this.commandeId});
  final String commandeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final suivi = ref.watch(suiviCommandeProvider(commandeId));
    final haut = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: const Color(0xFFEEF0F5),
      body: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 460,
            child: _CarteSuivi(
              commande: suivi.value,
              // Le bouton retour en haut, la feuille en bas (elle commence à 404).
              marges: EdgeInsets.only(top: haut + 40, bottom: 56),
            ),
          ),
          Positioned(
            left: Espace.e16,
            top: haut + Espace.e8,
            child: BoutonIcone(
              icone: Icons.arrow_back_ios_new_rounded,
              libelle: l.actionRetour,
              onPressed: () => context.canPop() ? context.pop() : context.go('/client/accueil'),
            ),
          ),
          Positioned.fill(
            top: 404,
            child: Container(
              decoration: const BoxDecoration(
                color: Couleurs.blanc,
                borderRadius: BorderRadius.vertical(top: Radius.circular(Rayons.feuille)),
              ),
              child: switch (suivi) {
                AsyncData(:final value) => _Feuille(commande: value),
                AsyncError(:final error) => BlocErreur(
                  message: messageErreur(l, error),
                  onReessayer: () => ref.invalidate(suiviCommandeProvider(commandeId)),
                ),
                _ => const SqueletteListe(nombre: 3, hauteur: 64),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Feuille extends ConsumerWidget {
  const _Feuille({required this.commande});
  final Commande commande;

  String _titre(AppLocalizations l, Commande c) => switch (c.statut) {
    StatutCommande.recue => l.suiviRecue,
    StatutCommande.acceptee => l.suiviAcceptee,
    StatutCommande.enPreparation => l.suiviEnPreparation,
    StatutCommande.prete => c.mode == ModeCommande.livraison ? l.suiviPreteLivraison : l.suiviPreteRetrait,
    StatutCommande.enRoute => l.suiviEnRoute,
    StatutCommande.livree => l.suiviLivree,
    StatutCommande.servie => c.mode == ModeCommande.emporter ? l.suiviRecuperee : l.suiviServie,
    StatutCommande.refusee => l.suiviRefusee,
    StatutCommande.annulee => l.suiviAnnulee,
    StatutCommande.nonRemise => l.suiviNonRemise,
  };

  String _etiquette(AppLocalizations l, StatutCommande s, ModeCommande m) => switch (s) {
    StatutCommande.recue => l.etapeRecue,
    StatutCommande.enPreparation => l.etapePreparee,
    StatutCommande.prete => l.etapePrete,
    StatutCommande.enRoute => l.etapeEnRoute,
    StatutCommande.livree => l.etapeLivree,
    StatutCommande.servie => m == ModeCommande.emporter ? l.etapeRecuperee : l.etapeServie,
    _ => '',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = commande;
    final resto = ref.watch(restaurantProvider(c.restaurantId)).value;
    final echec = c.statut == StatutCommande.refusee || c.statut == StatutCommande.annulee;
    final etapes = etapesSuivi(c.mode);
    final actuelle = indexEtape(c);
    ref.watch(horlogeProvider);
    final maintenant = DateTime.now();
    final attente = estimer(
      c,
      delaiPreparation: resto?.services.delaiPreparationMinutes ?? 20,
      maintenant: maintenant,
      restaurant: resto?.position,
      course: suitLivreur(c) ? ref.watch(courseSuivieProvider(c.id)).value : null,
    );
    String heure(int minutes) => DateFormat.Hm(l.localeName).format(maintenant.add(Duration(minutes: minutes)));
    final enRetard =
        attente != null &&
        c.promiseLe != null &&
        maintenant.add(Duration(minutes: attente.max)).difference(c.promiseLe!).inMinutes > 5;
    // Le restaurant n'a pas commencé longtemps après l'heure annoncée : le client peut renoncer.
    final annulableEnRetard =
        c.statut == StatutCommande.acceptee && c.annulableLe != null && !maintenant.isBefore(c.annulableLe!);
    final motif = c.historique.isEmpty ? null : c.historique.last.motif;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        Espace.e16,
        Espace.e12,
        Espace.e16,
        Espace.e24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: const Color(0xFFD3D6E0), borderRadius: BorderRadius.circular(2)),
          ),
        ),
        const SizedBox(height: Espace.e16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attente != null
                        ? (c.mode == ModeCommande.livraison ? l.suiviArriveeEntre : l.suiviPreteEntre)(
                            heure(attente.min),
                            heure(attente.max),
                          )
                        : l.suiviNumero(c.numero),
                    style: texte(13, graisse: 600, couleur: Couleurs.gris),
                  ),
                  const SizedBox(height: 2),
                  Text(_titre(l, c), style: titre(Typo.titreEcran, espacement: -0.5)),
                ],
              ),
            ),
            if (attente != null)
              Container(
                padding: const EdgeInsets.symmetric(vertical: Espace.e8, horizontal: Espace.e12),
                decoration: BoxDecoration(color: Couleurs.indigo, borderRadius: BorderRadius.circular(Rayons.champ)),
                child: Column(
                  children: [
                    Text(l.suiviFourchette(attente.min, attente.max), style: titre(20, couleur: Couleurs.blanc)),
                    Text(l.suiviMin, style: texte(11, graisse: 500, couleur: texteSurIndigo)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: Espace.e16),
        if (c.statut == StatutCommande.nonRemise)
          ExplicationNonRemise(commandeId: c.id)
        else if (echec)
          Container(
            padding: const EdgeInsets.all(Espace.e14),
            decoration: BoxDecoration(color: Couleurs.pimentClair, borderRadius: BorderRadius.circular(Rayons.bouton)),
            child: Text(
              motif == null ? l.suiviEchecAide : l.suiviMotif(motif),
              style: texte(14, graisse: 500, couleur: Couleurs.pimentTexte),
            ),
          )
        else ...[
          Row(
            children: [
              for (var i = 0; i < etapes.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i <= actuelle ? Couleurs.indigo : Couleurs.ligne,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: Espace.e8),
          Row(
            children: [
              for (var i = 0; i < etapes.length; i++)
                Expanded(
                  child: Text(
                    _etiquette(l, etapes[i], c.mode),
                    textAlign: TextAlign.center,
                    style: texte(
                      11,
                      graisse: i == actuelle ? 700 : 500,
                      couleur: i == actuelle ? Couleurs.indigo : Couleurs.gris,
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (enRetard)
          Container(
            key: const Key('suivi-retard'),
            margin: const EdgeInsets.only(top: Espace.e16),
            padding: const EdgeInsets.symmetric(vertical: Espace.e14, horizontal: Espace.e16),
            decoration: BoxDecoration(color: Couleurs.safranClair, borderRadius: BorderRadius.circular(Rayons.bouton)),
            child: Text(
              annulableEnRetard ? l.suiviAnnulerRetardAide : l.suiviRetard(heure(attente.max)),
              style: texte(13, graisse: 600, couleur: const Color(0xFF6B4E00)),
            ),
          ),
        if (c.statut == StatutCommande.livree) EncartBon(commandeId: c.id),
        if (c.statut == StatutCommande.enRoute) AlerteLivreurAttend(commandeId: c.id),
        if (suitLivreur(c)) ...[_CodeRemise(commande: c), _LigneLivreur(commande: c)],
        // Non remise et rien d'encaissé : il n'y a plus rien à payer.
        if (c.statut != StatutCommande.nonRemise || c.statutPaiement != StatutPaiementCommande.aEncaisser) ...[
          const SizedBox(height: Espace.e16),
          _EncartPaiement(commande: c),
        ],
        if (const {StatutCommande.livree, StatutCommande.servie}.contains(c.statut)) BlocAvisCommande(commande: c),
        if (c.mode == ModeCommande.livraison &&
            const {StatutCommande.enRoute, StatutCommande.livree, StatutCommande.nonRemise}.contains(c.statut))
          BlocReclamation(commande: c),
        if (c.statut == StatutCommande.recue || annulableEnRetard) _BoutonAnnuler(commande: c),
        const SizedBox(height: Espace.e16),
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Couleurs.indigoClair, shape: BoxShape.circle),
              child: const Icon(Icons.storefront_outlined, color: Couleurs.indigo),
            ),
            const SizedBox(width: Espace.e12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.restaurantNom ?? '', style: texte(16, graisse: 700)),
                  const SizedBox(height: 2),
                  Text(
                    '${l.suiviNumero(c.numero)} · ${l.suiviArticles(c.lignes.fold(0, (s, li) => s + li.quantite))} · ${formaterXaf(context, c.total)}',
                    style: texte(13, couleur: Couleurs.gris),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Annulation gratuite : avant l'acceptation, ou quand le restaurant tarde trop à commencer.
class _BoutonAnnuler extends ConsumerWidget {
  const _BoutonAnnuler({required this.commande});
  final Commande commande;

  Future<void> _annuler(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final messager = ScaffoldMessenger.of(context);
    final api = ref.read(apiProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.suiviAnnulerTitre),
        content: Text(commande.statut == StatutCommande.recue ? l.suiviAnnulerTexte : l.suiviAnnulerRetardTexte),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(l.suiviGarder)),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(l.suiviAnnuler)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      // Le nouveau statut arrive par le flux de suivi.
      await api.changerStatutCommande(commande.id, StatutCommande.annulee, motif: l.suiviAnnuleeMotif);
    } catch (e) {
      messager
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(messageErreur(l, e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: TextButton(
      style: TextButton.styleFrom(foregroundColor: Couleurs.pimentTexte),
      onPressed: () => _annuler(context, ref),
      child: Text(AppLocalizations.of(context).suiviAnnuler),
    ),
  );
}

class _EncartPaiement extends StatelessWidget {
  const _EncartPaiement({required this.commande});
  final Commande commande;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final close = commande.statut == StatutCommande.refusee || commande.statut == StatutCommande.annulee;
    final (texteEncart, fond, couleur) = switch (commande.statutPaiement) {
      StatutPaiementCommande.reussi when close => (
        l.suiviRemboursementEnCours(formaterXaf(context, commande.total)),
        Couleurs.safranClair,
        const Color(0xFF6B4E00),
      ),
      StatutPaiementCommande.reussi => (
        commande.modePaiement == ModePaiement.especes ? l.suiviPaiementEspecesRecu : l.suiviPaiementReussi,
        Couleurs.feuilleClair,
        Couleurs.feuilleTexte,
      ),
      StatutPaiementCommande.enAttente => (l.suiviPaiementEnAttente, Couleurs.safranClair, const Color(0xFF6B4E00)),
      StatutPaiementCommande.echoue => (l.erreurPaiementEchoue, Couleurs.pimentClair, Couleurs.pimentTexte),
      StatutPaiementCommande.rembourse => (l.suiviPaiementRembourse, Couleurs.brume, Couleurs.gris),
      _ => (
        l.suiviPaiementEspeces(formaterXaf(context, commande.total)),
        Couleurs.safranClair,
        const Color(0xFF6B4E00),
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Espace.e14, horizontal: Espace.e16),
      decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(Rayons.bouton)),
      child: Text(texteEncart, style: texte(13, graisse: 600, couleur: couleur)),
    );
  }
}

/// Carte du suivi : restaurant, adresse du client et, pendant la course, livreur.
class _CarteSuivi extends ConsumerWidget {
  const _CarteSuivi({required this.commande, required this.marges});
  final Commande? commande;
  final EdgeInsets marges;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = commande;
    if (c == null) return CarteOsm(marges: marges);
    final resto = ref.watch(restaurantProvider(c.restaurantId)).value?.position;
    final client = c.mode == ModeCommande.livraison ? c.livraison?.position : null;
    final livreur = suitLivreur(c) ? ref.watch(courseSuivieProvider(c.id)).value?.positionLivreur : null;
    // Avant la récupération, le livreur va au restaurant ; ensuite, chez le client.
    final trajet = c.statut == StatutCommande.enRoute ? [livreur ?? resto, client] : [resto, client];
    return CarteOsm(
      marges: marges,
      reperes: [
        if (resto != null) repereRestaurant(resto, c.restaurantNom ?? ''),
        if (client != null) repereAdresse(client, l.repereVous),
        if (livreur != null) repereLivreur(l, livreur),
      ],
      trajet: trajet.contains(null) ? const [] : trajet.nonNulls.toList(),
    );
  }
}

/// Code à 4 chiffres que le client donne au livreur, qui en a besoin pour confirmer la remise.
/// Seul le client le reçoit du serveur, et seulement tant que la course n'est pas terminée.
class _CodeRemise extends ConsumerWidget {
  const _CodeRemise({required this.commande});
  final Commande commande;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final code = ref.watch(courseSuivieProvider(commande.id)).value?.codeRemise;
    // Avant le départ du livreur, un code pas encore reçu ne gêne personne.
    if (code == null && commande.statut != StatutCommande.enRoute) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: Espace.e16),
      padding: const EdgeInsets.symmetric(vertical: Espace.e14, horizontal: Espace.e16),
      decoration: BoxDecoration(color: Couleurs.indigoClair, borderRadius: BorderRadius.circular(Rayons.bouton)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.suiviCodeRemise, style: texte(15, graisse: 700)),
                const SizedBox(height: 2),
                Text(
                  code == null ? l.suiviCodeRemiseAttente : l.suiviCodeRemiseAide,
                  style: texte(13, couleur: Couleurs.gris),
                ),
              ],
            ),
          ),
          if (code != null) ...[
            const SizedBox(width: Espace.e12),
            // Lu chiffre par chiffre par un lecteur d'écran.
            Text(
              code,
              key: const Key('code-remise-client'),
              semanticsLabel: code.split('').join(' '),
              style: titre(28, couleur: Couleurs.indigo, espacement: 4),
            ),
          ],
        ],
      ),
    );
  }
}

/// Sous les étapes : heure de la dernière position reçue, ou ce que le client peut attendre.
class _LigneLivreur extends ConsumerWidget {
  const _LigneLivreur({required this.commande});
  final Commande commande;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final p = ref.watch(courseSuivieProvider(commande.id)).value?.positionLivreur;
    return Padding(
      padding: const EdgeInsets.only(top: Espace.e16),
      child: Row(
        children: [
          Icon(Icons.delivery_dining_rounded, size: 20, color: p == null ? Couleurs.gris : Couleurs.indigo),
          const SizedBox(width: Espace.e8),
          Expanded(
            child: Text(
              p == null
                  ? l.suiviLivreurAttente
                  : l.suiviLivreurSurCarte(DateFormat.Hm(l.localeName).format(p.le.toLocal())),
              style: texte(13, couleur: Couleurs.gris),
            ),
          ),
        ],
      ),
    );
  }
}
