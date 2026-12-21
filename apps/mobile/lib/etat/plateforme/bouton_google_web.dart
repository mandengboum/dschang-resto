import 'package:google_sign_in_web/web_only.dart' as web;
import 'package:material_ui/material_ui.dart';

/// Web : Google impose son propre bouton ; le jeton arrive par `authenticationEvents`.
Widget boutonGoogleSdk() => web.renderButton(
  configuration: web.GSIButtonConfiguration(
    text: web.GSIButtonText.continueWith,
    shape: web.GSIButtonShape.pill,
    size: web.GSIButtonSize.large,
    minimumWidth: 320,
  ),
);
