import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/core/constants/vault_presets.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/domain/entities/vault_item_type.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/provider/vault_session_provider.dart';
import 'package:password_manager/presentation/screens/add_edit_screen.dart';
import 'package:password_manager/presentation/widgets/brand_logo_badge.dart';
import 'package:password_manager/presentation/widgets/password_history_card.dart';

class EntryDetailScreen extends ConsumerStatefulWidget {
  final VaultEntry initialEntry;

  const EntryDetailScreen({
    super.key,
    required this.initialEntry,
  });

  @override
  ConsumerState<EntryDetailScreen> createState() => _EntryDetailScreenState();
}

class _EntryDetailScreenState extends ConsumerState<EntryDetailScreen> {
  bool _obscurePassword = true;
  bool _obscurePin = true;

  Future<void> _copySecret(String text, String label) async {
    if (text.isEmpty) return;
    await ref.read(clipboardSecurityProvider).copySensitiveText(text);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(LucideIcons.timer, color: Color(0xFF47CD89), size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Copied $label • Auto-wipes in 30s'),
              ),
            ],
          ),
        ),
      );
  }

  Future<void> _confirmAndDelete(VaultEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: VaultColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: VaultColors.softCrimsonBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  LucideIcons.trash,
                  size: 18,
                  color: VaultColors.alertCrimson,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Delete Account?',
                  style: VaultTextStyles.heading(16),
                ),
              ),
            ],
          ),
          content: Text(
            entry.username.isNotEmpty
                ? 'Permanently delete "${entry.title}" (${entry.username}) and its password history from your encrypted vault? This cannot be undone.'
                : 'Permanently delete "${entry.title}" and its password history from your encrypted vault? This cannot be undone.',
            style: VaultTextStyles.body(13, color: VaultColors.inkSlate),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text(
                'Cancel',
                style: VaultTextStyles.heading(
                  13.5,
                  color: VaultColors.inkSlate,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: VaultColors.alertCrimson,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: Text(
                'Delete',
                style: VaultTextStyles.heading(13.5, color: Colors.white),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    await ref.read(vaultSessionProvider.notifier).deleteEntry(entry.id);

    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                LucideIcons.trash,
                color: VaultColors.alertCrimson,
                size: 17,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Deleted "${entry.title}" from vault'),
              ),
            ],
          ),
        ),
      );
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final screenRx = VaultResponsive.of(context);
    final compactAppBar = screenRx.isCompact;

    final session = ref.watch(vaultSessionProvider);
    final entry = session.entries.firstWhere(
      (e) => e.id == widget.initialEntry.id,
      orElse: () => widget.initialEntry,
    );

    final preset = VaultPresets.matchByTitle(entry.title);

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
          leadingWidth: compactAppBar ? 38 : 44,
          leading: IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(
              LucideIcons.arrow_left,
              size: compactAppBar ? 20 : 22,
              color: VaultColors.inkDark,
            ),
          ),
          titleSpacing: compactAppBar ? 4 : 8,
          title: Text(
            entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VaultTextStyles.heading(
              screenRx.sp(17.5),
              weight: FontWeight.w600,
            ),
          ),
          actions: [
            IconButton(
              visualDensity: compactAppBar ? VisualDensity.compact : null,
              padding: compactAppBar ? EdgeInsets.zero : null,
              constraints: compactAppBar
                  ? const BoxConstraints(minWidth: 32, minHeight: 32)
                  : null,
              tooltip: 'Lock Vault',
              onPressed: () {
                ref.read(vaultSessionProvider.notifier).lock();
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
              icon: Icon(
                LucideIcons.lock,
                color: VaultColors.alertCrimson,
                size: compactAppBar ? 18 : 21,
              ),
            ),
            IconButton(
              visualDensity: compactAppBar ? VisualDensity.compact : null,
              padding: compactAppBar ? EdgeInsets.zero : null,
              constraints: compactAppBar
                  ? const BoxConstraints(minWidth: 32, minHeight: 32)
                  : null,
              tooltip: 'Delete Entry',
              onPressed: () => _confirmAndDelete(entry),
              icon: Icon(
                LucideIcons.trash,
                size: compactAppBar ? 17 : 19,
                color: VaultColors.inkSlate,
              ),
            ),
            Padding(
              padding: EdgeInsets.only(
                right: compactAppBar ? 8 : 12,
                left: compactAppBar ? 2 : 4,
              ),
              child: GestureDetector(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AddEditEntryScreen(existingEntry: entry),
                    ),
                  );
                },
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compactAppBar ? 10 : 16,
                    vertical: compactAppBar ? 7 : 9,
                  ),
                  decoration: BoxDecoration(
                    color: VaultColors.primaryBlue,
                    borderRadius: BorderRadius.circular(compactAppBar ? 10 : 13),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.pencil,
                        size: 14,
                        color: Colors.white,
                      ),
                      if (!compactAppBar) ...[
                        const SizedBox(width: 6),
                        Text(
                          'Edit',
                          style: VaultTextStyles.heading(
                            screenRx.sp(13.5),
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final rx = VaultResponsive.of(context, constraints);
              final isNote = entry.type == VaultItemType.secureNote;
              final hasNotes = entry.notes != null && entry.notes!.isNotEmpty;
              final hasHistory =
                  !isNote && entry.passwordHistory.isNotEmpty;
              final useSplit = rx.useSplitLayout && !isNote;

              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isNote && rx.isTablet ? 680 : rx.maxContentWidth,
                  ),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      rx.horizontalPadding,
                      rx.isCompact ? 4 : 6,
                      rx.horizontalPadding,
                      rx.isCompact ? 20 : 28,
                    ),
                    child: useSplit
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 5,
                                child: Column(
                                  children: [
                                    _buildIdentityCard(rx, entry, preset),
                                    if (hasHistory) ...[
                                      const SizedBox(height: 14),
                                      PasswordHistoryCard(
                                        history: entry.passwordHistory,
                                        onCopy: _copySecret,
                                      ),
                                    ],
                                    if (hasNotes) ...[
                                      const SizedBox(height: 14),
                                      _buildNotesCard(rx, entry),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                flex: 6,
                                child: _buildCredentialsCard(rx, entry),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildIdentityCard(rx, entry, preset),
                              SizedBox(height: rx.isCompact ? 10 : 14),
                              if (!isNote) ...[
                                _buildCredentialsCard(rx, entry),
                                SizedBox(height: rx.isCompact ? 10 : 14),
                              ],
                              if (hasHistory) ...[
                                PasswordHistoryCard(
                                  history: entry.passwordHistory,
                                  onCopy: _copySecret,
                                ),
                                SizedBox(height: rx.isCompact ? 10 : 14),
                              ],
                              if (hasNotes) _buildNotesCard(rx, entry),
                            ],
                          ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildIdentityCard(
    VaultResponsive rx,
    VaultEntry entry,
    VaultPreset? preset,
  ) {
    final compact = rx.isCompact;
    final badgeDim = compact ? 42.0 : 50.0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline, width: 1.1),
      ),
      child: Row(
        children: [
          if (preset != null)
            BrandLogoBadge(preset: preset, size: badgeDim)
          else
            Container(
              width: badgeDim,
              height: badgeDim,
              decoration: BoxDecoration(
                color: entry.type == VaultItemType.confidentialBank
                    ? VaultColors.softAmberBg
                    : VaultColors.softBlueBg,
                borderRadius: BorderRadius.circular(compact ? 11 : 14),
              ),
              child: Icon(
                entry.type == VaultItemType.confidentialBank
                    ? LucideIcons.landmark
                    : entry.type == VaultItemType.secureNote
                        ? LucideIcons.sticky_notes
                        : LucideIcons.lock,
                color: entry.type == VaultItemType.confidentialBank
                    ? VaultColors.alertAmber
                    : VaultColors.primaryBlue,
                size: compact ? 20 : 24,
              ),
            ),
          SizedBox(width: compact ? 10 : 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: VaultTextStyles.heading(rx.sp(17)),
                      ),
                    ),
                    if (entry.isFavorite) ...[
                      const SizedBox(width: 5),
                      Icon(
                        Icons.star_rounded,
                        size: compact ? 16 : 18,
                        color: VaultColors.alertAmber,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: VaultColors.softBlueBg,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        entry.folder,
                        style: VaultTextStyles.heading(
                          rx.sp(11),
                          color: VaultColors.primaryBlue,
                        ),
                      ),
                    ),
                    Text(
                      'Updated ${_formatDate(entry.updatedAt)}',
                      style: VaultTextStyles.body(
                        rx.sp(11.5),
                        color: VaultColors.inkSlate,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCredentialsCard(VaultResponsive rx, VaultEntry entry) {
    final compact = rx.isCompact;
    final dividerHeight = compact ? 18.0 : 22.0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (entry.username.isNotEmpty) ...[
            _DetailFieldRow(
              rx: rx,
              label: entry.type == VaultItemType.confidentialBank
                  ? 'Customer ID / NetBanking User'
                  : 'Username / Email',
              value: entry.username,
              onCopy: () => _copySecret(entry.username, 'username'),
            ),
            if (entry.password.isNotEmpty || (entry.pin?.isNotEmpty ?? false))
              Divider(height: dividerHeight, color: VaultColors.hairline),
          ],
          if (entry.password.isNotEmpty) ...[
            _DetailFieldRow(
              rx: rx,
              label: entry.type == VaultItemType.confidentialBank
                  ? 'NetBanking / Login Password'
                  : 'Current Password',
              value: _obscurePassword ? '••••••••••••••••' : entry.password,
              isMonospace: true,
              strength: entry.strength,
              onToggleReveal: () => setState(
                () => _obscurePassword = !_obscurePassword,
              ),
              isRevealed: !_obscurePassword,
              onCopy: () => _copySecret(entry.password, 'password'),
            ),
          ],
          if (entry.type == VaultItemType.confidentialBank) ...[
            if (entry.pin != null && entry.pin!.isNotEmpty) ...[
              Divider(height: dividerHeight, color: VaultColors.hairline),
              _DetailFieldRow(
                rx: rx,
                label: 'ATM / UPI / Transaction PIN',
                value: _obscurePin ? '••••••' : entry.pin!,
                isMonospace: true,
                isRevealed: !_obscurePin,
                onToggleReveal: () => setState(() => _obscurePin = !_obscurePin),
                onCopy: () => _copySecret(entry.pin!, 'PIN'),
              ),
            ],
            if (entry.accountNumber != null &&
                entry.accountNumber!.isNotEmpty) ...[
              Divider(height: dividerHeight, color: VaultColors.hairline),
              _DetailFieldRow(
                rx: rx,
                label: 'Account / Card No.',
                value: entry.accountNumber!,
                isMonospace: true,
                onCopy: () => _copySecret(
                  entry.accountNumber!,
                  'account number',
                ),
              ),
            ],
            if (entry.routingCode != null &&
                entry.routingCode!.isNotEmpty) ...[
              Divider(height: dividerHeight, color: VaultColors.hairline),
              _DetailFieldRow(
                rx: rx,
                label: 'IFSC / SWIFT',
                value: entry.routingCode!,
                isMonospace: true,
                onCopy: () => _copySecret(entry.routingCode!, 'IFSC / SWIFT'),
              ),
            ],
          ],
          if (entry.type == VaultItemType.login &&
              entry.websiteUrl != null &&
              entry.websiteUrl!.isNotEmpty) ...[
            Divider(height: dividerHeight, color: VaultColors.hairline),
            _DetailFieldRow(
              rx: rx,
              label: 'Website / Domain',
              value: entry.websiteUrl!,
              onCopy: () => _copySecret(entry.websiteUrl!, 'URL'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNotesCard(VaultResponsive rx, VaultEntry entry) {
    final compact = rx.isCompact;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.file_text,
                size: compact ? 15 : 16,
                color: VaultColors.inkSlate,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  entry.type == VaultItemType.secureNote
                      ? 'Encrypted Note Content'
                      : 'Secure Notes & Recovery Codes',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VaultTextStyles.heading(rx.sp(13.5)),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  LucideIcons.copy,
                  size: compact ? 16 : 17,
                  color: VaultColors.inkSlate,
                ),
                onPressed: () => _copySecret(entry.notes!, 'note'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(compact ? 10 : 13),
            decoration: BoxDecoration(
              color: VaultColors.inputFill,
              borderRadius: BorderRadius.circular(compact ? 11 : 13),
            ),
            child: SelectableText(
              entry.notes!,
              style: VaultTextStyles.body(rx.sp(13.5)),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailFieldRow extends StatelessWidget {
  final VaultResponsive rx;
  final String label;
  final String value;
  final bool isMonospace;
  final bool? isRevealed;
  final PasswordStrength? strength;
  final VoidCallback? onToggleReveal;
  final VoidCallback onCopy;

  const _DetailFieldRow({
    required this.rx,
    required this.label,
    required this.value,
    this.isMonospace = false,
    this.isRevealed,
    this.strength,
    this.onToggleReveal,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final compact = rx.isCompact;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VaultTextStyles.body(
                        rx.sp(12),
                        color: VaultColors.inkSlate,
                      ),
                    ),
                  ),
                  if (strength != null &&
                      strength != PasswordStrength.notApplicable) ...[
                    const SizedBox(width: 6),
                    _MiniStrengthTag(strength: strength!),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              SelectableText(
                value,
                style: isMonospace
                    ? VaultTextStyles.mono(rx.sp(14.5), weight: FontWeight.w600)
                    : VaultTextStyles.heading(
                        rx.sp(14.5),
                        weight: FontWeight.w600,
                      ),
              ),
            ],
          ),
        ),
        if (onToggleReveal != null)
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: compact ? EdgeInsets.zero : null,
            constraints: compact
                ? const BoxConstraints(minWidth: 32, minHeight: 32)
                : null,
            icon: Icon(
              (isRevealed ?? false)
                  ? LucideIcons.eye_closed
                  : LucideIcons.eye,
              size: compact ? 17 : 19,
              color: VaultColors.inkSlate,
            ),
            onPressed: onToggleReveal,
          ),
        IconButton(
          visualDensity: VisualDensity.compact,
          padding: compact ? EdgeInsets.zero : null,
          constraints: compact
              ? const BoxConstraints(minWidth: 32, minHeight: 32)
              : null,
          icon: Icon(
            LucideIcons.copy,
            size: compact ? 16 : 18,
            color: VaultColors.primaryBlue,
          ),
          onPressed: onCopy,
        ),
      ],
    );
  }
}

class _MiniStrengthTag extends StatelessWidget {
  final PasswordStrength strength;
  const _MiniStrengthTag({required this.strength});

  @override
  Widget build(BuildContext context) {
    final (text, color, bg) = switch (strength) {
      PasswordStrength.weak => (
          'Weak',
          VaultColors.alertCrimson,
          VaultColors.softCrimsonBg
        ),
      PasswordStrength.fair => (
          'Fair',
          VaultColors.alertAmber,
          VaultColors.softAmberBg
        ),
      _ => ('Strong', VaultColors.cipherTeal, VaultColors.softTealBg),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: VaultTextStyles.heading(10.5, color: color),
      ),
    );
  }
}