import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'etat/fournisseurs.dart';
import 'etat/notifications.dart';
import 'l10n/gen/app_localizations.dart';
import 'routeur.dart';
import 'theme/app_theme.dart';
import 'ui/bandeau_reveil.dart';
import 'ui/mouvement.dart';
import 'ui/notifications.dart';

class AppDschang extends ConsumerWidget {
  const AppDschang({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Rappelé dans le titre de l'onglet du navigateur.
    final nonLues = ref.watch(notificationsProvider.select((e) => e.nonLues));
    return MaterialApp.router(
      onGenerateTitle: (c) {
        final nom = AppLocalizations.of(c).nomApp;
        return kIsWeb && nonLues > 0 ? '($nonLues) $nom' : nom;
      },
      debugShowCheckedModeBanner: false,
      theme: construireTheme(),
      scrollBehavior: const DefilementSite(),
      locale: ref.watch(langueProvider),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routeurProvider),
      builder: (_, enfant) => BandeauReveil(child: HoteNotifications(child: enfant ?? const SizedBox.shrink())),
    );
  }
}
