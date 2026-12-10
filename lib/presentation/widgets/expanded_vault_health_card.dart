import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/presentation/provider/vault_filter_provider.dart';
import '../../core/theme/vault_theme.dart';

class ExpandedVaultHealthCard extends StatelessWidget {
  final int totalEntries;
  final VaultSecurityAudit audit;
  final VoidCallback onReviewTap;

  const ExpandedVaultHealthCard({
    super.key,
    required this.totalEntries,
    required this.audit,
    required this.onReviewTap,
  });

  int get _healthScore {
    if (totalEntries == 0) return 100;
    final penalty =
        (audit.weakEntries.length * 15) + (audit.reusedEntries.length * 8);
    return (100 - penalty).clamp(12, 100);
  }

  int get _strongCount {
    final problemIds = {
      ...audit.weakEntries.map((e) => e.id),
      ...audit.reusedEntries.map((e) => e.id),
    };
    return (totalEntries - problemIds.length).clamp(0, totalEntries);
  }

  @override
  Widget build(BuildContext context) {
    final score = _healthScore;
    final isHealthy = score >= 80;
    final statusColor =
        isHealthy ? VaultColors.cipherTeal : VaultColors.alertAmber;
    final statusLabel = score >= 85
        ? 'Good'
        : score >= 60
            ? 'Fair'
            : 'At Risk';

    return LayoutBuilder(
      builder: (context, constraints) {
        final rx = VaultResponsive.of(context, constraints);
        final compact = rx.isCompact;
        final isWideCard = constraints.maxWidth >= 560;

        return Container(
          padding: EdgeInsets.all(compact ? 12 : 18),
          decoration: BoxDecoration(
            color: VaultColors.surface,
            borderRadius: BorderRadius.circular(compact ? 16 : 20),
            border: Border.all(color: VaultColors.hairline, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0B1324).withValues(alpha: 0.03),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: isWideCard
              ? Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: _buildHeaderRow(
                        rx: rx,
                        score: score,
                        statusColor: statusColor,
                        statusLabel: statusLabel,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 54,
                      margin: const EdgeInsets.symmetric(horizontal: 18),
                      color: VaultColors.hairline,
                    ),
                    Expanded(
                      flex: 6,
                      child: _buildMetricsRow(rx),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeaderRow(
                      rx: rx,
                      score: score,
                      statusColor: statusColor,
                      statusLabel: statusLabel,
                    ),
                    SizedBox(height: compact ? 12 : 16),
                    Container(height: 1, color: VaultColors.hairline),
                    SizedBox(height: compact ? 10 : 14),
                    _buildMetricsRow(rx),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildHeaderRow({
    required VaultResponsive rx,
    required int score,
    required Color statusColor,
    required String statusLabel,
  }) {
    final compact = rx.isCompact;

    return Row(
      children: [
        _AnimatedHealthGauge(
          rx: rx,
          percentage: score,
          color: statusColor,
        ),
        SizedBox(width: compact ? 10 : 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Vault Health: $statusLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VaultTextStyles.heading(rx.sp(16.5)),
              ),
              const SizedBox(height: 4),
              Text(
                audit.totalIssues == 0
                    ? 'All $totalEntries items use strong unique keys'
                    : '${audit.reusedEntries.length} reused, ${audit.weakEntries.length} weak to review',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: VaultTextStyles.body(
                  rx.sp(12.5),
                  color: VaultColors.inkSlate,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMetricsRow(VaultResponsive rx) {
    final gap = rx.isCompact ? 6.0 : 10.0;

    return Row(
      children: [
        Expanded(
          child: _MetricTile(
            rx: rx,
            label: 'STRONG',
            count: _strongCount,
            accent: VaultColors.cipherTeal,
            bg: VaultColors.softTealBg,
            icon: LucideIcons.shield_check,
          ),
        ),
        SizedBox(width: gap),
        Expanded(
          child: _MetricTile(
            rx: rx,
            label: 'REUSED',
            count: audit.reusedEntries.length,
            accent: VaultColors.alertAmber,
            bg: VaultColors.softAmberBg,
            icon: LucideIcons.copy,
          ),
        ),
        SizedBox(width: gap),
        Expanded(
          child: _MetricTile(
            rx: rx,
            label: 'WEAK',
            count: audit.weakEntries.length,
            accent: VaultColors.alertCrimson,
            bg: VaultColors.softCrimsonBg,
            icon: LucideIcons.badge_info,
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  final VaultResponsive rx;
  final String label;
  final int count;
  final Color accent;
  final Color bg;
  final IconData icon;

  const _MetricTile({
    required this.rx,
    required this.label,
    required this.count,
    required this.accent,
    required this.bg,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final compact = rx.isCompact;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 10,
        vertical: compact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(compact ? 10 : 12),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: compact ? 12 : 14, color: accent),
              SizedBox(width: compact ? 3 : 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VaultTextStyles.mono(
                    rx.sp(10),
                    weight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$count',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VaultTextStyles.heading(
              rx.sp(18),
              color: VaultColors.inkDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedHealthGauge extends StatelessWidget {
  final VaultResponsive rx;
  final int percentage;
  final Color color;

  const _AnimatedHealthGauge({
    required this.rx,
    required this.percentage,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final dim = rx.isCompact ? 46.0 : 56.0;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: percentage / 100),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox(
          width: dim,
          height: dim,
          child: CustomPaint(
            painter: _SegmentedRingPainter(
              progress: value,
              color: color,
              strokeWidth: rx.isCompact ? 3.8 : 4.5,
            ),
            child: Center(
              child: Text(
                '${(value * 100).round()}%',
                style: VaultTextStyles.mono(
                  rx.sp(13),
                  weight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SegmentedRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final double strokeWidth;

  _SegmentedRingPainter({
    required this.progress,
    required this.color,
    this.strokeWidth = 4.5,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - strokeWidth;

    final trackPaint = Paint()
      ..color = color.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final progressPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    const gap = 0.14;
    final totalSweep = (2 * math.pi) * progress;
    if (totalSweep > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2 + (gap / 2),
        (totalSweep - gap).clamp(0.05, 2 * math.pi),
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SegmentedRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth;
}