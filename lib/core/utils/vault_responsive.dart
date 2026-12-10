import 'package:flutter/material.dart';

enum VaultDeviceTier {
  /// < 360dp width or < 540dp height (e.g., 240x320 QVGA, compact 5" screens, split-screen slivers)
  compact,

  /// 360dp – 599dp width (standard & large 5"–7" Android phones)
  phone,

  /// 600dp – 839dp width (7"–10" tablets, unfolded foldables)
  tabletMedium,

  /// >= 840dp width (10"–15" large tablets, DeX, 4K UHD displays)
  tabletLarge,
}

class VaultResponsive {
  final BoxConstraints constraints;
  final Size screenSize;
  final Orientation orientation;

  const VaultResponsive._({
    required this.constraints,
    required this.screenSize,
    required this.orientation,
  });

  factory VaultResponsive.of(BuildContext context, [BoxConstraints? box]) {
    final size = MediaQuery.sizeOf(context);
    final effectiveConstraints = box ??
        BoxConstraints(
          maxWidth: size.width,
          maxHeight: size.height,
        );
    final effectiveWidth = effectiveConstraints.maxWidth.isFinite
        ? effectiveConstraints.maxWidth
        : size.width;
    final effectiveHeight = effectiveConstraints.maxHeight.isFinite
        ? effectiveConstraints.maxHeight
        : size.height;

    return VaultResponsive._(
      constraints: effectiveConstraints,
      screenSize: Size(effectiveWidth, effectiveHeight),
      orientation: effectiveWidth > effectiveHeight
          ? Orientation.landscape
          : Orientation.portrait,
    );
  }

  double get width => screenSize.width;
  double get height => screenSize.height;
  double get aspectRatio => height == 0 ? 1.0 : width / height;

  VaultDeviceTier get tier {
    if (width < 360 || height < 500) return VaultDeviceTier.compact;
    if (width < 600) return VaultDeviceTier.phone;
    if (width < 840) return VaultDeviceTier.tabletMedium;
    return VaultDeviceTier.tabletLarge;
  }

  bool get isCompact => tier == VaultDeviceTier.compact;
  bool get isPhone => tier == VaultDeviceTier.phone;
  bool get isTablet =>
      tier == VaultDeviceTier.tabletMedium || tier == VaultDeviceTier.tabletLarge;
  bool get isLargeTablet => tier == VaultDeviceTier.tabletLarge;
  bool get isLandscape => orientation == Orientation.landscape;

  /// True when side-by-side split layout fits comfortably (tablets or wide landscape)
  bool get useSplitLayout => width >= 720 && height >= 440;

  /// Responsive horizontal gutter
  double get horizontalPadding => switch (tier) {
        VaultDeviceTier.compact => 12.0,
        VaultDeviceTier.phone => 18.0,
        VaultDeviceTier.tabletMedium => 28.0,
        VaultDeviceTier.tabletLarge => 36.0,
      };

  /// Clamped scale factor for typography so QVGA never clips and 4K remains crisp
  double get fontScale => switch (tier) {
        VaultDeviceTier.compact => 0.88,
        VaultDeviceTier.phone => 1.0,
        VaultDeviceTier.tabletMedium => 1.06,
        VaultDeviceTier.tabletLarge => 1.12,
      };

  double sp(double base) => base * fontScale;

  /// Max readable content width for single-column forms & cards on wide tablets/4K
  double get maxContentWidth => switch (tier) {
        VaultDeviceTier.compact => width,
        VaultDeviceTier.phone => 520.0,
        VaultDeviceTier.tabletMedium => 640.0,
        VaultDeviceTier.tabletLarge => 980.0,
      };

  /// Number of grid columns for vault cards / audit tiles
  int get gridColumns {
    if (width >= 1100) return 3;
    if (width >= 640) return 2;
    return 1;
  }

  /// Clamped TextScaler wrapper to prevent OS accessibility font sizes from breaking QVGA
  static TextScaler clampedTextScaler(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final maxScale = width < 360 ? 1.05 : 1.25;
    return MediaQuery.textScalerOf(context).clamp(
      minScaleFactor: 0.85,
      maxScaleFactor: maxScale,
    );
  }
}