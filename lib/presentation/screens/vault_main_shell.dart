import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/presentation/provider/vault_filter_provider.dart';
import 'package:password_manager/presentation/provider/vault_session_provider.dart';
import 'package:password_manager/presentation/screens/tabs/generator_tab_view.dart';
import 'package:password_manager/presentation/screens/tabs/security_audit_tab_view.dart';
import 'package:password_manager/presentation/screens/tabs/vault_list_tab_view.dart';
import 'package:password_manager/presentation/screens/tabs/vault_settings_tab_view.dart';
import '../../core/theme/vault_theme.dart';
import '../widgets/vault_bottom_nav_bar.dart';

final activeNavTabProvider = StateProvider<int>((ref) => 0);

class VaultMainShell extends ConsumerWidget {
  const VaultMainShell({super.key});

  static const _tabs = [
    VaultListTabView(),
    GeneratorTabView(),
    SecurityAuditTabView(),
    VaultSettingsTabView(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTab = ref.watch(activeNavTabProvider);
    final audit = ref.watch(vaultAuditProvider);
    final rx = VaultResponsive.of(context);
    final compact = rx.isCompact;
    final useRail = rx.isTablet;

    final badgeDim = compact ? 32.0 : 38.0;

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: VaultResponsive.clampedTextScaler(context),
      ),
      child: Scaffold(
        backgroundColor: VaultColors.canvas,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: compact ? 48 : kToolbarHeight,
          titleSpacing: rx.horizontalPadding,
          title: Row(
            children: [
              Container(
                width: badgeDim,
                height: badgeDim,
                decoration: BoxDecoration(
                  color: VaultColors.activeBlue,
                  borderRadius: BorderRadius.circular(compact ? 9 : 11),
                ),
                child: Icon(
                  LucideIcons.shield,
                  color: Colors.white,
                  size: compact ? 18 : 21,
                ),
              ),
              SizedBox(width: compact ? 9 : 11),
              Expanded(
                child: Text(
                  'Latch',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VaultTextStyles.heading(rx.sp(16.5)),
                ),
              ),
              IconButton(
                visualDensity: compact ? VisualDensity.compact : null,
                tooltip: 'Lock Vault Immediately',
                onPressed: () =>
                    ref.read(vaultSessionProvider.notifier).lock(),
                icon: Icon(
                  LucideIcons.lock,
                  color: VaultColors.alertCrimson,
                  size: compact ? 19 : 22,
                ),
              ),
            ],
          ),
        ),
        body: useRail
            ? Row(
                children: [
                  _VaultNavigationRail(
                    rx: rx,
                    currentIndex: currentTab,
                    securityIssueCount: audit.totalIssues,
                    onTabSelected: (index) =>
                        ref.read(activeNavTabProvider.notifier).state = index,
                  ),
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: VaultColors.hairline,
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: rx.horizontalPadding,
                      ),
                      child: IndexedStack(
                        index: currentTab,
                        children: _tabs,
                      ),
                    ),
                  ),
                ],
              )
            : Padding(
                padding: EdgeInsets.symmetric(horizontal: rx.horizontalPadding),
                child: IndexedStack(
                  index: currentTab,
                  children: _tabs,
                ),
              ),
        bottomNavigationBar: useRail
            ? null
            : VaultBottomNavBar(
                currentIndex: currentTab,
                securityIssueCount: audit.totalIssues,
                onTabSelected: (index) =>
                    ref.read(activeNavTabProvider.notifier).state = index,
              ),
      ),
    );
  }
}

class _VaultNavigationRail extends StatelessWidget {
  final VaultResponsive rx;
  final int currentIndex;
  final int securityIssueCount;
  final ValueChanged<int> onTabSelected;

  const _VaultNavigationRail({
    required this.rx,
    required this.currentIndex,
    required this.securityIssueCount,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    final extended = rx.isLargeTablet;

    return NavigationRail(
      extended: extended,
      minWidth: 76,
      minExtendedWidth: 200,
      backgroundColor: VaultColors.surface,
      selectedIndex: currentIndex,
      onDestinationSelected: onTabSelected,
      useIndicator: true,
      indicatorColor: VaultColors.softBlueBg,
      labelType:
          extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
      selectedLabelTextStyle: VaultTextStyles.heading(
        rx.sp(12.5),
        color: VaultColors.primaryBlue,
      ),
      unselectedLabelTextStyle: VaultTextStyles.body(
        rx.sp(12.5),
        color: VaultColors.inkSlate,
      ),
      destinations: [
        NavigationRailDestination(
          icon: Icon(LucideIcons.shield_check, color: VaultColors.inkSlate),
          selectedIcon:
              Icon(LucideIcons.shield_check, color: VaultColors.primaryBlue),
          label: const Text('Vault'),
        ),
        NavigationRailDestination(
          icon: Icon(LucideIcons.sparkles, color: VaultColors.inkSlate),
          selectedIcon:
              Icon(LucideIcons.sparkles, color: VaultColors.primaryBlue),
          label: const Text('Generator'),
        ),
        NavigationRailDestination(
          icon: _AuditBadgeIcon(
            count: securityIssueCount,
            selected: false,
          ),
          selectedIcon: _AuditBadgeIcon(
            count: securityIssueCount,
            selected: true,
          ),
          label: const Text('Audit'),
        ),
        NavigationRailDestination(
          icon: Icon(LucideIcons.settings, color: VaultColors.inkSlate),
          selectedIcon:
              Icon(LucideIcons.settings, color: VaultColors.primaryBlue),
          label: const Text('Settings'),
        ),
      ],
    );
  }
}

class _AuditBadgeIcon extends StatelessWidget {
  final int count;
  final bool selected;

  const _AuditBadgeIcon({
    required this.count,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      LucideIcons.shield_x,
      color: selected ? VaultColors.primaryBlue : VaultColors.inkSlate,
    );

    if (count <= 0) return icon;

    return Badge(
      backgroundColor: VaultColors.alertCrimson,
      label: Text(
        count > 99 ? '99+' : '$count',
        style: VaultTextStyles.heading(9.5, color: Colors.white),
      ),
      child: icon,
    );
  }
}