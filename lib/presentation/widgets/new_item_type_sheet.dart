import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/presentation/screens/add_edit_screen.dart';
import '../../core/theme/vault_theme.dart';
import '../../domain/entities/vault_item_type.dart';

Future<void> showNewVaultItemPicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (ctx) {
      final rx = VaultResponsive.of(ctx);
      final compact = rx.isCompact;

      return MediaQuery(
        data: MediaQuery.of(ctx).copyWith(
          textScaler: VaultResponsive.clampedTextScaler(ctx),
        ),
        child: Container(
          constraints: BoxConstraints(maxHeight: rx.height * 0.85),
          decoration: BoxDecoration(
            color: VaultColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: VaultColors.hairline)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                rx.horizontalPadding,
                compact ? 12 : 14,
                rx.horizontalPadding,
                compact ? 18 : 28,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: EdgeInsets.only(bottom: compact ? 12 : 16),
                      decoration: BoxDecoration(
                        color: VaultColors.hairline,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Text(
                    'Encrypt New Item',
                    style: VaultTextStyles.heading(rx.sp(17.5)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose what type of secret to store',
                    style: VaultTextStyles.body(
                      rx.sp(13),
                      color: VaultColors.inkSlate,
                    ),
                  ),
                  SizedBox(height: compact ? 12 : 16),
                  _TypeOptionTile(
                    rx: rx,
                    icon: LucideIcons.key,
                    iconBg: VaultColors.softBlueBg,
                    iconColor: VaultColors.primaryBlue,
                    title: 'Login & Password',
                    subtitle: 'Google, Microsoft, Netflix, apps & websites',
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AddEditEntryScreen(
                            initialType: VaultItemType.login,
                          ),
                        ),
                      );
                    },
                  ),
                  SizedBox(height: compact ? 8 : 10),
                  _TypeOptionTile(
                    rx: rx,
                    icon: LucideIcons.banknote,
                    iconBg: VaultColors.softAmberBg,
                    iconColor: VaultColors.alertAmber,
                    title: 'Confidential Bank & PIN',
                    subtitle:
                        'NetBanking passwords, ATM/UPI PINs, IFSC & account IDs',
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AddEditEntryScreen(
                            initialType: VaultItemType.confidentialBank,
                          ),
                        ),
                      );
                    },
                  ),
                  SizedBox(height: compact ? 8 : 10),
                  _TypeOptionTile(
                    rx: rx,
                    icon: LucideIcons.sticky_notes,
                    iconBg: VaultColors.softTealBg,
                    iconColor: VaultColors.cipherTeal,
                    title: 'Secure Note',
                    subtitle:
                        'Recovery codes, private documents & personal notes',
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AddEditEntryScreen(
                            initialType: VaultItemType.secureNote,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _TypeOptionTile extends StatelessWidget {
  final VaultResponsive rx;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _TypeOptionTile({
    required this.rx,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final compact = rx.isCompact;
    final badgeDim = compact ? 36.0 : 44.0;

    return InkWell(
      borderRadius: BorderRadius.circular(compact ? 13 : 16),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(compact ? 10 : 14),
        decoration: BoxDecoration(
          color: VaultColors.canvas,
          borderRadius: BorderRadius.circular(compact ? 13 : 16),
          border: Border.all(color: VaultColors.hairline),
        ),
        child: Row(
          children: [
            Container(
              width: badgeDim,
              height: badgeDim,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(compact ? 10 : 12),
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: compact ? 18 : 22,
              ),
            ),
            SizedBox(width: compact ? 10 : 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VaultTextStyles.heading(rx.sp(14.5)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: VaultTextStyles.body(
                      rx.sp(12),
                      color: VaultColors.inkSlate,
                    ),
                  ),
                ],
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: VaultColors.inkSlate,
              ),
            ],
          ],
        ),
      ),
    );
  }
}