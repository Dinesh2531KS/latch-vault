import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/presentation/provider/vault_session_provider.dart';
import 'package:password_manager/services/vault_expiry_notification_service.dart';

final expiryNotificationServiceProvider =
    Provider<VaultExpiryNotificationService>((ref) {
  return VaultExpiryNotificationService();
});

class ExpiryReminderSettingsNotifier
    extends StateNotifier<VaultNotificationConfig> {
  static const _kEnabledKey = 'vault_expiry_notifications_enabled';
  static const _kTemplateKey = 'vault_expiry_notification_template';
  static const _kAdvanceDaysKey = 'vault_expiry_advance_days';
  static const _kReminderHourKey = 'vault_expiry_reminder_hour';
  static const _kSoundVibrateKey = 'vault_expiry_sound_vibrate';
  static const _kDefaultDaysKey = 'vault_default_rotation_days';

  final FlutterSecureStorage _storage;
  final Ref _ref;

  ExpiryReminderSettingsNotifier(this._storage, this._ref)
      : super(const VaultNotificationConfig()) {
    _load();
  }

  Future<void> _load() async {
    final rawEnabled = await _storage.read(key: _kEnabledKey);
    final rawTemplate = await _storage.read(key: _kTemplateKey);
    final rawAdvance = await _storage.read(key: _kAdvanceDaysKey);
    final rawHour = await _storage.read(key: _kReminderHourKey);
    final rawSound = await _storage.read(key: _kSoundVibrateKey);
    final rawDefaultDays = await _storage.read(key: _kDefaultDaysKey);

    state = VaultNotificationConfig(
      enabled: rawEnabled == null ? true : rawEnabled == 'true',
      template: VaultNotificationTemplate.fromId(rawTemplate),
      advanceWarningDays: int.tryParse(rawAdvance ?? '3') ?? 3,
      reminderHour: int.tryParse(rawHour ?? '9') ?? 9,
      playSoundAndVibrate: rawSound == null ? true : rawSound == 'true',
      defaultRotationDays: int.tryParse(rawDefaultDays ?? '0') ?? 0,
    );
  }

  Future<void> _reconcile() async {
    final entries = _ref.read(vaultSessionProvider).entries;
    await _ref.read(expiryNotificationServiceProvider).reconcileAllEntries(
          entries,
          config: state,
        );
  }

  Future<bool> setNotificationsEnabled(bool enable) async {
    final notifierService = _ref.read(expiryNotificationServiceProvider);
    if (enable) {
      final granted = await notifierService.requestPermissions();
      if (!granted) return false;
    }

    state = state.copyWith(enabled: enable);
    await _storage.write(key: _kEnabledKey, value: enable.toString());
    await _reconcile();
    return true;
  }

  Future<void> setTemplate(VaultNotificationTemplate template) async {
    state = state.copyWith(template: template);
    await _storage.write(key: _kTemplateKey, value: template.id);
    await _reconcile();
  }

  Future<void> setAdvanceWarningDays(int days) async {
    state = state.copyWith(advanceWarningDays: days);
    await _storage.write(key: _kAdvanceDaysKey, value: days.toString());
    await _reconcile();
  }

  Future<void> setReminderHour(int hour) async {
    state = state.copyWith(reminderHour: hour);
    await _storage.write(key: _kReminderHourKey, value: hour.toString());
    await _reconcile();
  }

  Future<void> setPlaySoundAndVibrate(bool enabled) async {
    state = state.copyWith(playSoundAndVibrate: enabled);
    await _storage.write(key: _kSoundVibrateKey, value: enabled.toString());
    await _reconcile();
  }

  Future<void> setDefaultRotationDays(int days) async {
    state = state.copyWith(defaultRotationDays: days);
    await _storage.write(key: _kDefaultDaysKey, value: days.toString());
  }
}

final expiryReminderSettingsProvider = StateNotifierProvider<
    ExpiryReminderSettingsNotifier, VaultNotificationConfig>((ref) {
  return ExpiryReminderSettingsNotifier(const FlutterSecureStorage(), ref);
});

class VaultExpirySummary {
  final List<VaultEntry> expiredEntries;
  final List<VaultEntry> expiringSoonEntries;
  final List<VaultEntry> trackedEntries;

  const VaultExpirySummary({
    required this.expiredEntries,
    required this.expiringSoonEntries,
    required this.trackedEntries,
  });

  int get actionRequiredCount =>
      expiredEntries.length + expiringSoonEntries.length;
}

final vaultExpiryProvider = Provider<VaultExpirySummary>((ref) {
  final entries = ref.watch(vaultSessionProvider).entries;

  final tracked = entries.where((e) => e.hasRotationPolicy).toList()
    ..sort((a, b) => a.expiresAt!.compareTo(b.expiresAt!));

  final expired = tracked.where((e) => e.isPasswordExpired).toList();
  final expiringSoon =
      tracked.where((e) => e.isPasswordExpiringSoon).toList();

  return VaultExpirySummary(
    expiredEntries: expired,
    expiringSoonEntries: expiringSoon,
    trackedEntries: tracked,
  );
});

final vaultRotationControllerProvider = Provider<VaultRotationController>((ref) {
  return VaultRotationController(ref);
});

class VaultRotationController {
  final Ref _ref;
  VaultRotationController(this._ref);

  Future<void> rotateEntryPassword({
    required VaultEntry entry,
    required String newPassword,
    int? overrideRotationDays,
  }) async {
    final now = DateTime.now();
    final nextHistory = VaultEntry.buildNextHistory(
      previousEntry: entry,
      newPassword: newPassword,
      recordedAt: now,
    );

    final updated = entry.copyWith(
      password: newPassword,
      passwordHistory: nextHistory,
      rotationDays: overrideRotationDays ?? entry.rotationDays,
      passwordUpdatedAt: now,
      updatedAt: now,
    );

    await _ref.read(vaultSessionProvider.notifier).saveEntry(updated);
  }
}