import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/core/security/vault_security_guard.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/provider/vault_expiry_provider.dart';
import 'package:password_manager/presentation/provider/vault_session_provider.dart';
import 'package:password_manager/presentation/provider/vault_theme_provider.dart';
import 'package:password_manager/presentation/provider/vault_transfer_provider.dart';
import 'package:password_manager/presentation/widgets/change_credentials_sheets.dart';
import 'package:password_manager/presentation/widgets/vault_import_sheet.dart';
import 'package:password_manager/services/vault_expiry_notification_service.dart';
import 'package:password_manager/domain/entities/vault_item_type.dart';
import '../../../core/theme/vault_theme.dart';

class VaultSettingsTabView extends ConsumerStatefulWidget {
  const VaultSettingsTabView({super.key});

  @override
  ConsumerState<VaultSettingsTabView> createState() =>
      _VaultSettingsTabViewState();
}

class _VaultSettingsTabViewState extends ConsumerState<VaultSettingsTabView> {
  bool _biometricsEnabled = false;
  bool _biometricsAvailable = false;

  @override
  void initState() {
    super.initState();
    _loadBiometricState();
  }

  Future<void> _loadBiometricState() async {
    final bio = ref.read(biometricServiceProvider);
    final available = await bio.isBiometricAvailable();
    final enabled = await bio.isBiometricUnlockEnabled();
    if (mounted) {
      setState(() {
        _biometricsAvailable = available;
        _biometricsEnabled = enabled;
      });
    }
  }

