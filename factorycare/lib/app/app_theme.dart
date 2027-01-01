// P-16.1 – Tema ve ölçüler
import 'package:flutter/material.dart';

import '../core/constants/spacing.dart';

/// Palette from prompts/Screen/Design.md. Status colors are dark enough to
/// be used as small text on white and on their own light tint.
abstract final class AppColors {
  static const navy = Color(0xFF17324D);
  static const primary = Color(0xFF1F5FA8);
  static const primaryContainer = Color(0xFFDCE8F6);
  static const success = Color(0xFF1F6B4A);
  static const warning = Color(0xFFA24E00);
  static const critical = Color(0xFFB3261E);
  static const background = Color(0xFFF4F6F8);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFD5DCE3);

  /// Input and button outlines, which need more contrast than [border].
  static const outline = Color(0xFF74818E);
  static const text = Color(0xFF16202B);
  static const textSecondary = Color(0xFF52606D);
}

/// Success/warning colors that Material's [ColorScheme] does not have. Always
/// pair them with an icon and text; color alone never conveys status.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({required this.success, required this.warning});

  final Color success;
  final Color warning;

  static StatusColors of(BuildContext context) =>
      Theme.of(context).extension<StatusColors>() ??
      const StatusColors(
        success: AppColors.success,
        warning: AppColors.warning,
      );

  @override
  StatusColors copyWith({Color? success, Color? warning}) => StatusColors(
    success: success ?? this.success,
    warning: warning ?? this.warning,
  );

  @override
  StatusColors lerp(StatusColors? other, double t) => other == null
      ? this
      : StatusColors(
          success: Color.lerp(success, other.success, t)!,
          warning: Color.lerp(warning, other.warning, t)!,
        );
}

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        surface: AppColors.background,
      ).copyWith(
        primary: AppColors.primary,
        onPrimary: Colors.white,
        primaryContainer: AppColors.primaryContainer,
        onPrimaryContainer: AppColors.navy,
        secondary: AppColors.navy,
        onSecondary: Colors.white,
        secondaryContainer: AppColors.primaryContainer,
        onSecondaryContainer: AppColors.navy,
        tertiary: AppColors.success,
        onTertiary: Colors.white,
        error: AppColors.critical,
        onError: Colors.white,
        onSurface: AppColors.text,
        onSurfaceVariant: AppColors.textSecondary,
        surfaceContainerLowest: AppColors.surface,
        surfaceContainerLow: AppColors.surface,
        surfaceContainer: AppColors.surface,
        surfaceContainerHigh: AppColors.surface,
        outline: AppColors.outline,
        outlineVariant: AppColors.border,
      );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final text = base.textTheme;
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.control),
  );
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodySmall: text.bodySmall?.copyWith(
        fontSize: 13,
        color: AppColors.textSecondary,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.primaryContainer,
    ),
    drawerTheme: const DrawerThemeData(backgroundColor: AppColors.surface),
    dividerTheme: const DividerThemeData(color: AppColors.border),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primaryContainer,
      side: const BorderSide(color: AppColors.border),
      shape: buttonShape,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: buttonShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: buttonShape,
      ),
    ),
    extensions: const [
      StatusColors(success: AppColors.success, warning: AppColors.warning),
    ],
  );
}
