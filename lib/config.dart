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
  static const realm = 'allo-dakar';
  static const clientId = 'allo-dakar-frontend';
  static const redirectUri = 'sn.allodakar.app://callback';
  static String get oidc =>
      '$keycloakBase/realms/$realm/protocol/openid-connect';
}
