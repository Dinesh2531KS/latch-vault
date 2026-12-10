import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/domain/entities/vault_item_type.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/provider/vault_expiry_provider.dart';
import 'package:password_manager/presentation/provider/vault_filter_provider.dart';
import '../../../core/theme/vault_theme.dart';
import '../../widgets/confidential_detail_sheet.dart';

class SecurityAuditTabView extends ConsumerWidget {
  const SecurityAuditTabView({super.key});

  Future<void> _rotateNow(
    BuildContext context,
    WidgetRef ref,
    VaultEntry entry,
  ) async {
    if (entry.type == VaultItemType.secureNote) {
      openVaultEntrySecurely(context: context, ref: ref, entry: entry);
      return;
    }

    final generated = ref.read(passwordGeneratorProvider).generate(
          length: 16,
          includeUppercase: true,
          includeLowercase: true,
          includeNumbers: true,
          includeSymbols: true,
        );

    await ref.read(vaultRotationControllerProvider).rotateEntryPassword(
          entry: entry,
          newPassword: generated,
        );
    await ref.read(clipboardSecurityProvider).copySensitiveText(generated);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Rotated ${entry.title} & copied new password • Next alert in ${entry.rotationDays}d',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audit = ref.watch(vaultAuditProvider);
    final expiry = ref.watch(vaultExpiryProvider);
    final totalAllIssues = audit.totalIssues + expiry.actionRequiredCount;

    return LayoutBuilder(
      builder: (context, constraints) {
        final rx = VaultResponsive.of(context, constraints);
        final compact = rx.isCompact;
        final cols = rx.gridColumns;

        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: rx.maxContentWidth),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.only(
              top: compact ? 4 : 8,
              bottom: compact ? 20 : 28,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Security Check',
                  style: VaultTextStyles.heading(rx.sp(19)),
                ),
                SizedBox(height: compact ? 12 : 16),
                if (totalAllIssues == 0)
                  _buildHealthyEmptyCard(rx)
                else ...[
                  if (expiry.expiredEntries.isNotEmpty) ...[
                    _AuditSectionHeader(
                      title:
                          'EXPIRED CREDENTIALS (${expiry.expiredEntries.length})',
                      color: VaultColors.alertCrimson,
                      fontSize: rx.sp(11.5),
                    ),
                    _buildResponsiveIssueList(
                      rx: rx,
                      cols: cols,
                      entries: expiry.expiredEntries,
                      badgeBuilder: (e) => e.expiryBadgeLabel,
                      badgeColor: VaultColors.alertCrimson,
                      badgeBg: VaultColors.softCrimsonBg,
                      actionLabel: 'Rotate',
                      onFix: (entry) => _rotateNow(context, ref, entry),
                    ),
                    SizedBox(height: compact ? 10 : 14),
                  ],
                  if (expiry.expiringSoonEntries.isNotEmpty) ...[
                    _AuditSectionHeader(
                      title:
                          'EXPIRING SOON (${expiry.expiringSoonEntries.length})',
                      color: VaultColors.alertAmber,
                      fontSize: rx.sp(11.5),
                    ),
                    _buildResponsiveIssueList(
                      rx: rx,
                      cols: cols,
                      entries: expiry.expiringSoonEntries,
                      badgeBuilder: (e) => e.expiryBadgeLabel,
                      badgeColor: VaultColors.alertAmber,
                      badgeBg: VaultColors.softAmberBg,
                      actionLabel: 'Rotate',
                      onFix: (entry) => _rotateNow(context, ref, entry),
                    ),
                    SizedBox(height: compact ? 10 : 14),
                  ],
                  if (audit.weakEntries.isNotEmpty) ...[
                    _AuditSectionHeader(
                      title:
                          'WEAK OR SHORT PASSWORDS (${audit.weakEntries.length})',
                      color: VaultColors.alertCrimson,
                      fontSize: rx.sp(11.5),
                    ),
                    _buildResponsiveIssueList(
                      rx: rx,
                      cols: cols,
                      entries: audit.weakEntries,
                      badgeBuilder: (_) => 'Weak',
                      badgeColor: VaultColors.alertCrimson,
                      badgeBg: VaultColors.softCrimsonBg,
                      actionLabel: 'Fix',
                      onFix: (entry) => openVaultEntrySecurely(
                        context: context,
                        ref: ref,
                        entry: entry,
                      ),
                    ),
                    SizedBox(height: compact ? 10 : 14),
                  ],
                  if (audit.reusedEntries.isNotEmpty) ...[
                    _AuditSectionHeader(
                      title:
                          'REUSED PASSWORDS (${audit.reusedEntries.length})',
                      color: VaultColors.alertAmber,
                      fontSize: rx.sp(11.5),
                    ),
                    _buildResponsiveIssueList(
                      rx: rx,
                      cols: cols,
                      entries: audit.reusedEntries,
                      badgeBuilder: (_) => 'Reused',
                      badgeColor: VaultColors.alertAmber,
                      badgeBg: VaultColors.softAmberBg,
                      actionLabel: 'Fix',
                      onFix: (entry) => openVaultEntrySecurely(
                        context: context,
                        ref: ref,
                        entry: entry,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHealthyEmptyCard(VaultResponsive rx) {
    final compact = rx.isCompact;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 18 : 26),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline),
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(compact ? 11 : 14),
            decoration: BoxDecoration(
              color: VaultColors.softTealBg,
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.check,
              color: VaultColors.cipherTeal,
              size: compact ? 26 : 32,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'All Credentials Strong & Up to Date',
            textAlign: TextAlign.center,
            style: VaultTextStyles.heading(rx.sp(16)),
          ),
          const SizedBox(height: 4),
          Text(
            'No expired, weak, or reused passwords detected across your vault.',
            textAlign: TextAlign.center,
            style: VaultTextStyles.body(
              rx.sp(13),
              color: VaultColors.inkSlate,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResponsiveIssueList({
    required VaultResponsive rx,
    required int cols,
    required List<VaultEntry> entries,
    required String Function(VaultEntry entry) badgeBuilder,
    required Color badgeColor,
    required Color badgeBg,
    required String actionLabel,
    required void Function(VaultEntry entry) onFix,
  }) {
    if (cols == 1) {
      return Column(
        children: entries
            .map(
              (entry) => _AuditItemTile(
                rx: rx,
                entry: entry,
                badgeText: badgeBuilder(entry),
                badgeColor: badgeColor,
                badgeBg: badgeBg,
                actionLabel: actionLabel,
                onFix: () => onFix(entry),
              ),
            )
            .toList(),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 74,
      ),
      itemBuilder: (_, idx) {
        final entry = entries[idx];
        return _AuditItemTile(
          rx: rx,
          entry: entry,
          badgeText: badgeBuilder(entry),
          badgeColor: badgeColor,
          badgeBg: badgeBg,
          actionLabel: actionLabel,
          removeBottomMargin: true,
          onFix: () => onFix(entry),
        );
      },
    );
  }
}

class _AuditSectionHeader extends StatelessWidget {
  final String title;
  final Color color;
  final double fontSize;

  const _AuditSectionHeader({
    required this.title,
    required this.color,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: VaultTextStyles.mono(
          fontSize,
          weight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _AuditItemTile extends StatelessWidget {
  final VaultResponsive rx;
  final VaultEntry entry;
  final String badgeText;
  final Color badgeColor;
  final Color badgeBg;
  final String actionLabel;
  final VoidCallback onFix;
  final bool removeBottomMargin;

  const _AuditItemTile({
    required this.rx,
    required this.entry,
    required this.badgeText,
    required this.badgeColor,
    required this.badgeBg,
    required this.actionLabel,
    required this.onFix,
    this.removeBottomMargin = false,
  });

  @override
  Widget build(BuildContext context) {
    final compact = rx.isCompact;

    return Container(
      margin: EdgeInsets.only(bottom: removeBottomMargin ? 0 : 10),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 9 : 12,
      ),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 13 : 16),
        border: Border.all(color: VaultColors.hairline),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VaultTextStyles.heading(rx.sp(15)),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.username.isEmpty ? entry.folder : entry.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VaultTextStyles.body(
                    rx.sp(12.5),
                    color: VaultColors.inkSlate,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: compact ? 6 : 8),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 6 : 8,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              badgeText,
              style: VaultTextStyles.heading(rx.sp(11), color: badgeColor),
            ),
          ),
          SizedBox(width: compact ? 4 : 8),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              minimumSize: Size(compact ? 40 : 48, 36),
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10),
            ),
            onPressed: onFix,
            child: Text(
              actionLabel,
              style: VaultTextStyles.heading(
                rx.sp(13),
                color: VaultColors.primaryBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}