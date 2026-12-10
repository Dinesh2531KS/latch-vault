import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';

class PasswordHistoryCard extends StatefulWidget {
  final List<PasswordHistoryItem> history;
  final void Function(String password, String label) onCopy;
  final ValueChanged<String>? onRestore;

  const PasswordHistoryCard({
    super.key,
    required this.history,
    required this.onCopy,
    this.onRestore,
  });

  @override
  State<PasswordHistoryCard> createState() => _PasswordHistoryCardState();
}

class _PasswordHistoryCardState extends State<PasswordHistoryCard> {
  bool _expanded = false;
  final Set<int> _revealedIndices = {};

  String _formatRelativeDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year}';
  }

  String _maskPassword(String pwd) {
    if (pwd.length <= 4) return '••••';
    return '••••••••${pwd.substring(pwd.length - 2)}';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.history.isEmpty) return const SizedBox.shrink();

    final rx = VaultResponsive.of(context);
    final compact = rx.isCompact;
    final badgeDim = compact ? 28.0 : 32.0;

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
          // Collapsible Header
          InkWell(
            borderRadius: BorderRadius.circular(compact ? 10 : 12),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              children: [
                Container(
                  width: badgeDim,
                  height: badgeDim,
                  decoration: BoxDecoration(
                    color: VaultColors.softBlueBg,
                    borderRadius: BorderRadius.circular(compact ? 8 : 9),
                  ),
                  child: Icon(
                    LucideIcons.rotate_ccw_clock,
                    size: compact ? 14 : 16,
                    color: VaultColors.primaryBlue,
                  ),
                ),
                SizedBox(width: compact ? 8 : 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Password History',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VaultTextStyles.heading(rx.sp(13.5)),
                      ),
                      Text(
                        'Last ${widget.history.length} of ${VaultEntry.maxPasswordHistory} rotated passwords',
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
                const SizedBox(width: 6),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 6 : 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: VaultColors.inputFill,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${widget.history.length}/${VaultEntry.maxPasswordHistory}',
                    style: VaultTextStyles.mono(
                      rx.sp(11),
                      weight: FontWeight.w700,
                      color: VaultColors.primaryBlue,
                    ),
                  ),
                ),
                SizedBox(width: compact ? 4 : 6),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 180),
                  child: Icon(
                    LucideIcons.chevron_down,
                    size: compact ? 16 : 18,
                    color: VaultColors.inkSlate,
                  ),
                ),
              ],
            ),
          ),

          // Expanded History Rows
          if (_expanded) ...[
            Padding(
              padding: EdgeInsets.symmetric(vertical: compact ? 10 : 12),
              child: Divider(height: 1, color: VaultColors.hairline),
            ),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.history.length,
              separatorBuilder: (_, __) => SizedBox(height: compact ? 6 : 8),
              itemBuilder: (context, index) {
                final item = widget.history[index];
                final isRevealed = _revealedIndices.contains(index);

                return Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 9 : 12,
                    vertical: compact ? 7 : 9,
                  ),
                  decoration: BoxDecoration(
                    color: VaultColors.inputFill,
                    borderRadius: BorderRadius.circular(compact ? 11 : 13),
                    border: Border.all(color: VaultColors.hairline),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isRevealed
                                  ? item.password
                                  : _maskPassword(item.password),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VaultTextStyles.mono(
                                rx.sp(13),
                                weight: FontWeight.w600,
                                color: VaultColors.inkDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Rotated ${_formatRelativeDate(item.changedAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VaultTextStyles.body(
                                rx.sp(11),
                                color: VaultColors.inkSlate,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: compact ? EdgeInsets.zero : null,
                        constraints: compact
                            ? const BoxConstraints(minWidth: 30, minHeight: 30)
                            : null,
                        tooltip: isRevealed ? 'Hide' : 'Reveal',
                        icon: Icon(
                          isRevealed
                              ? LucideIcons.eye_closed
                              : LucideIcons.eye,
                          size: compact ? 16 : 17,
                          color: VaultColors.inkSlate,
                        ),
                        onPressed: () {
                          setState(() {
                            if (isRevealed) {
                              _revealedIndices.remove(index);
                            } else {
                              _revealedIndices.add(index);
                            }
                          });
                        },
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: compact ? EdgeInsets.zero : null,
                        constraints: compact
                            ? const BoxConstraints(minWidth: 30, minHeight: 30)
                            : null,
                        tooltip: 'Copy old password',
                        icon: Icon(
                          LucideIcons.copy,
                          size: compact ? 15 : 16,
                          color: VaultColors.inkSlate,
                        ),
                        onPressed: () =>
                            widget.onCopy(item.password, 'historical password'),
                      ),
                      if (widget.onRestore != null)
                        GestureDetector(
                          onTap: () => widget.onRestore!(item.password),
                          child: Container(
                            margin: EdgeInsets.only(left: compact ? 2 : 4),
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 7 : 9,
                              vertical: compact ? 4 : 5,
                            ),
                            decoration: BoxDecoration(
                              color: VaultColors.softBlueBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Restore',
                              style: VaultTextStyles.heading(
                                rx.sp(11),
                                color: VaultColors.primaryBlue,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}