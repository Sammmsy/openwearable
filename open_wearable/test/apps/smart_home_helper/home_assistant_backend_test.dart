import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_wearable/apps/smart_home_helper/model/home_assistant_backend.dart';
import 'package:open_wearable/apps/smart_home_helper/model/smart_home_backend.dart';
import 'package:open_wearable/apps/smart_home_helper/model/smart_home_target.dart';

void main() {
  test('URL normalization', () async {
    final client = MockClient((request) async {
      verifyRequest(request, 'secret');

      expect(
        request.url.toString(),
        'https://ha.local:8123/api/',
      );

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
      (400, SmartHomeBackendErrorKind.invalidResponse),
    ];

    for (final (status, expectedKind) in cases) {
      final client = MockClient((_) async => http.Response('{}', status));
      final backend = HomeAssistantBackend(
        baseUrl: 'https://ha.local:8123',
        token: 'secret',
        client: client,
      );

      await expectLater(
        backend.verifyConnection(),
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

  test('Malformed JSON throws invalidResponse', () async {
    final client =
        MockClient((_) async => http.Response('malformed_json}', 200));
    final backend = HomeAssistantBackend(
      baseUrl: 'https://ha.local:8123',
      token: 'secret',
      client: client,
    );

    await expectLater(
      backend.verifyConnection(),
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

  test('Invalid base URLs throw ArgumentError', () {
    expect(
      () => HomeAssistantBackend(baseUrl: 'ftp://ha.local', token: ''),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      () => HomeAssistantBackend(baseUrl: 'not a url', token: ''),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      () => HomeAssistantBackend(baseUrl: 'https://', token: ''),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      () => HomeAssistantBackend(baseUrl: '', token: ''),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('Timeout throws timeout', () async {
    final client = MockClient((_) {
      return Completer<http.Response>().future;
    });
    final backend = HomeAssistantBackend(
      baseUrl: 'https://ha.local:8123/',
      token: 'secret',
      client: client,
      timeout: const Duration(milliseconds: 10),
    );

    await expectLater(
      backend.verifyConnection(),
      throwsA(
        isA<SmartHomeBackendException>().having(
          (e) => e.kind,
          'kind',
          SmartHomeBackendErrorKind.timeout,
        ),
      ),
    );
  });

  test('fetchTargets parses supported kinds and skips others', () async {
    final entities = <Map<String, dynamic>>[
      {'entity_id': 'light.living_room', 'state': 'on'},
      {'entity_id': 'switch.kitchen', 'state': 'off'},
      {'entity_id': 'sensor.temperature', 'state': 'available'},
    ];

    final client = MockClient((request) async {
      verifyRequest(request, 'secret');
      expect(
        request.url.toString(),
        'https://ha.local:8123/api/states',
      );

      return http.Response(
        jsonEncode(entities),
        200,
        request: request,
      );
    });

    final backend = HomeAssistantBackend(
      baseUrl: 'https://ha.local:8123/',
      token: 'secret',
      client: client,
    );

    final fetchedEntries = await backend.fetchTargets();
    expect(fetchedEntries.length, 2);
    expect(
      fetchedEntries.map((t) => t.id).toList(),
      ['light.living_room', 'switch.kitchen'],
    );
    expect(
      fetchedEntries.map((t) => t.kind).toList(),
      [SmartHomeKind.light, SmartHomeKind.switchDevice],
    );
  });

  test('fetchTargets rejects a non-list response', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({'message': 'not a list'}),
        200,
      ),
    );
    final backend = HomeAssistantBackend(
      baseUrl: 'https://ha.local:8123',
      token: 'secret',
      client: client,
    );

    await expectLater(
      backend.fetchTargets(),
      throwsA(
        isA<SmartHomeBackendException>().having(
          (e) => e.kind,
          'kind',
          SmartHomeBackendErrorKind.invalidResponse,
        ),
      ),
    );
  });

  test('fetchTargets rejects non-object entries', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode(['not an object']),
        200,
      ),
    );
    final backend = HomeAssistantBackend(
      baseUrl: 'https://ha.local:8123',
      token: 'secret',
      client: client,
    );

    await expectLater(
      backend.fetchTargets(),
      throwsA(
        isA<SmartHomeBackendException>().having(
          (e) => e.kind,
          'kind',
          SmartHomeBackendErrorKind.invalidResponse,
        ),
      ),
    );
  });

  test('fetchTargets rejects a malformed supported entity', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode([
          {'entity_id': 'light.living_room', 'state': 'on'},
          {'entity_id': 'switch.kitchen'},
        ]),
        200,
      ),
    );
    final backend = HomeAssistantBackend(
      baseUrl: 'https://ha.local:8123',
      token: 'secret',
      client: client,
    );

    await expectLater(
      backend.fetchTargets(),
      throwsA(
        isA<SmartHomeBackendException>().having(
          (e) => e.kind,
          'kind',
          SmartHomeBackendErrorKind.invalidResponse,
        ),
      ),
    );
  });
}

void verifyRequest(http.Request request, String expectedToken) {
  expect(request.method, 'GET');
  expect(request.headers['Authorization'], 'Bearer $expectedToken');
}
