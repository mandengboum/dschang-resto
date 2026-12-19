import 'package:http/http.dart' as http;

/// Client HTTP capable de lire une réponse au fil de l'eau (SSE).
http.Client creerClientFlux() => http.Client();
