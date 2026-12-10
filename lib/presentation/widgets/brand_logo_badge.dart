import 'package:flutter/material.dart';
import 'package:password_manager/core/constants/vault_presets.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';

class BrandLogoBadge extends StatelessWidget {
  final VaultPreset preset;
  final double size;
  final bool responsive;

  const BrandLogoBadge({
    super.key,
    required this.preset,
    this.size = 38,
    this.responsive = true,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveSize = responsive ? _resolveSize(context, size) : size;
    final radius = effectiveSize * 0.27;
    final innerRadius = (radius - 1.0).clamp(0.0, double.infinity);
    final innerPadding = (effectiveSize * 0.065).clamp(1.5, 4.0);

    return Container(
      width: effectiveSize,
      height: effectiveSize,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: VaultColors.hairline,
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(innerRadius),
        child: Padding(
          padding: EdgeInsets.all(innerPadding),
          child: Image.asset(
            preset.assetPath,
            width: effectiveSize,
            height: effectiveSize,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            errorBuilder: (_, __, ___) => Container(
              color: preset.fallbackBg,
              child: Center(
                child: Text(
                  preset.name.isNotEmpty ? preset.name[0].toUpperCase() : '?',
                  style: VaultTextStyles.heading(
                    effectiveSize * 0.4,
                    weight: FontWeight.w700,
                    color: preset.fallbackFg,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _resolveSize(BuildContext context, double baseSize) {
    final rx = VaultResponsive.of(context);
    return switch (rx.tier) {
      VaultDeviceTier.compact => baseSize * 0.86,
      VaultDeviceTier.phone => baseSize,
      VaultDeviceTier.tabletMedium => baseSize * 1.04,
      VaultDeviceTier.tabletLarge => baseSize * 1.08,
    };
  }
}