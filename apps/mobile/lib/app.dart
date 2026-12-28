import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'etat/fournisseurs.dart';
import 'l10n/gen/app_localizations.dart';
import 'routeur.dart';
import 'theme/app_theme.dart';
import 'ui/mouvement.dart';

class AppDschang extends ConsumerWidget {
  const AppDschang({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (c) => AppLocalizations.of(c).nomApp,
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
    );
  }
}
