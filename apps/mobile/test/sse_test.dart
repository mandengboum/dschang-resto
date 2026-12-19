import 'dart:convert';

import 'package:dschang_saveurs/api/sse.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('découpe les événements, ignore les battements et garde l\'id', () async {
    const flux = ': ping\n\nid: 7\nevent: commande\ndata: {"a":\ndata: 1}\n\n: ping\n\ndata: seul\n\n';
    // Découpage arbitraire des octets, comme sur le réseau.
    final octets = utf8.encode(flux);
    final morceaux = [octets.sublist(0, 13), octets.sublist(13, 40), octets.sublist(40)];
    final evs = await decoderSse(Stream.fromIterable(morceaux)).toList();
    expect(evs, hasLength(2));
    expect(evs[0].evenement, 'commande');
    expect(evs[0].id, '7');
    expect(evs[0].donnees, '{"a":\n1}');
    expect(evs[1].evenement, 'message');
    expect(evs[1].donnees, 'seul');
  });
}
