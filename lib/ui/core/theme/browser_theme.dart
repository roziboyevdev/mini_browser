import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';

/// Centralized Material 3 theme and semantic color helpers for the browser UI.
abstract final class BrowserTheme {
  static const Color _seedColor = Color(0xFF1E5EFF);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
      ),
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.dark,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
      ),
    );
  }

  static Color securityColor(
    ConnectionSecurity security,
    ColorScheme colorScheme,
  ) {
    return switch (security) {
      ConnectionSecurity.secure => const Color(0xFF15803D),
      ConnectionSecurity.insecure => colorScheme.error,
      ConnectionSecurity.local => colorScheme.tertiary,
      ConnectionSecurity.unknown => colorScheme.onSurfaceVariant,
    };
  }
}