  Future<void> _toggleBiometrics(bool enable) async {
    final bio = ref.read(biometricServiceProvider);
    final masterKey = ref.read(vaultSessionProvider).masterKey;
    if (masterKey == null) return;

    if (enable) {
      final ok = await bio.enableBiometricUnlock(masterKey);
      if (ok && mounted) setState(() => _biometricsEnabled = true);
    } else {
      await bio.disableBiometricUnlock();
      if (mounted) setState(() => _biometricsEnabled = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final transferState = ref.watch(vaultTransferProvider);
    final guardSettings = ref.watch(vaultGuardProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final rx = VaultResponsive.of(context, constraints);
        final compact = rx.isCompact;

        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: rx.maxContentWidth),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              top: compact ? 4 : 8,
              bottom: compact ? 20 : 28,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vault & Security Settings',
                  style: VaultTextStyles.heading(rx.sp(19)),
                ),
                SizedBox(height: compact ? 12 : 16),
                if (rx.useSplitLayout)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            _buildAppearanceCard(rx),
                            const SizedBox(height: 16),
                            _buildBiometricsCard(rx),
                            const SizedBox(height: 16),
                            _buildScreenAndAutoLockCard(rx, guardSettings),
                            const SizedBox(height: 16),
                            _buildCredentialsCard(rx),
                          ],
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          children: [
                            _buildExpiryNotificationCard(rx),
                            const SizedBox(height: 16),
                            _buildBackupCard(rx, transferState),
                            const SizedBox(height: 16),
                            _buildLockButton(rx),
                          ],
                        ),
                      ),
                    ],
                  )
                else ...[
                  _buildAppearanceCard(rx),
                  SizedBox(height: compact ? 10 : 14),
                  _buildExpiryNotificationCard(rx),
                  SizedBox(height: compact ? 10 : 14),
                  _buildBiometricsCard(rx),
                  SizedBox(height: compact ? 10 : 14),
                  _buildScreenAndAutoLockCard(rx, guardSettings),
                  SizedBox(height: compact ? 10 : 14),
                  _buildCredentialsCard(rx),
                  SizedBox(height: compact ? 10 : 14),
                  _buildBackupCard(rx, transferState),
                  SizedBox(height: compact ? 10 : 14),
                  _buildLockButton(rx),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAppearanceCard(VaultResponsive rx) {
    final compact = rx.isCompact;
    final themeMode = ref.watch(vaultThemeModeProvider);

    const options = [
      (ThemeMode.system, 'System', LucideIcons.smartphone),
      (ThemeMode.light, 'Light', LucideIcons.sun),
      (ThemeMode.dark, 'Dark', LucideIcons.moon),
    ];

    return Container(
      padding: EdgeInsets.all(compact ? 13 : 16),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.palette,
                size: compact ? 18 : 20,
                color: VaultColors.primaryBlue,
              ),
              SizedBox(width: compact ? 8 : 10),
              Text(
                'Appearance',
                style: VaultTextStyles.heading(rx.sp(15)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: options.map((opt) {
              final (mode, label, icon) = opt;
              final selected = themeMode == mode;
              return Expanded(
                child: GestureDetector(
                  onTap: () => ref
                      .read(vaultThemeModeProvider.notifier)
                      .setThemeMode(mode),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: EdgeInsets.symmetric(
                      vertical: compact ? 8 : 9,
                      horizontal: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? VaultColors.primaryBlue
                          : VaultColors.inputFill,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: selected
                            ? VaultColors.primaryBlue
                            : VaultColors.hairline,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icon,
                          size: compact ? 13 : 14.5,
                          color: selected ? Colors.white : VaultColors.inkDark,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          label,
                          style: VaultTextStyles.heading(
                            rx.sp(12),
                            color: selected ? Colors.white : VaultColors.inkDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildBiometricsCard(VaultResponsive rx) {
    final compact = rx.isCompact;

    return Container(
      padding: EdgeInsets.all(compact ? 13 : 16),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline),
      ),
      child: Row(
        children: [
          Icon(
            LucideIcons.fingerprint_pattern,
            size: compact ? 20 : 24,
            color: VaultColors.primaryBlue,
          ),
          SizedBox(width: compact ? 10 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Biometric Unlock',
                  style: VaultTextStyles.heading(rx.sp(14.5)),
                ),
                Text(
                  _biometricsAvailable
                      ? 'Unlock vault & confidential bank cards'
                      : 'Biometric hardware unavailable on device',
                  style: VaultTextStyles.body(
                    rx.sp(12),
                    color: VaultColors.inkSlate,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: _biometricsEnabled,
            activeThumbColor: VaultColors.primaryBlue,
            onChanged: _biometricsAvailable ? _toggleBiometrics : null,
          ),
        ],
      ),
    );
  }

  Widget _buildScreenAndAutoLockCard(
    VaultResponsive rx,
    VaultGuardSettings guardSettings,
  ) {
    final compact = rx.isCompact;

    return Container(
      padding: EdgeInsets.all(compact ? 13 : 16),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.timer_reset,
                size: compact ? 18 : 20,
                color: VaultColors.primaryBlue,
              ),
              SizedBox(width: compact ? 8 : 10),
              Expanded(
                child: Text(
                  'Auto-Lock & Screen Guard',
                  style: VaultTextStyles.heading(rx.sp(15)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Wipe decrypted key from memory when idle or leaving the app',
            style: VaultTextStyles.body(
              rx.sp(12),
              color: VaultColors.inkSlate,
            ),
          ),
          SizedBox(height: compact ? 10 : 12),
          Wrap(
            spacing: compact ? 6 : 8,
            runSpacing: compact ? 6 : 8,
            children: AutoLockTimeout.values.map((option) {
              final selected = guardSettings.timeout == option;
              return InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: () => ref
                    .read(vaultGuardProvider.notifier)
                    .setAutoLockTimeout(option),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 10 : 12,
                    vertical: compact ? 7 : 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? VaultColors.primaryBlue
                        : VaultColors.inputFill,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: selected
                          ? VaultColors.primaryBlue
                          : VaultColors.hairline,
                    ),
                  ),
                  child: Text(
                    option.label,
                    style: VaultTextStyles.heading(
                      rx.sp(12),
                      color: selected ? Colors.white : VaultColors.inkDark,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildCredentialsCard(VaultResponsive rx) {
    final compact = rx.isCompact;
    final badgeDim = compact ? 30.0 : 34.0;

    return Container(
      padding: EdgeInsets.all(compact ? 13 : 16),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Credentials & Key Change',
            style: VaultTextStyles.heading(rx.sp(15)),
          ),
          const SizedBox(height: 4),
          Text(
            'Update your 6-digit Quick PIN or change your Master Password',
            style: VaultTextStyles.body(
              rx.sp(12.5),
              color: VaultColors.inkSlate,
            ),
          ),
          SizedBox(height: compact ? 10 : 14),
          InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: () => showChangeQuickPinSheet(context),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 14,
                vertical: compact ? 10 : 12,
              ),
              decoration: BoxDecoration(
                color: VaultColors.inputFill,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: VaultColors.hairline),
              ),
              child: Row(
                children: [
                  Container(
                    width: badgeDim,
                    height: badgeDim,
                    decoration: BoxDecoration(
                      color: VaultColors.softBlueBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      LucideIcons.numbers,
                      size: compact ? 15 : 17,
                      color: VaultColors.primaryBlue,
                    ),
                  ),
                  SizedBox(width: compact ? 10 : 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Change 6-Digit Quick PIN',
                          style: VaultTextStyles.heading(rx.sp(13.5)),
                        ),
                        Text(
                          'Fast local unlock code',
                          style: VaultTextStyles.body(
                            rx.sp(11.5),
                            color: VaultColors.inkSlate,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    LucideIcons.chevron_right,
                    size: 18,
                    color: VaultColors.inkSlate,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: () => showChangeMasterPasswordSheet(
              context,
              biometricsCurrentlyEnabled: _biometricsEnabled,
            ),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 14,
                vertical: compact ? 10 : 12,
              ),
              decoration: BoxDecoration(
                color: VaultColors.inputFill,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: VaultColors.hairline),
              ),
              child: Row(
                children: [
                  Container(
                    width: badgeDim,
                    height: badgeDim,
                    decoration: BoxDecoration(
                      color: VaultColors.softAmberBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      LucideIcons.key_round,
                      size: compact ? 15 : 17,
                      color: VaultColors.alertAmber,
                    ),
                  ),
                  SizedBox(width: compact ? 10 : 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Change Master Password',
                          style: VaultTextStyles.heading(rx.sp(13.5)),
                        ),
                        Text(
                          'Re-encrypt entire vault & reset PIN',
                          style: VaultTextStyles.body(
                            rx.sp(11.5),
                            color: VaultColors.inkSlate,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    LucideIcons.chevron_right,
                    size: 18,
                    color: VaultColors.inkSlate,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackupCard(
    VaultResponsive rx,
    VaultTransferState transferState,
  ) {
    final compact = rx.isCompact;

    final exportButton = ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: VaultColors.primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: EdgeInsets.symmetric(vertical: compact ? 11 : 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
      onPressed: transferState.isProcessing
          ? null
          : () => ref
              .read(vaultTransferProvider.notifier)
              .exportEncryptedVault(shareAfterExport: true),
      icon: Icon(LucideIcons.upload, size: compact ? 15 : 17),
      label: Text(
        'Export .vault',
        style: VaultTextStyles.heading(rx.sp(13), color: Colors.white),
      ),
    );

    final importButton = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: VaultColors.primaryBlue,
        side: BorderSide(
          color: VaultColors.hairline,
          width: 1.3,
        ),
        padding: EdgeInsets.symmetric(vertical: compact ? 11 : 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
      onPressed: transferState.isProcessing
          ? null
          : () => showVaultImportSheet(context),
      icon: Icon(LucideIcons.download, size: compact ? 15 : 17),
      label: Text(
        'Import / Restore',
        style: VaultTextStyles.heading(
          rx.sp(13),
          color: VaultColors.primaryBlue,
        ),
      ),
    );

    return Container(
      padding: EdgeInsets.all(compact ? 13 : 16),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Offline Backup & Migration',
            style: VaultTextStyles.heading(rx.sp(15)),
          ),
          const SizedBox(height: 4),
          Text(
            'Export an encrypted archive (including password history) or import from .vault / CSV.',
            style: VaultTextStyles.body(
              rx.sp(12.5),
              color: VaultColors.inkSlate,
            ),
          ),
          SizedBox(height: compact ? 10 : 14),
          if (compact) ...[
            SizedBox(width: double.infinity, child: exportButton),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: importButton),
          ] else
            Row(
              children: [
                Expanded(child: exportButton),
                const SizedBox(width: 10),
                Expanded(child: importButton),
              ],
            ),
          if (transferState.statusMessage != null) ...[
            const SizedBox(height: 10),
            Text(
              transferState.statusMessage!,
              style: VaultTextStyles.body(
                rx.sp(12),
                weight: FontWeight.w600,
                color: VaultColors.cipherTeal,
              ),
            ),
          ],
          if (transferState.errorMessage != null) ...[
            const SizedBox(height: 10),
            Text(
              transferState.errorMessage!,
              style: VaultTextStyles.body(
                rx.sp(12),
                weight: FontWeight.w600,
                color: VaultColors.alertCrimson,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLockButton(VaultResponsive rx) {
    final compact = rx.isCompact;

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: VaultColors.alertCrimson,
          side: BorderSide(
            color: VaultColors.alertCrimson.withValues(alpha: 0.35),
          ),
          padding: EdgeInsets.symmetric(vertical: compact ? 12 : 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        onPressed: () => ref.read(vaultSessionProvider.notifier).lock(),
        icon: Icon(LucideIcons.lock, size: compact ? 17 : 19),
        label: Text(
          'Lock App',
          style: VaultTextStyles.heading(
            rx.sp(14),
            color: VaultColors.alertCrimson,
          ),
        ),
      ),
    );
  }

  Widget _buildExpiryNotificationCard(VaultResponsive rx) {
    final compact = rx.isCompact;
    final config = ref.watch(expiryReminderSettingsProvider);
    final notifier = ref.read(expiryReminderSettingsProvider.notifier);
    final expirySummary = ref.watch(vaultExpiryProvider);
    final service = ref.read(expiryNotificationServiceProvider);

    final sampleEntry = VaultEntry(
      id: 'preview',
      type: VaultItemType.confidentialBank,
      title: 'HDFC NetBanking',
      folder: 'Banking',
      username: 'cust_849201',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      rotationDays: 30,
    );
    final (previewTitle, previewBody) = service.renderCopy(
      entry: sampleEntry,
      config: config,
      isAdvanceWarning: false,
    );

    const leadOptions = [
      (0, 'Off'),
      (1, '1d before'),
      (3, '3d before'),
      (7, '7d before'),
    ];
    const hourOptions = [
      (9, '9:00 AM'),
      (14, '2:00 PM'),
      (19, '7:00 PM'),
    ];

    return Container(
      padding: EdgeInsets.all(compact ? 13 : 16),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.bell_ring,
                size: compact ? 18 : 20,
                color: VaultColors.primaryBlue,
              ),
              SizedBox(width: compact ? 10 : 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Notification Template',
                      style: VaultTextStyles.heading(rx.sp(14.5)),
                    ),
                    Text(
                      '${expirySummary.trackedEntries.length} tracked • ${expirySummary.actionRequiredCount} due soon',
                      style: VaultTextStyles.body(
                        rx.sp(12),
                        color: VaultColors.inkSlate,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: config.enabled,
                activeThumbColor: VaultColors.primaryBlue,
                onChanged: (val) async {
                  final ok = await notifier.setNotificationsEnabled(val);
                  if (!ok && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Enable notification permission in Android Settings first.',
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          ),

          SizedBox(height: compact ? 10 : 12),

          // 1. Privacy & Style Template Selector
          Row(
            children: VaultNotificationTemplate.values.map((tpl) {
              final selected = config.template == tpl;
              return Expanded(
                child: GestureDetector(
                  onTap: config.enabled ? () => notifier.setTemplate(tpl) : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: EdgeInsets.symmetric(
                      vertical: compact ? 7 : 8,
                      horizontal: 4,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? VaultColors.primaryBlue
                          : VaultColors.inputFill,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected
                            ? VaultColors.primaryBlue
                            : VaultColors.hairline,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        tpl.label,
                        style: VaultTextStyles.heading(
                          rx.sp(12),
                          color: selected ? Colors.white : VaultColors.inkDark,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 8),

          // 2. Live Lock-Screen Preview Box
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(compact ? 10 : 12),
            decoration: BoxDecoration(
              color: VaultColors.inputFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: VaultColors.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      config.template == VaultNotificationTemplate.stealth
                          ? LucideIcons.eye_off
                          : LucideIcons.shield,
                      size: 13,
                      color: VaultColors.primaryBlue,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'LIVE BANNER PREVIEW (${config.template.label.toUpperCase()})',
                      style: VaultTextStyles.mono(
                        rx.sp(10),
                        weight: FontWeight.w700,
                        color: VaultColors.primaryBlue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  previewTitle,
                  style: VaultTextStyles.heading(rx.sp(12.5)),
                ),
                const SizedBox(height: 2),
                Text(
                  previewBody,
                  style: VaultTextStyles.body(
                    rx.sp(11.5),
                    color: VaultColors.inkSlate,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: compact ? 10 : 12),

          // 3. Advance Heads-Up Lead Time
          Text(
            'Advance Heads-Up',
            style: VaultTextStyles.body(
              rx.sp(12),
              weight: FontWeight.w600,
              color: VaultColors.inkSlate,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: leadOptions.map((opt) {
              final (days, label) = opt;
              final selected = config.advanceWarningDays == days;
              return GestureDetector(
                onTap: config.enabled
                    ? () => notifier.setAdvanceWarningDays(days)
                    : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? VaultColors.softBlueBg
                        : VaultColors.inputFill,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: selected
                          ? VaultColors.primaryBlue
                          : VaultColors.hairline,
                    ),
                  ),
                  child: Text(
                    label,
                    style: VaultTextStyles.heading(
                      rx.sp(11.5),
                      color: selected
                          ? VaultColors.primaryBlue
                          : VaultColors.inkDark,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          SizedBox(height: compact ? 10 : 12),

          // 4. Preferred Daily Alert Window
          Text(
            'Preferred Alert Time',
            style: VaultTextStyles.body(
              rx.sp(12),
              weight: FontWeight.w600,
              color: VaultColors.inkSlate,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: hourOptions.map((opt) {
              final (hour, label) = opt;
              final selected = config.reminderHour == hour;
              return Expanded(
                child: GestureDetector(
                  onTap: config.enabled
                      ? () => notifier.setReminderHour(hour)
                      : null,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: selected
                          ? VaultColors.softBlueBg
                          : VaultColors.inputFill,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: selected
                            ? VaultColors.primaryBlue
                            : VaultColors.hairline,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        label,
                        style: VaultTextStyles.heading(
                          rx.sp(11.5),
                          color: selected
                              ? VaultColors.primaryBlue
                              : VaultColors.inkDark,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          SizedBox(height: compact ? 10 : 12),

          // 5. Default Rotation Cycle for New Entries
          Text(
            'Default Cycle for New Items',
            style: VaultTextStyles.body(
              rx.sp(12),
              weight: FontWeight.w600,
              color: VaultColors.inkSlate,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: PasswordRotationInterval.values.map((interval) {
              final targetDays = interval.days ?? 0;
              final selected = config.defaultRotationDays == targetDays;
              return GestureDetector(
                onTap: () => notifier.setDefaultRotationDays(targetDays),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? VaultColors.softBlueBg
                        : VaultColors.inputFill,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: selected
                          ? VaultColors.primaryBlue
                          : VaultColors.hairline,
                    ),
                  ),
                  child: Text(
                    interval == PasswordRotationInterval.never
                        ? 'Off'
                        : '${interval.days}d',
                    style: VaultTextStyles.heading(
                      rx.sp(11.5),
                      color: selected
                          ? VaultColors.primaryBlue
                          : VaultColors.inkDark,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          Padding(
            padding: EdgeInsets.symmetric(vertical: compact ? 10 : 12),
            child: Divider(height: 1, color: VaultColors.hairline),
          ),

          // 6. Sound & Vibration Toggle
          Row(
            children: [
              Icon(
                LucideIcons.volume_2,
                size: compact ? 17 : 19,
                color: VaultColors.cipherTeal,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Sound & Vibration on Alert',
                  style: VaultTextStyles.heading(rx.sp(13)),
                ),
              ),
              Switch.adaptive(
                value: config.playSoundAndVibrate,
                activeThumbColor: VaultColors.primaryBlue,
                onChanged: config.enabled
                    ? (val) => notifier.setPlaySoundAndVibrate(val)
                    : null,
              ),
            ],
          ),

          const SizedBox(height: 8),

          // 7. Send 3s Live Template Preview
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: VaultColors.primaryBlue,
                side: BorderSide(color: VaultColors.hairline, width: 1.2),
                padding: EdgeInsets.symmetric(vertical: compact ? 10 : 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: config.enabled
                  ? () async {
                      await service.sendTemplatePreviewNotification(config);
                      final pending = await service.getScheduledReminders();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(
                              'Sent ${config.template.label} preview • ${pending.length} scheduled reminders active',
                            ),
                          ),
                        );
                    }
                  : null,
              icon: Icon(LucideIcons.send, size: compact ? 15 : 16),
              label: Text(
                'Send 3s Template Preview',
                style: VaultTextStyles.heading(
                  rx.sp(13),
                  color: VaultColors.primaryBlue,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}