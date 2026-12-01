import 'package:flutter/material.dart';

/// 4-pt spacing scale. Use these instead of literal padding values.
abstract final class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;

  /// Horizontal page gutter.
  static const gutter = 20.0;
  static const zero = 0.0;

  static const trackingHeaderTop = 88.0;
  static const trackingHeaderBottom = 64.0;
  static const floatingNoticeTop = 96.0;
}

/// Corner radii. Use the border getters for `BorderRadius` values.
abstract final class AppRadius {
  static const chip = 10.0;
  static const input = 14.0;
  static const card = 16.0;
  static const sheet = 28.0;
  static const pill = 999.0;

  static const chipBorder = BorderRadius.all(Radius.circular(chip));
  static const inputBorder = BorderRadius.all(Radius.circular(input));
  static const cardBorder = BorderRadius.all(Radius.circular(card));
  static const sheetBorder = BorderRadius.vertical(top: Radius.circular(sheet));
  static const pillBorder = BorderRadius.all(Radius.circular(pill));
}

/// Sizes that must stay large enough to tap on a phone.
abstract final class AppSize {
  /// Minimum touch target (Material and WCAG guidance).
  static const minTouchTarget = 48.0;

  /// Height of primary, secondary and ghost buttons.
  static const buttonHeight = 52.0;

  static const splashLogo = 104.0;
  static const stateIcon = 48.0;
  static const progressIndicator = 24.0;
  static const progressBarHeight = 3.0;
  static const smallIcon = 14.0;
  static const sectionIcon = 40.0;
  static const mapPin = 48.0;
  static const compactMapPin = 44.0;
  static const mapVehicleMarker = 72.0;
  static const mapVehicleCanvas = 96;
  static const mapVehicleRadius = 44.0;
  static const mapVehicleStroke = 5.0;
  static const mapVehicleGlyph = 48.0;
  static const mapPinBorder = 2.0;
  static const mapPinIcon = 22.0;
  static const mapAccuracyStroke = 2;
  static const activeOrderMapHeight = 144.0;
  static const incomingOrderTimer = 132.0;
  static const incomingOrderTimerStroke = 8.0;
  static const reportChartHeight = 120.0;
}

abstract final class AppOpacity {
  static const mapAccuracyFill = 0.12;
  static const mapAccuracyStroke = 0.55;
}
