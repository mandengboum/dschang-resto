import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../pro/commun_pro.dart';

String libelleRole(AppLocalizations l, Role r) => switch (r) {
  Role.client => l.roleClient,
  Role.restaurateur => l.roleRestaurateur,
  Role.livreur => l.roleLivreur,
  Role.admin => l.roleAdmin,
};

/// 32 · Comptes > Utilisateurs : tous les comptes, recherche, filtre par rôle, suspension.
class ListeUtilisateursAdmin extends ConsumerStatefulWidget {
  const ListeUtilisateursAdmin({super.key});

  @override
  ConsumerState<ListeUtilisateursAdmin> createState() => _EtatListeUtilisateurs();
}

class _EtatListeUtilisateurs extends ConsumerState<ListeUtilisateursAdmin> {
  static const _taillePage = 20;
  final _recherche = TextEditingController();
  Timer? _attente;
  Role? _role;
  final _comptes = <UtilisateurAdmin>[];
  int _total = 0;
  int _page = 0;
  bool _charge = false;
  Object? _erreur;

  @override
  void initState() {
    super.initState();
    _recharger();
  }

  @override
  void dispose() {
    _attente?.cancel();
    _recherche.dispose();
    super.dispose();
  }

  Future<void> _recharger() async {
    setState(() {
      _comptes.clear();
      _page = 0;
      _total = 0;
    });
    await _suite();
  }

  Future<void> _suite() async {
    if (_charge) return;
    setState(() {
      _charge = true;
      _erreur = null;
    });
    final demande = (_role, _recherche.text);
    try {
      final p = await ref
          .read(apiProvider)
          .listerUtilisateursAdmin(role: _role, q: _recherche.text, page: _page + 1, taillePage: _taillePage);
      // Un filtre a changé pendant la requête : la réponse ne correspond plus.
      if (!mounted || demande != (_role, _recherche.text)) return;
      setState(() {
        _comptes.addAll(p.elements);
        _total = p.total;
        _page = p.page;
      });
    } catch (e) {
      if (mounted) setState(() => _erreur = e);
    } finally {
      if (mounted) setState(() => _charge = false);
    }
  }

  void _rechercher(String _) {
    _attente?.cancel();
    _attente = Timer(const Duration(milliseconds: 300), () {
      _charge = false;
      _recharger();
    });
  }

  Future<void> _changerStatut(UtilisateurAdmin c) async {
    final l = AppLocalizations.of(context);
    final suspendre = c.statut == StatutCompte.actif;
    String? motif;
    if (suspendre) {
      motif = await demanderMotif(
        context,
        intitule: l.adminSuspendreCompte(c.utilisateur.nom),
        rapides: [l.adminMotifImpayes, l.adminMotifComportement, l.adminMotifFauxCompte],
      );
      if (motif == null || !mounted) return;
    }
    await executer(context, () async {
      final n = await ref
          .read(apiProvider)
          .changerStatutUtilisateur(c.id, suspendre ? StatutCompte.suspendu : StatutCompte.actif, motif: motif);
      if (!mounted) return;
      setState(() {
        final i = _comptes.indexWhere((x) => x.id == n.id);
        if (i >= 0) _comptes[i] = n;
      });
    }, succes: l.adminDecisionEnregistree);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final moi = ref.watch(sessionProvider).utilisateur?.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
          child: TextField(
            controller: _recherche,
            onChanged: _rechercher,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: l.adminRechercherCompte,
              hintText: l.adminRechercherCompteAide,
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
        ),
        const SizedBox(height: Espace.e8),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
            children: [
              for (final r in <Role?>[null, ...Role.values]) ...[
                Puce(
                  libelle: r == null ? l.adminTousRoles : libelleRole(l, r),
                  active: r == _role,
                  onTap: () {
                    if (r == _role) return;
                    _role = r;
                    _charge = false;
                    _recharger();
                  },
                ),
                const SizedBox(width: Espace.e8),
              ],
            ],
          ),
        ),
        Expanded(child: _liste(l, moi)),
      ],
    );
  }

  Widget _liste(AppLocalizations l, String? moi) {
    if (_comptes.isEmpty && _charge) return const Center(child: CircularProgressIndicator());
    if (_comptes.isEmpty && _erreur != null) {
      return BlocErreur(message: messageErreur(l, _erreur!), onReessayer: _recharger);
    }
    if (_comptes.isEmpty) {
      return ListView(
        children: [VidePro(icone: Icons.group_outlined, titreVide: l.adminComptesVide, aide: l.adminComptesVideAide)],
      );
    }
    return RefreshIndicator(
      onRefresh: _recharger,
      child: ListView(
        padding: const EdgeInsets.all(Espace.e16),
        children: [
          Text(l.adminNombreComptes(_total), style: texte(13, couleur: Couleurs.gris)),
          const SizedBox(height: Espace.e8),
          for (final c in _comptes) _CarteCompte(compte: c, estMoi: c.id == moi, onStatut: () => _changerStatut(c)),
          if (_comptes.length < _total)
            Center(
              child: _charge
                  ? const Padding(padding: EdgeInsets.all(Espace.e8), child: CircularProgressIndicator())
                  : OutlinedButton(onPressed: _suite, child: Text(l.adminVoirPlus)),
            ),
        ],
      ),
    );
  }
}

class _CarteCompte extends StatelessWidget {
  const _CarteCompte({required this.compte, required this.estMoi, required this.onStatut});
  final UtilisateurAdmin compte;
  final bool estMoi;
  final VoidCallback onStatut;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final u = compte.utilisateur;
    final suspendu = compte.statut == StatutCompte.suspendu;
    return CartePro(
      fond: suspendu ? Couleurs.brume : Couleurs.blanc,
      enfant: Row(
        children: [
          Avatar(nom: u.nom),
          const SizedBox(width: Espace.e12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        estMoi ? '${u.nom} (${l.adminVous})' : u.nom,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: texte(15, graisse: 700),
                      ),
                    ),
                    if (suspendu) ...[
                      const SizedBox(width: Espace.e8),
                      Etiquette(
                        libelle: l.adminCompteSuspendu,
                        fond: Couleurs.pimentClair,
                        couleur: Couleurs.pimentTexte,
                      ),
                    ],
                  ],
                ),
                Meta([for (final r in u.roles) libelleRole(l, r), ?u.telephone]),
                if (u.email != null) Text(u.email!, style: texte(13, couleur: Couleurs.gris)),
                Text(
                  l.adminInscritLe(DateFormat.yMMMd(l.localeName).format(compte.creeLe.toLocal())),
                  style: texte(12, couleur: Couleurs.gris),
                ),
              ],
            ),
          ),
          if (!estMoi)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: suspendu ? Couleurs.indigo : Couleurs.pimentTexte),
              onPressed: onStatut,
              child: Text(suspendu ? l.adminReactiver : l.adminSuspendre),
            ),
        ],
      ),
    );
  }
}
