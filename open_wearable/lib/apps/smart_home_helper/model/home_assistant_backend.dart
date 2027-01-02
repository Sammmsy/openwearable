import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_wearable/apps/smart_home_helper/model/smart_home_backend.dart';
import 'package:open_wearable/apps/smart_home_helper/model/smart_home_command.dart';
import 'package:open_wearable/apps/smart_home_helper/model/smart_home_target.dart';
import 'package:web/helpers.dart';

class HomeAssistantBackend implements SmartHomeBackend {
  final String _baseUrl;
  final String _token;
  final http.Client _client;
  final Duration _timeout;

  HomeAssistantBackend({
    required String baseUrl,
    required String token,
    http.Client? client,
    Duration timeout = const Duration(seconds: 5),
  })  : _baseUrl = _normalizeBaseUrl(baseUrl),
        _token = token,
        _client = client ?? http.Client(),
        _timeout = timeout;

  static String _normalizeBaseUrl(String rawUrl) {
    final trimmed = rawUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        uri.host.isEmpty ||
        !uri.isAbsolute ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw ArgumentError.value(
        rawUrl,
        'baseUrl',
        'must be an absolute HTTP or HTTPS URL',
      );
    }
    return trimmed;
  }

  @override
  Future<void> execute(SmartHomeCommand command) {
    // TODO: implement execute
    throw UnimplementedError();
  }

  @override
  Future<SmartHomeTarget> fetchTarget(String targetId) async {
    final decoded =
        await _getJson('/api/states/${Uri.encodeComponent(targetId)}');
    if (decoded is! Map<String, dynamic>) {
      throw SmartHomeBackendException(
        kind: SmartHomeBackendErrorKind.invalidResponse,
        message: 'unexpected response shape',
      );
    }
    try {
      final target = SmartHomeTarget.tryFromHomeAssistantState(decoded);
      if (target == null) {
        throw SmartHomeBackendException(
            kind: SmartHomeBackendErrorKind.invalidResponse,
            message: 'unsupported entity domain');
      }
      return target;
    } on FormatException {
      throw SmartHomeBackendException(
          kind: SmartHomeBackendErrorKind.invalidResponse,
          message: 'target is malformed');
    }
  }

  @override
  Future<List<SmartHomeTarget>> fetchTargets() async {
    final decoded = await _getJson('/api/states');
    final targets = <SmartHomeTarget>[];
    if (decoded is! List) {
      throw SmartHomeBackendException(
        kind: SmartHomeBackendErrorKind.invalidResponse,
        message: 'cannot infer information from response',
      );
    }
    for (final item in decoded) {
      if (item is! Map<String, dynamic>) {
        throw SmartHomeBackendException(
          kind: SmartHomeBackendErrorKind.invalidResponse,
          message: 'malformed json',
        );
      }

      try {
        final target = SmartHomeTarget.tryFromHomeAssistantState(item);
        if (target == null) {
          continue;
        }
        targets.add(target);
      } on FormatException {
        throw SmartHomeBackendException(
          kind: SmartHomeBackendErrorKind.invalidResponse,
          message: 'target is invalid or malformed',
        );
      }
    }
    return targets;
  }

  @override
  Future<void> verifyConnection() async {
    await _getJson('/api/');
  }

  Map<String, String> _getHeaders() => {
        'Authorization': 'Bearer $_token',
        'Accept': 'application/json',
      };

  Future<dynamic> _getJson(String path) async {
    // Since `baseUrl` is normalized, `path` must always start with `/`
    final uri = Uri.parse('$_baseUrl$path');
    final response = await _send(() => _client.get(uri, headers: _getHeaders()));
    _throwIfError(response);
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw SmartHomeBackendException(kind: SmartHomeBackendErrorKind.invalidResponse, message: 'response could not be decoded');
    }
  }

  void _throwIfError(http.Response response) {
    switch (response.statusCode) {
      case >= 200 && < 300:
        return;
      case 401:
        throw SmartHomeBackendException(
          kind: SmartHomeBackendErrorKind.auth,
          message: 'could not authenticate',
        );
      case 403:
        throw SmartHomeBackendException(
          kind: SmartHomeBackendErrorKind.forbidden,
          message: 'forbidden access',
        );
      case 404:
        throw SmartHomeBackendException(
          kind: SmartHomeBackendErrorKind.notFound,
          message: 'resource cannot be found',
        );
      case >= 500:
        throw SmartHomeBackendException(
          kind: SmartHomeBackendErrorKind.server,
          message: 'server error',
        );
      default:
        throw SmartHomeBackendException(
          kind: SmartHomeBackendErrorKind.invalidResponse,
          message: 'unexpected response status ${response.statusCode}',
        );
    }
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(_timeout);
    } on TimeoutException {
      throw SmartHomeBackendException(
        kind: SmartHomeBackendErrorKind.timeout,
        message: 'there was a timeout while connecting to the smart home',
      );
    } on http.ClientException {
      throw SmartHomeBackendException(
        kind: SmartHomeBackendErrorKind.unreachable,
        message: 'cannot reach the smart home',
      );
    }
  }

}

