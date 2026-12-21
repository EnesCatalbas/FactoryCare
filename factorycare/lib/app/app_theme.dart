import 'package:flutter/material.dart';

/// Palette from docs/05-ui-ux-guidelines.md.
abstract final class AppColors {
  static const navy = Color(0xFF17324D);
  static const primary = Color(0xFF176B87);
  static const success = Color(0xFF2E7D5B);
  static const warning = Color(0xFFB96A00);
  static const critical = Color(0xFFB3261E);
  static const background = Color(0xFFF5F7F8);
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
        secondary: AppColors.navy,
        onSecondary: Colors.white,
        tertiary: AppColors.success,
        onTertiary: Colors.white,
        error: AppColors.critical,
        onError: Colors.white,
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
    ),
    extensions: const [
      StatusColors(success: AppColors.success, warning: AppColors.warning),
    ],
  );
}
