import 'dart:convert';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config.dart';

class AuthService {
  static const _auth = FlutterAppAuth();
  static const _store = FlutterSecureStorage();
  static const _kAccess = 'access_token';
  static const _kRefresh = 'refresh_token';
  static const _kId = 'id_token';
  static const _scopes = ['openid', 'profile', 'email'];
  static Future<String?>? _refreshing;

  /// Appelé quand la session est définitivement perdue (refresh refusé) :
  /// l'application renvoie alors vers l'écran de connexion.
  static void Function()? onSessionExpired;
  static bool _expiring = false;

  /// Vrai si Keycloak a explicitement refusé le refresh token (et non une simple
  /// coupure réseau : dans ce cas on garde la session et on réessaiera).
  static bool refreshRejected = false;

  static final _serviceConfig = AuthorizationServiceConfiguration(
    authorizationEndpoint: '${AppConfig.oidc}/auth',
    tokenEndpoint: '${AppConfig.oidc}/token',
    endSessionEndpoint: '${AppConfig.oidc}/logout',
  );

  /// Connexion Keycloak (Authorization Code + PKCE).
  /// `prompt=login` force la saisie des identifiants, même si une session
  /// Keycloak subsiste dans le navigateur (ex. après expireSession()).
  /// L'id token est conservé pour fermer cette session dans signOut().
  static Future<bool> login() async {
    final result = await _auth.authorizeAndExchangeCode(
      AuthorizationTokenRequest(
        AppConfig.clientId,
        AppConfig.redirectUri,
        serviceConfiguration: _serviceConfig,
        scopes: _scopes,
        promptValues: const ['login'],
        additionalParameters: const {'kc_locale': 'fr', 'ui_locales': 'fr'},
        allowInsecureConnections: AppConfig.allowInsecure, // développement local uniquement
      ),
    );
    final token = result.accessToken;
    if (token == null) return false;
    await _save(token, result.refreshToken, result.idToken);
    return true;
  }

  /// Changement de mot de passe : Keycloak affiche directement son écran « Mettre à jour le mot
  /// de passe » (action applicative kc_action). Pas de prompt=login : la session Keycloak déjà
  /// ouverte est réutilisée. Keycloak ne redemande l'identité que si la connexion est trop
  /// ancienne (durée maximale configurable côté Keycloak pour cette action).
  /// Renvoie false si l'utilisateur ferme la page sans aller au bout.
  static Future<bool> changePassword() async {
    final result = await _auth.authorizeAndExchangeCode(
      AuthorizationTokenRequest(
        AppConfig.clientId,
        AppConfig.redirectUri,
        serviceConfiguration: _serviceConfig,
        scopes: _scopes,
        additionalParameters: const {
          'kc_action': 'UPDATE_PASSWORD',
          'kc_locale': 'fr',
          'ui_locales': 'fr',
        },
        allowInsecureConnections: AppConfig.allowInsecure, // développement local uniquement
      ),
    );
    final token = result.accessToken;
    if (token == null) return false;
    await _save(token, result.refreshToken, result.idToken);
    return true;
  }

  static Future<void> _save(String access, String? refresh, [String? idToken]) async {
    refreshRejected = false;
    await _store.write(key: _kAccess, value: access);
    if (refresh != null && refresh.isNotEmpty) {
      await _store.write(key: _kRefresh, value: refresh);
    }
    if (idToken != null && idToken.isNotEmpty) {
      await _store.write(key: _kId, value: idToken);
    }
  }

  /// Renvoie un access token valide, en le rafraîchissant si nécessaire.
  static Future<String?> validAccessToken() async {
    final token = await _store.read(key: _kAccess);
    if (token == null || token.isEmpty) return null;
    if (!isJwtExpired(token)) return token;
    return refresh();
  }

  /// Rafraîchit le token (un seul rafraîchissement à la fois).
  static Future<String?> refresh() =>
      _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  static Future<String?> _doRefresh() async {
    final refreshToken = await _store.read(key: _kRefresh);
    if (refreshToken == null || refreshToken.isEmpty) {
      refreshRejected = true;
      return null;
    }
    try {
      final r = await _auth.token(TokenRequest(
        AppConfig.clientId,
        AppConfig.redirectUri,
        serviceConfiguration: _serviceConfig,
        refreshToken: refreshToken,
        scopes: _scopes,
        allowInsecureConnections: AppConfig.allowInsecure,
      ));
      final token = r.accessToken;
      if (token == null) return null;
      await _save(token, r.refreshToken ?? refreshToken, r.idToken);
      return token;
    } catch (e) {
      final msg = '$e'.toLowerCase();
      if (msg.contains('invalid_grant') ||
          msg.contains('not active') ||
          msg.contains('invalid_token')) {
        refreshRejected = true; // refus explicite : reconnexion nécessaire
      }
      return null; // sinon : réseau coupé, on réessaiera plus tard
    }
  }

  static Future<bool> get signedIn async => (await validAccessToken()) != null;

  /// Efface les tokens locaux. La session Keycloak distante n'est pas fermée
  /// (utilisé par expireSession() ; pour le bouton « Déconnexion », voir signOut()).
  static Future<void> logout() => _store.deleteAll();

  /// Déconnexion complète : ferme la session Keycloak du navigateur
  /// (end_session) puis efface les tokens locaux, même si Keycloak échoue.
  static Future<void> signOut() async {
    try {
      final idToken = await _store.read(key: _kId);
      await _auth.endSession(EndSessionRequest(
        idTokenHint: idToken,
        postLogoutRedirectUrl: AppConfig.redirectUri,
        serviceConfiguration: _serviceConfig,
        allowInsecureConnections: AppConfig.allowInsecure, // développement local uniquement
      ));
    } catch (_) {
      // Keycloak injoignable ou fenêtre fermée : on déconnecte quand même localement.
    } finally {
      await logout();
    }
  }

  /// Session irrécupérable : efface les jetons et renvoie à la connexion (une seule fois).
  static Future<void> expireSession() async {
    if (_expiring) return;
    _expiring = true;
    try {
      await logout();
      onSessionExpired?.call();
    } finally {
      Future.delayed(const Duration(seconds: 3), () => _expiring = false);
    }
  }

  /// Rôles du realm présents dans le token (claim `realm_access.roles`).
  /// Ce sont ceux que le backend utilise pour autoriser les routes.
  static Future<Set<String>> roles() async {
    final token = await validAccessToken();
    if (token == null) return <String>{};
    try {
      final payload = jsonDecode(utf8.decode(
          base64Url.decode(base64Url.normalize(token.split('.')[1]))));
      final realm = payload is Map ? payload['realm_access'] : null;
      final list = realm is Map ? realm['roles'] : null;
      return list is List ? list.map((e) => '$e').toSet() : <String>{};
    } catch (_) {
      return <String>{};
    }
  }

  /// Lit le claim `exp` du JWT. Un jeton illisible est considéré expiré.
  static bool isJwtExpired(String jwt, {int skewSeconds = 30}) {
    try {
      final parts = jwt.split('.');
      if (parts.length != 3) return true;
      final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final exp = payload is Map ? payload['exp'] : null;
      if (exp is! num) return false;
      final now = DateTime.now().millisecondsSinceEpoch / 1000;
      return now >= exp - skewSeconds;
    } catch (_) {
      return true;
    }
  }
}
