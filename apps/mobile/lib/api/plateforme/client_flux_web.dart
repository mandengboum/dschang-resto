import 'package:fetch_client/fetch_client.dart';
import 'package:http/http.dart' as http;

/// Sur le web, XHR met toute la réponse en mémoire : `fetch` lit le flux SSE au fil de l'eau.
http.Client creerClientFlux() => FetchClient(mode: RequestMode.cors);
