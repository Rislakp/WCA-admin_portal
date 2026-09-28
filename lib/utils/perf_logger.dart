import 'package:flutter/foundation.dart';

/// Lightweight performance logger for API and screen loading benchmarks in development mode.
class PerfLogger {
  static void logApi(String method, String url, Duration duration, {int? statusCode}) {
    if (kDebugMode) {
      final statusStr = statusCode != null ? ' Status: $statusCode' : '';
      debugPrint('[PERF][API] $method $url$statusStr (${duration.inMilliseconds}ms)');
    }
  }

  static void logScreen(String screenName, Duration duration) {
    if (kDebugMode) {
      debugPrint('[PERF][SCREEN] $screenName loaded in ${duration.inMilliseconds}ms');
    }
  }
}
