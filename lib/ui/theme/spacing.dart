/// 4pt base scale. Widgets never use raw numbers for padding or gaps.
abstract final class Space {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 24;
  static const double s6 = 32;
  static const double s7 = 48;
  static const double s8 = 64;
}

abstract final class Radii {
  static const double sm = 8;
  static const double md = 14;
  static const double lg = 22;
  static const double pill = 999;
}

abstract final class Sizes {
  /// Minimum interactive target. Nothing tappable may be smaller.
  static const double minTarget = 48;
  static const double primaryButtonHeight = 64;

  /// Leading icon on an inline hint. Matches the cap height of `bodySm`, so
  /// the icon reads as part of the sentence rather than a bullet beside it.
  static const double hintIcon = 18;

  /// A typed hour or minute field. Two digits at `display` size, with room
  /// either side so the caret is not against the glyph.
  static const double timeFieldWidth = 104;

  static const double focusRingWidth = 2;
  static const double focusRingOffset = 2;
}
