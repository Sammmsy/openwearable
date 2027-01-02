import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:open_wearable/apps/smart_home_helper/model/home_assistant_backend.dart';
import 'package:http/http.dart' as http;
import 'package:open_wearable/apps/smart_home_helper/model/smart_home_backend.dart';

void main() {
  test('URL normalization', () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(
        request.url.toString(),
        'https://ha.local:8123/api/',
      );
      expect(request.headers['Authorization'], 'Bearer secret');

      return http.Response(
        jsonEncode({'message': 'API running'}),
        200,
        request: request,
      );
    });

    final backend = HomeAssistantBackend(
      baseUrl: 'https://ha.local:8123/ ',
      token: 'secret',
      client: client,
    );

    await backend.verifyConnection();
  });

  test('Maps status codes to error kinds', () async {
    const cases = <(int, SmartHomeBackendErrorKind)>[
      (401, SmartHomeBackendErrorKind.auth),
      (403, SmartHomeBackendErrorKind.forbidden),
      (404, SmartHomeBackendErrorKind.notFound),
      (500, SmartHomeBackendErrorKind.server),
      (400, SmartHomeBackendErrorKind.invalidResponse)
    ];

    for (final (status, expectedKind) in cases) {
      final client = MockClient((_) async => http.Response('{}', status));
      final backend = HomeAssistantBackend(
        baseUrl: 'https://ha.local:8123',
        token: 'secret',
        client: client,
      );

      await expectLater(
        backend.verifyConnection,
        throwsA(
          isA<SmartHomeBackendException>().having(
            (e) => e.kind,
            'kind',
            expectedKind,
          ),
        ),
        reason: 'HTTP $status should map to $expectedKind',
      );
    }
  });

  test('Malformed json', () async {
    final client =
        MockClient((_) async => http.Response('malformed_json}', 200));
    final backend = HomeAssistantBackend(
      baseUrl: 'https://ha.local:8123',
      token: 'secret',
      client: client,
    );

    await expectLater(
      backend.verifyConnection,
      throwsA(
        isA<SmartHomeBackendException>().having(
          (e) => e.kind,
          'kind',
          SmartHomeBackendErrorKind.invalidResponse,
        ),
      ),
      reason: 'Malformed JSON is an invalid response',
    );
  });

  test('Invalid base URLS throw ArgumentError', () {
    expect(
      () => HomeAssistantBackend(
        baseUrl: 'ftp://ha.local',
        token: '',
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
          () => HomeAssistantBackend(
        baseUrl: 'not a url',
        token: '',
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
          () => HomeAssistantBackend(
        baseUrl: 'https://',
        token: '',
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
          () => HomeAssistantBackend(
        baseUrl: '',
        token: '',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('Timeout throws an exception', () async {
    final client = MockClient((_) {
      return Completer<http.Response>().future;
    });
    final backend = HomeAssistantBackend(
      baseUrl: 'https://ha.local:8123/',
      token: 'secret',
      client: client,
      timeout: Duration(milliseconds: 10),
    );
    await expectLater(
      backend.verifyConnection,
      throwsA(
        isA<SmartHomeBackendException>()
            .having((e) => e.kind, 'kind', SmartHomeBackendErrorKind.timeout),
      ),
    );
  });
}
