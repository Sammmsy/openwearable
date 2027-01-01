import 'smart_home_command.dart';
import 'smart_home_target.dart';

enum SmartHomeBackendErrorKind {
  auth,
  forbidden,
  notFound,
  unreachable,
  timeout,
  server,
  invalidResponse,
}

class SmartHomeBackendException implements Exception {
  final SmartHomeBackendErrorKind kind;
  final String message;

  const SmartHomeBackendException({
    required this.kind,
    required this.message,
  });

  @override
  String toString() {
    return 'SmartHomeBackendException ($kind): $message';
  }
}

abstract interface class SmartHomeBackend {
  Future<void> verifyConnection();
  Future<List<SmartHomeTarget>> fetchTargets();
  Future<SmartHomeTarget> fetchTarget(String targetId);
  Future<void> execute(SmartHomeCommand command);
}
