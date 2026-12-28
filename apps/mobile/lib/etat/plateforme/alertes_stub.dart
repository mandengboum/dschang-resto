import '../alertes.dart';

Alertes creerAlertes() => const _SansAlertes();

class _SansAlertes implements Alertes {
  const _SansAlertes();
  @override
  EtatAlertes get etat => EtatAlertes.indisponible;
  @override
  Future<EtatAlertes> demander() async => etat;
  @override
  bool get horsChamp => false;
  @override
  void afficher({required String id, required String titre, required String texte, required void Function() onClic}) {}
  @override
  Stream<Map<String, String>> get ouvertures => const Stream.empty();
}
