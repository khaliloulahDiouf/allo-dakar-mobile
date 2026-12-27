import 'package:flutter/foundation.dart' show kReleaseMode;

/// Configuration de l'application.
///
/// Par défaut l'app parle à `localhost`. Sur un émulateur ou un téléphone
/// branché en USB, exposez les ports de votre PC avec :
///   adb reverse tcp:8080 tcp:8080
///   adb reverse tcp:8081 tcp:8081
/// Ainsi l'issuer des tokens Keycloak reste `http://localhost:8081/...`,
/// ce que le backend attend, sans rien modifier côté serveur.
class AppConfig {
  static const apiBase = String.fromEnvironment('API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/v1');
  static const keycloakBase = String.fromEnvironment('KEYCLOAK_BASE_URL',
    defaultValue: 'http://10.0.2.2:8081');
  /// HTTP non chiffré toléré seulement hors version « release » (développement local).
  /// Une version publiée doit être construite avec des adresses https :
  /// flutter build appbundle --dart-define=API_BASE_URL=https://... --dart-define=KEYCLOAK_BASE_URL=https://...
  static const allowInsecure = !kReleaseMode;
  /// Adresse publique de la politique de confidentialité (obligatoire pour le Play Store) ; vide = lien masqué.
  /// flutter build appbundle --dart-define=PRIVACY_URL=https://.../confidentialite
  static const privacyUrl = String.fromEnvironment('PRIVACY_URL');
  /// Numéro du service client (format international). Modifiable sans toucher au code :
  /// flutter build appbundle --dart-define=SUPPORT_PHONE=+221...
  static const supportPhone =
      String.fromEnvironment('SUPPORT_PHONE', defaultValue: '+221779221682');
  static const realm = 'allo-dakar';
  static const clientId = 'allo-dakar-frontend';
  static const redirectUri = 'sn.allodakar.app://callback';
  static String get oidc =>
      '$keycloakBase/realms/$realm/protocol/openid-connect';
}
