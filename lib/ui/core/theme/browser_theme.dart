import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';

/// Material 3 Expressive design system: color tokens, shapes, type, component
/// themes, and semantic helpers shared by every browser surface.
///
/// The accents are Google's blue baseline. The dark scheme rests on navy
/// surfaces, as Google's own apps do with a blue wallpaper.
abstract final class BrowserTheme {
  /// Height of the top toolbar that hosts the omnibox.
  static const double toolbarHeight = 64;

  /// Corner radii: large containers, rows between their neighbors in a
  /// segmented group, and buttons while they are pressed.
  static const double cardRadius = 24;
  static const double joinRadius = 6;
  static const double pressedRadius = 12;
  static const double dialogRadius = 36;

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0B57D0),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD3E3FD),
    onPrimaryContainer: Color(0xFF041E49),
    secondary: Color(0xFF00639B),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFC2E7FF),
    onSecondaryContainer: Color(0xFF001D35),
    tertiary: Color(0xFF146C2E),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFC4EED0),
    onTertiaryContainer: Color(0xFF072711),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFF9DEDC),
    onErrorContainer: Color(0xFF410E0B),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1F1F1F),
    onSurfaceVariant: Color(0xFF444746),
    surfaceDim: Color(0xFFD3DBE5),
    surfaceBright: Color(0xFFFFFFFF),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF8FAFD),
    surfaceContainer: Color(0xFFF0F4F9),
    surfaceContainerHigh: Color(0xFFE9EEF6),
    surfaceContainerHighest: Color(0xFFDDE3EA),
    outline: Color(0xFF747775),
    outlineVariant: Color(0xFFC4C7C5),
    inverseSurface: Color(0xFF303030),
    onInverseSurface: Color(0xFFF2F2F2),
    inversePrimary: Color(0xFFA8C7FA),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFF0B57D0),
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFA8C7FA),
    onPrimary: Color(0xFF062E6F),
    primaryContainer: Color(0xFF0842A0),
    onPrimaryContainer: Color(0xFFD3E3FD),
    secondary: Color(0xFF7FCFFF),
    onSecondary: Color(0xFF003355),
    secondaryContainer: Color(0xFF004A77),
    onSecondaryContainer: Color(0xFFC2E7FF),
    tertiary: Color(0xFF6DD58C),
    onTertiary: Color(0xFF0A3818),
    tertiaryContainer: Color(0xFF0F5223),
    onTertiaryContainer: Color(0xFFC4EED0),
    error: Color(0xFFF2B8B5),
    onError: Color(0xFF601410),
    errorContainer: Color(0xFF8C1D18),
    onErrorContainer: Color(0xFFF9DEDC),
    surface: Color(0xFF0E131C),
    onSurface: Color(0xFFE0E5F0),
    onSurfaceVariant: Color(0xFFC0C7D5),
    surfaceDim: Color(0xFF0E131C),
    surfaceBright: Color(0xFF343C4B),
    surfaceContainerLowest: Color(0xFF090E16),
    surfaceContainerLow: Color(0xFF151B26),
    surfaceContainer: Color(0xFF1A212D),
    surfaceContainerHigh: Color(0xFF242C39),
    surfaceContainerHighest: Color(0xFF2F3745),
    outline: Color(0xFF8A919F),
    outlineVariant: Color(0xFF404755),
    inverseSurface: Color(0xFFE0E5F0),
    onInverseSurface: Color(0xFF2B313C),
    inversePrimary: Color(0xFF0B57D0),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFFA8C7FA),
  );

  static ThemeData light() => _build(_lightScheme);

  static ThemeData dark() => _build(_darkScheme);

  /// Expressive type: the baseline scale with heavier headlines and labels.
  static TextTheme _emphasized(TextTheme text) => text.copyWith(
    displaySmall: text.displaySmall?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: -1,
    ),
    headlineLarge: text.headlineLarge?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: -0.6,
    ),
    headlineMedium: text.headlineMedium?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: -0.5,
    ),
    headlineSmall: text.headlineSmall?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: -0.3,
    ),
    titleLarge: text.titleLarge?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
    ),
    titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );

  /// Buttons are pills that tighten into a rounded rectangle under the finger.
  static final WidgetStateProperty<OutlinedBorder> _pressMorph =
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.pressed)
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(pressedRadius),
              )
            : const StadiumBorder(),
      );

  static ThemeData _build(ColorScheme scheme) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: scheme.brightness,
    );
    final text = _emphasized(base.textTheme);
    final buttonStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 20),
      ),
      textStyle: WidgetStatePropertyAll(text.labelLarge),
      shape: _pressMorph,
    );

    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      dividerColor: scheme.outlineVariant,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: toolbarHeight,
        systemOverlayStyle: systemOverlayStyle(scheme),
        iconTheme: IconThemeData(color: scheme.onSurface),
        actionsIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      ),
      iconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: scheme.onSurfaceVariant,
          disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
        ).copyWith(shape: _pressMorph),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shadowColor: scheme.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
        ),
        iconColor: scheme.onSurfaceVariant,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        minVerticalPadding: 14,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: text.bodyLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w500,
        ),
        subtitleTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith(
          (states) => Icon(
            states.contains(WidgetState.selected)
                ? Icons.check_rounded
                : Icons.close_rounded,
            color: states.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : scheme.surfaceContainerHighest,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: buttonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: buttonStyle.copyWith(
          side: WidgetStatePropertyAll(
            BorderSide(color: scheme.outlineVariant),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: buttonStyle.copyWith(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        elevation: 3,
        highlightElevation: 1,
        extendedPadding: const EdgeInsets.symmetric(horizontal: 24),
        extendedTextStyle: text.titleMedium,
        extendedSizeConstraints: const BoxConstraints.tightFor(height: 64),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      chipTheme: ChipThemeData(
        color: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHigh,
        ),
        side: BorderSide.none,
        shape: const _ChipShape(),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        labelStyle: text.labelLarge?.copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.onPrimary
                : scheme.onSurfaceVariant,
          ),
        ),
        iconTheme: IconThemeData(color: scheme.primary, size: 18),
        showCheckmark: true,
        checkmarkColor: scheme.onPrimary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        hintStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: _inputBorder(BorderSide.none),
        enabledBorder: _inputBorder(BorderSide.none),
        focusedBorder: _inputBorder(
          BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: scheme.inversePrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        modalBackgroundColor: scheme.surfaceContainerLow,
        modalBarrierColor: scrim(scheme),
        surfaceTintColor: Colors.transparent,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(dialogRadius),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        barrierColor: scrim(scheme),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(dialogRadius),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: text.bodySmall?.copyWith(color: scheme.onInverseSurface),
      ),
    );
  }

  static OutlineInputBorder _inputBorder(BorderSide side) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(cardRadius),
    borderSide: side,
  );

  /// Dims the page behind dialogs, menus, and sheets with a navy tint.
  static Color scrim(ColorScheme scheme) => Color.lerp(
    scheme.scrim,
    const Color(0xFF041E49),
    0.35,
  )!.withValues(alpha: 0.6);

  /// Status and navigation bar styling that blends system bars into the
  /// page surface.
  static SystemUiOverlayStyle systemOverlayStyle(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    final iconBrightness = isDark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: iconBrightness,
      statusBarBrightness: scheme.brightness,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      systemNavigationBarIconBrightness: iconBrightness,
      systemNavigationBarDividerColor: Colors.transparent,
    );
  }

  /// Fill of the omnibox pill and the start-page search box.
  static Color omniboxColor(ColorScheme scheme) => scheme.surfaceContainerHigh;

  /// Page background behind grouped containers (settings, history, …).
  static Color groupedBackground(ColorScheme scheme) =>
      scheme.brightness == Brightness.light
      ? scheme.surfaceContainer
      : scheme.surface;

  /// Fill of a grouped container resting on [groupedBackground].
  static Color groupedCard(ColorScheme scheme) =>
      scheme.brightness == Brightness.light
      ? scheme.surface
      : scheme.surfaceContainer;

  /// Tint of the omnibox status icon. Chrome keeps secure and neutral states
  /// muted and reserves color for the "not secure" warning.
  static Color securityColor(
    ConnectionSecurity security,
    ColorScheme colorScheme,
  ) {
    return switch (security) {
      ConnectionSecurity.insecure => colorScheme.error,
      ConnectionSecurity.secure ||
      ConnectionSecurity.local ||
      ConnectionSecurity.unknown => colorScheme.onSurfaceVariant,
    };
  }
}

/// Chips are rounded rectangles that turn into a pill when selected.
class _ChipShape extends RoundedRectangleBorder
    implements WidgetStateOutlinedBorder {
  const _ChipShape()
    : super(borderRadius: const BorderRadius.all(Radius.circular(12)));

  @override
  OutlinedBorder resolve(Set<WidgetState> states) =>
      states.contains(WidgetState.selected)
      ? const StadiumBorder()
      : const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        );
}
