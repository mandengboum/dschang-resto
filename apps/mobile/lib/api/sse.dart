import 'dart:async';
import 'dart:convert';

/// Un événement Server-Sent Events.
class EvenementSse {
  const EvenementSse({required this.evenement, required this.donnees, this.id});
  final String evenement;
  final String donnees;
  final String? id;
}

/// Découpe un flux d'octets `text/event-stream` en événements (spec WHATWG).
/// Les commentaires (`: ping`) sont ignorés.
Stream<EvenementSse> decoderSse(Stream<List<int>> octets) async* {
  var evenement = '';
  final donnees = StringBuffer();
  var aDesDonnees = false;
  String? id;

  await for (final ligne in octets.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter())) {
    if (ligne.isEmpty) {
      if (aDesDonnees) {
        yield EvenementSse(evenement: evenement.isEmpty ? 'message' : evenement, donnees: donnees.toString(), id: id);
      }
      evenement = '';
      donnees.clear();
      aDesDonnees = false;
      continue;
    }
    if (ligne.startsWith(':')) continue;
    final i = ligne.indexOf(':');
    final champ = i < 0 ? ligne : ligne.substring(0, i);
    var valeur = i < 0 ? '' : ligne.substring(i + 1);
    if (valeur.startsWith(' ')) valeur = valeur.substring(1);
    switch (champ) {
      case 'event':
        evenement = valeur;
      case 'data':
        if (aDesDonnees) donnees.write('\n');
        donnees.write(valeur);
        aDesDonnees = true;
      case 'id':
        id = valeur;
    }
  }
}
