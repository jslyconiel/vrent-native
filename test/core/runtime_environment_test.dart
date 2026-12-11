import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/core/config/runtime_environment.dart';

List<String> validate({
  String environment = 'development',
  bool emulators = true,
  String apiUrl = 'http://127.0.0.1:8787',
  bool messaging = false,
  bool payments = false,
}) {
  return RuntimeEnvironment.validate(
    environment: environment,
    emulators: emulators,
    apiUrl: apiUrl,
    messaging: messaging,
    payments: payments,
  );
}

void main() {
  test('valid web development configuration', () {
    expect(validate(), isEmpty);
  });

  test('valid Android emulator configuration', () {
    expect(validate(apiUrl: 'http://10.0.2.2:8787'), isEmpty);
  });

  test('missing environment is rejected', () {
    expect(validate(environment: 'unconfigured'), isNotEmpty);
  });

  test('development requires emulators', () {
    expect(validate(emulators: false), isNotEmpty);
  });

  test('development rejects remote API', () {
    expect(validate(apiUrl: 'https://api.example.com'), isNotEmpty);
  });

  test('development rejects incorrect port', () {
    expect(validate(apiUrl: 'http://127.0.0.1:8080'), isNotEmpty);
  });

  test('production remains blocked', () {
    expect(
      validate(
        environment: 'production',
        emulators: false,
        apiUrl: 'https://api.example.com',
      ),
      contains('Production deployment is not approved.'),
    );
  });

  test('production rejects emulators', () {
    expect(
      validate(environment: 'production', apiUrl: 'https://api.example.com'),
      contains('Production cannot use Firebase emulators.'),
    );
  });

  test('production requires HTTPS', () {
    expect(
      validate(
        environment: 'production',
        emulators: false,
        apiUrl: 'http://api.example.com',
      ),
      contains('Production API must use HTTPS.'),
    );
  });

  test('messaging remains disabled', () {
    expect(validate(messaging: true), isNotEmpty);
  });

  test('payments remain disabled', () {
    expect(validate(payments: true), isNotEmpty);
  });

  test('API credentials in URL are rejected', () {
    expect(validate(apiUrl: 'http://user:password@localhost:8787'), isNotEmpty);
  });

  test('API query parameters are rejected', () {
    expect(validate(apiUrl: 'http://localhost:8787?token=secret'), isNotEmpty);
  });

  test('service area remains Oroquieta City', () {
    expect(RuntimeEnvironment.supportedCity, 'Oroquieta City');

    expect(RuntimeEnvironment.currency, 'PHP');
    expect(RuntimeEnvironment.timezone, 'Asia/Manila');
  });
}
