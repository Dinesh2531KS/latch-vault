import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/core/constants/vault_presets.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/domain/entities/vault_item_type.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/screens/add_edit_screen.dart';
import 'package:password_manager/presentation/screens/entry_detail_screen.dart';
import 'package:password_manager/presentation/widgets/brand_logo_badge.dart';

/// Opens a single entry directly into [EntryDetailScreen]
/// (gating Confidential Bank & PIN items behind biometric verification).
Future<void> openVaultEntrySecurely({
  required BuildContext context,
  required WidgetRef ref,
  required VaultEntry entry,
}) async {
  if (entry.requiresExtraAuth) {
    final bioService = ref.read(biometricServiceProvider);
    final bioAvailable = await bioService.isBiometricAvailable();
    if (bioAvailable) {
      final verified = await bioService.unlockWithBiometrics();
      if (verified == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              backgroundColor: VaultColors.alertCrimson,
              content: Text(
                'Biometric check required to view Confidential Banking item.',
                style: VaultTextStyles.body(13, color: Colors.white),
              ),
            ),
          );
        }
        return;
      }
    }
  }

  if (!context.mounted) return;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => EntryDetailScreen(initialEntry: entry),
    ),
  );
}

/// If [entries] has 1 item -> navigates directly to [EntryDetailScreen].
/// If [entries] has 2+ items under the same name -> opens bottom sheet to choose account.
Future<void> openVaultAccountGroup({
  required BuildContext context,
  required WidgetRef ref,
  required List<VaultEntry> entries,
  required Future<void> Function(String secret, String label) onCopySecret,
}) async {
  if (entries.isEmpty) return;
  if (entries.length == 1) {
    await openVaultEntrySecurely(
      context: context,
      ref: ref,
      entry: entries.first,
    );
    return;
  }

  final primary = entries.first;
  final preset = VaultPresets.matchByTitle(primary.title);

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: VaultColors.surface,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 540),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      final rx = VaultResponsive.of(sheetCtx);
      final compact = rx.isCompact;
      final badgeDim = compact ? 36.0 : 42.0;

      return MediaQuery(
        data: MediaQuery.of(sheetCtx).copyWith(
          textScaler: VaultResponsive.clampedTextScaler(sheetCtx),
        ),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: rx.height * 0.85),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                rx.horizontalPadding,
                compact ? 10 : 12,
                rx.horizontalPadding,
                compact ? 16 : 22,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: VaultColors.hairline,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 12 : 16),

                  // Sheet Header with Brand Logo + "+ Add" button
                  Row(
                    children: [
                      if (preset != null)
                        BrandLogoBadge(preset: preset, size: badgeDim)
                      else
                        Container(
                          width: badgeDim,
                          height: badgeDim,
                          decoration: BoxDecoration(
                            color: primary.type == VaultItemType.confidentialBank
                                ? VaultColors.softAmberBg
                                : VaultColors.softBlueBg,
                            borderRadius:
                                BorderRadius.circular(compact ? 10 : 12),
                          ),
                          child: Icon(
                            primary.type == VaultItemType.confidentialBank
                                ? LucideIcons.landmark
                                : primary.type == VaultItemType.secureNote
                                    ? LucideIcons.sticky_notes
                                    : LucideIcons.lock,
                            color: primary.type == VaultItemType.confidentialBank
                                ? VaultColors.alertAmber
                                : VaultColors.primaryBlue,
                            size: compact ? 18 : 20,
                          ),
                        ),
                      SizedBox(width: compact ? 10 : 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              primary.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VaultTextStyles.heading(rx.sp(16.5)),
                            ),
                            Text(
                              '${entries.length} saved accounts • Select one',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VaultTextStyles.body(
                                rx.sp(12),
                                color: VaultColors.inkSlate,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          final now = DateTime.now();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AddEditEntryScreen(
                                initialType: primary.type,
                                existingEntry: VaultEntry(
                                  id: '',
                                  type: primary.type,
                                  title: primary.title,
                                  folder: primary.folder,
                                  websiteUrl: primary.websiteUrl,
                                  createdAt: now,
                                  updatedAt: now,
                                ),
                              ),
                            ),
                          );
                        },
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 9 : 11,
                            vertical: compact ? 6 : 7,
                          ),
                          decoration: BoxDecoration(
                            color: VaultColors.softBlueBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.plus,
                                size: 14,
                                color: VaultColors.primaryBlue,
                              ),
                              if (!compact) ...[
                                const SizedBox(width: 4),
                                Text(
                                  'Add',
                                  style: VaultTextStyles.heading(
                                    rx.sp(12),
                                    color: VaultColors.primaryBlue,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: compact ? 12 : 16),

                  // Account List
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: entries.length,
                      separatorBuilder: (_, __) =>
                          SizedBox(height: compact ? 8 : 10),
                      itemBuilder: (_, idx) {
                        final item = entries[idx];
                        final subtitle = item.username.isNotEmpty
                            ? item.username
                            : (item.accountNumber?.isNotEmpty ?? false)
                                ? 'A/C ••••${item.accountNumber!.substring(item.accountNumber!.length > 4 ? item.accountNumber!.length - 4 : 0)}'
                                : item.folder;

                        return InkWell(
                          borderRadius: BorderRadius.circular(15),
                          onTap: () async {
                            Navigator.of(sheetCtx).pop();
                            await openVaultEntrySecurely(
                              context: context,
                              ref: ref,
                              entry: item,
                            );
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 10 : 14,
                              vertical: compact ? 10 : 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4F7FC),
                              borderRadius:
                                  BorderRadius.circular(compact ? 13 : 15),
                              border: Border.all(color: VaultColors.hairline),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: compact ? 28 : 34,
                                  height: compact ? 28 : 34,
                                  decoration: BoxDecoration(
                                    color: VaultColors.surface,
                                    borderRadius: BorderRadius.circular(
                                      compact ? 8 : 10,
                                    ),
                                    border:
                                        Border.all(color: VaultColors.hairline),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${idx + 1}',
                                      style: VaultTextStyles.mono(
                                        rx.sp(12.5),
                                        weight: FontWeight.w700,
                                        color: VaultColors.primaryBlue,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: compact ? 9 : 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              subtitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: VaultTextStyles.heading(
                                                rx.sp(14),
                                              ),
                                            ),
                                          ),
                                          if (item.isFavorite) ...[
                                            const SizedBox(width: 4),
                                            Icon(
                                              Icons.star_rounded,
                                              size: compact ? 13 : 15,
                                              color: VaultColors.alertAmber,
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.passwordHistory.isEmpty
                                            ? item.folder
                                            : '${item.folder} • ${item.passwordHistory.length} previous',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: VaultTextStyles.body(
                                          rx.sp(11.5),
                                          color: VaultColors.inkSlate,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!item.requiresExtraAuth &&
                                    item.password.isNotEmpty)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    padding: compact ? EdgeInsets.zero : null,
                                    constraints: compact
                                        ? const BoxConstraints(
                                            minWidth: 30,
                                            minHeight: 30,
                                          )
                                        : null,
                                    tooltip: 'Quick Copy Password',
                                    icon: Icon(
                                      LucideIcons.copy,
                                      size: compact ? 15 : 17,
                                      color: VaultColors.inkSlate,
                                    ),
                                    onPressed: () {
                                      Navigator.of(sheetCtx).pop();
                                      onCopySecret(item.password, item.title);
                                    },
                                  ),
                                if (!compact)
                                  Icon(
                                    LucideIcons.chevron_right,
                                    size: 18,
                                    color: VaultColors.inkSlate,
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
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