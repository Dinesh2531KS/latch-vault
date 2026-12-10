import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import '../../core/theme/vault_theme.dart';

class VaultBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final int securityIssueCount;
  final ValueChanged<int> onTabSelected;

  const VaultBottomNavBar({
    super.key,
    required this.currentIndex,
    this.securityIssueCount = 0,
    required this.onTabSelected,
  });

  static const _navItems = [
    (
      icon: LucideIcons.folder,
      activeIcon: LucideIcons.folder_closed,
      label: 'Vault',
    ),
    (
      icon: LucideIcons.dice_5,
      activeIcon: LucideIcons.dice_6,
      label: 'Generator',
    ),
    (
      icon: LucideIcons.shield,
      activeIcon: LucideIcons.shield_check,
      label: 'Security',
    ),
    (
      icon: LucideIcons.settings,
      activeIcon: LucideIcons.settings,
      label: 'Settings',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final rx = VaultResponsive.of(context);
    final compact = rx.isCompact;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 6 : 12,
        0,
        compact ? 6 : 12,
        bottomInset > 0 ? bottomInset : (compact ? 6 : 10),
      ),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        border: Border(
          top: BorderSide(color: VaultColors.hairline, width: 1.1),
        ),
      ),
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Row(
            children: List.generate(_navItems.length, (index) {
              final item = _navItems[index];
              final isSelected = currentIndex == index;
              final color =
                  isSelected ? VaultColors.primaryBlue : VaultColors.inkSlate;
              final showBadge = index == 2 && securityIssueCount > 0;

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (currentIndex != index) {
                      HapticFeedback.selectionClick();
                      onTabSelected(index);
                    }
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Animated Top Indicator Bar
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        height: compact ? 2.5 : 3,
                        width: isSelected ? (compact ? 20 : 28) : 0,
                        margin: EdgeInsets.only(bottom: compact ? 6 : 8),
                        decoration: BoxDecoration(
                          color: VaultColors.primaryBlue,
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(4),
                          ),
                        ),
                      ),

                      // Icon + Optional Security Alert Dot
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AnimatedScale(
                            scale: isSelected ? 1.08 : 1.0,
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutBack,
                            child: Icon(
                              isSelected ? item.activeIcon : item.icon,
                              size: compact ? 19 : 22,
                              color: color,
                            ),
                          ),
                          if (showBadge)
                            Positioned(
                              right: compact ? -5 : -6,
                              top: -3,
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: compact ? 3.5 : 4.5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: VaultColors.alertAmber,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: VaultColors.surface,
                                    width: 1.4,
                                  ),
                                ),
                                child: Text(
                                  securityIssueCount > 99
                                      ? '99+'
                                      : '$securityIssueCount',
                                  style: VaultTextStyles.mono(
                                    rx.sp(9),
                                    weight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),

                      SizedBox(height: compact ? 3 : 4),

                      // Label
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 180),
                        style: VaultTextStyles.heading(
                          rx.sp(11.5),
                          weight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: color,
                        ),
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}