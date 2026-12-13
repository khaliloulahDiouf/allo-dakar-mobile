import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:allo_dakar/services/auth_service.dart';

String _enc(Map<String, dynamic> m) =>
    base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');

String _jwt(int exp) => '${_enc({'alg': 'none'})}.${_enc({'exp': exp})}.sig';

int _now() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

void main() {
  test('jeton expiré', () {
    expect(AuthService.isJwtExpired(_jwt(_now() - 60)), true);
  });
  test('jeton encore valide', () {
    expect(AuthService.isJwtExpired(_jwt(_now() + 600)), false);
  });
  test('jeton illisible considéré expiré', () {
    expect(AuthService.isJwtExpired('abc'), true);
  });
}
