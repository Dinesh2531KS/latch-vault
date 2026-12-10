import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:password_manager/core/constants/vault_presets.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/domain/entities/vault_item_type.dart';
import 'package:password_manager/presentation/widgets/brand_logo_badge.dart';

class VaultEntryCard extends StatefulWidget {
  final VaultEntry entry;
  final VoidCallback onTap;
  final Future<void> Function(String secret, String label) onCopySecret;
  final double? bottomMargin;

  const VaultEntryCard({
    super.key,
    required this.entry,
    required this.onTap,
    required this.onCopySecret,
    this.bottomMargin,
  });

  @override
  State<VaultEntryCard> createState() => _VaultEntryCardState();
}

class _VaultEntryCardState extends State<VaultEntryCard> {
  Timer? _countdownTimer;
  int _secondsRemaining = 0;

  void _handleTimedCopy(String secret, String label) async {
    if (secret.isEmpty) return;
    await widget.onCopySecret(secret, label);
    _countdownTimer?.cancel();
    setState(() => _secondsRemaining = 30);

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  String get _subtitle {
    final e = widget.entry;
    switch (e.type) {
      case VaultItemType.confidentialBank:
        if (e.accountNumber != null && e.accountNumber!.length >= 4) {
          final last4 = e.accountNumber!.substring(e.accountNumber!.length - 4);
          return '${e.folder} • A/C ••••$last4';
        }
        return e.username.isNotEmpty ? '${e.folder} • ${e.username}' : e.folder;
      case VaultItemType.secureNote:
        return '${e.folder} • Encrypted Note';
      case VaultItemType.login:
        return e.username.isNotEmpty ? e.username : e.folder;
    }
  }

  _BadgeStyle _resolveFallbackStyle(VaultEntry entry) {
    if (entry.type == VaultItemType.confidentialBank) {
      return _BadgeStyle(
        bg: VaultColors.softAmberBg,
        fg: VaultColors.alertAmber,
        icon: LucideIcons.landmark,
      );
    }
    if (entry.type == VaultItemType.secureNote) {
      return _BadgeStyle(
        bg: VaultColors.softTealBg,
        fg: VaultColors.cipherTeal,
        icon: LucideIcons.file_text,
      );
    }

    final initial = entry.title.isNotEmpty ? entry.title[0].toUpperCase() : '?';
    return _BadgeStyle(
      bg: VaultColors.softBlueBg,
      fg: VaultColors.primaryBlue,
      letter: initial,
    );
  }

  @override
  Widget build(BuildContext context) {
    final rx = VaultResponsive.of(context);
    final compact = rx.isCompact;
    final entry = widget.entry;
    final matchedPreset = VaultPresets.matchByTitle(entry.title);
    final badge = _resolveFallbackStyle(entry);

    final badgeDim = compact ? 36.0 : 44.0;
    final resolvedBottomMargin =
        widget.bottomMargin ?? (compact ? 8.0 : 11.0);

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        margin: EdgeInsets.only(bottom: resolvedBottomMargin),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: compact ? 10 : 13,
        ),
        decoration: BoxDecoration(
          color: VaultColors.surface,
          borderRadius: BorderRadius.circular(compact ? 14 : 18),
          border: Border.all(
            color: entry.type == VaultItemType.confidentialBank
                ? VaultColors.alertAmber.withValues(alpha: 0.35)
                : VaultColors.hairline,
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0B1324).withValues(alpha: 0.025),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            // Official PNG Logo Badge OR Type Fallback Container
            if (matchedPreset != null)
              BrandLogoBadge(preset: matchedPreset, size: badgeDim)
            else
              Container(
                width: badgeDim,
                height: badgeDim,
                decoration: BoxDecoration(
                  color: badge.bg,
                  borderRadius: BorderRadius.circular(compact ? 10 : 12),
                ),
                child: Center(
                  child: badge.icon != null
                      ? Icon(
                          badge.icon,
                          color: badge.fg,
                          size: compact ? 18 : 22,
                        )
                      : Text(
                          badge.letter ?? '?',
                          style: VaultTextStyles.heading(
                            rx.sp(18),
                            color: badge.fg,
                          ),
                        ),
                ),
              ),
            SizedBox(width: compact ? 9 : 13),

            // Title + Inline Pill + Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VaultTextStyles.heading(
                            rx.sp(15),
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (entry.isFavorite) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.star_rounded,
                          size: compact ? 13 : 15,
                          color: VaultColors.alertAmber,
                        ),
                      ],
                      if (entry.type == VaultItemType.confidentialBank &&
                          !compact) ...[
                        const SizedBox(width: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6.5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: VaultColors.softAmberBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Bank',
                            style: VaultTextStyles.heading(
                              rx.sp(10),
                              color: VaultColors.alertAmber,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2.5),
                  Text(
                    _subtitle,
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

            // Quick Actions or 30-Second Clipboard Countdown Badge
            if (_secondsRemaining > 0)
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 6 : 8,
                  vertical: compact ? 3 : 4,
                ),
                decoration: BoxDecoration(
                  color: VaultColors.softTealBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${_secondsRemaining}s',
                  style: VaultTextStyles.mono(
                    rx.sp(11.5),
                    weight: FontWeight.w700,
                    color: VaultColors.cipherTeal,
                  ),
                ),
              )
            else ...[
              // Confidential Bank: Copy PIN + Copy Password
              if (entry.type == VaultItemType.confidentialBank) ...[
                if (entry.pin != null && entry.pin!.isNotEmpty)
                  _QuickActionIcon(
                    compact: compact,
                    tooltip: 'Copy PIN (Auto-wipes in 30s)',
                    icon: LucideIcons.hash,
                    size: compact ? 16 : 19,
                    color: VaultColors.alertAmber,
                    onPressed: () =>
                        _handleTimedCopy(entry.pin!, '${entry.title} PIN'),
                  ),
                if (entry.password.isNotEmpty)
                  _QuickActionIcon(
                    compact: compact,
                    tooltip: 'Copy NetBanking Password',
                    icon: LucideIcons.key_round,
                    size: compact ? 15 : 18,
                    color: VaultColors.inkSlate,
                    onPressed: () => _handleTimedCopy(
                      entry.password,
                      '${entry.title} password',
                    ),
                  ),
              ]
              // Secure Note: Copy Note Body
              else if (entry.type == VaultItemType.secureNote) ...[
                if (entry.notes != null && entry.notes!.isNotEmpty)
                  _QuickActionIcon(
                    compact: compact,
                    tooltip: 'Copy Secure Note',
                    icon: LucideIcons.copy,
                    size: compact ? 15 : 18,
                    color: VaultColors.cipherTeal,
                    onPressed: () =>
                        _handleTimedCopy(entry.notes!, '${entry.title} note'),
                  ),
              ]
              // Standard Login: Copy Username + Copy Password
              else ...[
                if (entry.username.isNotEmpty)
                  _QuickActionIcon(
                    compact: compact,
                    tooltip: 'Copy Username / Email',
                    icon: LucideIcons.user,
                    size: compact ? 16 : 19,
                    color: VaultColors.inkSlate,
                    onPressed: () => _handleTimedCopy(
                      entry.username,
                      '${entry.title} username',
                    ),
                  ),
                if (entry.password.isNotEmpty)
                  _QuickActionIcon(
                    compact: compact,
                    tooltip: 'Copy Password (Auto-wipes in 30s)',
                    icon: LucideIcons.copy,
                    size: compact ? 15 : 18,
                    color: VaultColors.inkSlate,
                    onPressed: () => _handleTimedCopy(
                      entry.password,
                      '${entry.title} password',
                    ),
                  ),
              ],
            ],

            if (!compact)
              Icon(
                LucideIcons.chevron_right,
                size: 19,
                color: VaultColors.inkSlate,
              ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionIcon extends StatelessWidget {
  final bool compact;
  final String tooltip;
  final IconData icon;
  final double size;
  final Color color;
  final VoidCallback onPressed;

  const _QuickActionIcon({
    required this.compact,
    required this.tooltip,
    required this.icon,
    required this.size,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      padding: compact ? EdgeInsets.zero : null,
      constraints: compact
          ? const BoxConstraints(minWidth: 30, minHeight: 30)
          : null,
      icon: Icon(icon, size: size, color: color),
      onPressed: onPressed,
    );
  }
}

class _BadgeStyle {
  final Color bg;
  final Color fg;
  final IconData? icon;
  final String? letter;

  const _BadgeStyle({
    required this.bg,
    required this.fg,
    this.icon,
    this.letter,
  });
}