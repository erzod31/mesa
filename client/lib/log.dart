import 'package:flutter/foundation.dart';

/// Minimal diagnostic channel for Mesa.
///
/// Production builds compile this to a no-op in release mode; debug builds
/// print to the console. Use it instead of bare `catch (_) {}` so genuine
/// failures can be diagnosed without leaking recipe contents.
void logDiagnostic(String message, [Object? error]) {
  if (!kDebugMode) return;
  if (error == null) {
    debugPrint('Mesa · $message');
  } else {
    debugPrint('Mesa · $message → $error');
  }
}
