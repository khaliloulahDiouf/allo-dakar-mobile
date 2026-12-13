import 'package:flutter_test/flutter_test.dart';
import 'package:allo_dakar/config.dart';

void main() {
  test('Configuration API', () {
    expect(AppConfig.apiBase.endsWith('/api/v1'), true);
    expect(AppConfig.redirectUri, 'sn.allodakar.app://callback');
  });
}
