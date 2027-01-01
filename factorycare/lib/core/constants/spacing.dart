/// Corner radii shared by the theme and custom widgets.
abstract final class Radii {
  static const double badge = 6;
  static const double control = 8;
  static const double card = 12;
}

/// 8dp-based spacing scale (docs/05-ui-ux-guidelines.md).
abstract final class Spacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  /// Max content width for forms/state views on wide screens.
  static const double maxContentWidth = 480;
}
