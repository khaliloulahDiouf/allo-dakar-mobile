import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Mode d'affichage choisi (passager ou conducteur), mémorisé sur l'appareil.
/// Effacé à la déconnexion (AuthService.logout vide le même stockage).
class ModeService {
  static const _store = FlutterSecureStorage();
  static const _key = 'app_mode';

  static Future<bool> isDriverMode() async =>
      (await _store.read(key: _key)) == 'DRIVER';

  static Future<void> setDriverMode(bool on) =>
      _store.write(key: _key, value: on ? 'DRIVER' : 'PASSENGER');
}
