import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/domain/entities/vault_item_type.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

enum VaultNotificationTemplate {
  stealth(
    id: 'stealth',
    label: 'Stealth',
    description: 'Hides item names & folders on lock screen',
  ),
  standard(
    id: 'standard',
    label: 'Standard',
    description: 'Shows item title & folder (no secrets)',
  ),
  detailed(
    id: 'detailed',
    label: 'Detailed',
    description: 'Shows title, folder, username & due date',
  );

  final String id;
  final String label;
  final String description;

  const VaultNotificationTemplate({
    required this.id,
    required this.label,
    required this.description,
  });

  static VaultNotificationTemplate fromId(String? raw) {
    return VaultNotificationTemplate.values.firstWhere(
      (t) => t.id == raw,
      orElse: () => VaultNotificationTemplate.standard,
    );
  }
}

class VaultNotificationConfig {
  final bool enabled;
  final VaultNotificationTemplate template;
  final int advanceWarningDays; // 0 = off, 1, 3, 7
  final int reminderHour; // 0..23 (e.g., 9 = 9:00 AM)
  final bool playSoundAndVibrate;
  final int defaultRotationDays; // 0 = off

  const VaultNotificationConfig({
    this.enabled = true,
    this.template = VaultNotificationTemplate.standard,
    this.advanceWarningDays = 3,
    this.reminderHour = 9,
    this.playSoundAndVibrate = true,
    this.defaultRotationDays = 0,
  });

  VaultNotificationConfig copyWith({
    bool? enabled,
    VaultNotificationTemplate? template,
    int? advanceWarningDays,
    int? reminderHour,
    bool? playSoundAndVibrate,
    int? defaultRotationDays,
  }) {
    return VaultNotificationConfig(
      enabled: enabled ?? this.enabled,
      template: template ?? this.template,
      advanceWarningDays: advanceWarningDays ?? this.advanceWarningDays,
      reminderHour: reminderHour ?? this.reminderHour,
      playSoundAndVibrate: playSoundAndVibrate ?? this.playSoundAndVibrate,
      defaultRotationDays: defaultRotationDays ?? this.defaultRotationDays,
    );
  }
}

class VaultExpiryNotificationService {
  static const actionSnooze24h = 'snooze_24h';
  static const actionOpenVault = 'open_vault';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init({
    void Function(String? entryId, String? actionId)? onNotificationResponse,
  }) async {
    if (_initialized || kIsWeb) return;
    tz.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      ),
      onDidReceiveNotificationResponse: (details) {
        if (details.actionId == actionSnooze24h && details.payload != null) {
          snoozeEntryBy24Hours(details.payload!);
        }
        onNotificationResponse?.call(details.payload, details.actionId);
      },
    );

    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    await init();

    if (Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final notifGranted = await androidImpl?.requestNotificationsPermission();
      final canExact =
          await androidImpl?.canScheduleExactNotifications() ?? false;
      if (!canExact) {
        await androidImpl?.requestExactAlarmsPermission();
      }
      return notifGranted ?? true;
    }

    if (Platform.isIOS) {
      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return await iosImpl?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return true;
  }

  Future<AndroidScheduleMode> _resolveAndroidScheduleMode() async {
    if (!Platform.isAndroid) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        await androidImpl?.canScheduleExactNotifications() ?? false;
    return canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  int _dueNotificationId(String entryId) => entryId.hashCode & 0x3FFFFFFF;
  int _warningNotificationId(String entryId) =>
      (entryId.hashCode & 0x3FFFFFFF) + 0x40000000;

  NotificationDetails _buildDetails({
    required VaultNotificationConfig config,
    required bool isUrgent,
  }) {
    // Separate channel IDs for audible vs silent so Android respects updates immediately
    final channelId = config.playSoundAndVibrate
        ? 'latch_rotation_loud_v1'
        : 'latch_rotation_silent_v1';
    final channelName = config.playSoundAndVibrate
        ? 'Credential Rotation Alerts'
        : 'Silent Rotation Reminders';

    final visibility = config.template == VaultNotificationTemplate.stealth
        ? NotificationVisibility.secret
        : NotificationVisibility.private;

    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription:
            'Offline reminders when saved credentials reach their rotation interval',
        importance: isUrgent ? Importance.max : Importance.high,
        priority: isUrgent ? Priority.max : Priority.high,
        category: AndroidNotificationCategory.reminder,
        visibility: visibility,
        playSound: config.playSoundAndVibrate,
        enableVibration: config.playSoundAndVibrate,
        actions: const <AndroidNotificationAction>[
          AndroidNotificationAction(
            actionOpenVault,
            'Rotate Now',
            showsUserInterface: true,
          ),
          AndroidNotificationAction(
            actionSnooze24h,
            'Snooze 24h',
            showsUserInterface: false,
            cancelNotification: true,
          ),
        ],
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: config.playSoundAndVibrate,
      ),
    );
  }

  /// Renders the notification title and body for [entry] using [config.template].
  /// Never exposes passwords, PINs, or secure note contents.
  (String title, String body) renderCopy({
    required VaultEntry entry,
    required VaultNotificationConfig config,
    required bool isAdvanceWarning,
  }) {
    final daysLeft = config.advanceWarningDays;
    final noun = switch (entry.type) {
      VaultItemType.confidentialBank => 'Bank PIN / NetBanking',
      VaultItemType.secureNote => 'Encrypted Note',
      VaultItemType.login => 'Login Password',
    };

    switch (config.template) {
      case VaultNotificationTemplate.stealth:
        return isAdvanceWarning
            ? (
                'Latch • Upcoming Check-in',
                '1 vault item is scheduled for review in $daysLeft ${daysLeft == 1 ? 'day' : 'days'}.',
              )
            : (
                'Latch • Maintenance Required',
                'A scheduled vault item has reached its rotation interval.',
              );

      case VaultNotificationTemplate.standard:
        return isAdvanceWarning
            ? (
                'Rotation due in ${daysLeft}d • ${entry.title}',
                '$noun in ${entry.folder} is scheduled for rotation soon.',
              )
            : (
                'Rotation required • ${entry.title}',
                '$noun in ${entry.folder} reached its ${entry.rotationDays}-day cycle.',
              );

      case VaultNotificationTemplate.detailed:
        final accountHint = entry.username.isNotEmpty
            ? ' (${entry.username})'
            : '';
        return isAdvanceWarning
            ? (
                '[$noun] ${entry.title} due in ${daysLeft}d',
                'Folder: ${entry.folder}$accountHint • ${entry.rotationDays}-day rotation policy.',
              )
            : (
                '[$noun] Rotate ${entry.title} now',
                'Folder: ${entry.folder}$accountHint • ${entry.rotationDays}-day cycle expired.',
              );
    }
  }

  DateTime _applyPreferredHour(DateTime target, int preferredHour) {
    return DateTime(
      target.year,
      target.month,
      target.day,
      preferredHour.clamp(0, 23),
      0,
    );
  }

  Future<void> syncEntryReminder(
    VaultEntry entry, {
    required VaultNotificationConfig config,
  }) async {
    if (kIsWeb) return;
    await init();
    await cancelEntryReminder(entry.id);

    if (!config.enabled || !entry.hasRotationPolicy) return;

    final scheduleMode = await _resolveAndroidScheduleMode();
    final now = DateTime.now();
    final dueTarget = _applyPreferredHour(entry.expiresAt!, config.reminderHour);

    // 1. Optional advance warning notification
    if (config.advanceWarningDays > 0) {
      final warningDate = dueTarget.subtract(
        Duration(days: config.advanceWarningDays),
      );
      if (warningDate.isAfter(now.add(const Duration(minutes: 5)))) {
        final (warnTitle, warnBody) = renderCopy(
          entry: entry,
          config: config,
          isAdvanceWarning: true,
        );
        await _plugin.zonedSchedule(
          id: _warningNotificationId(entry.id),
          title: warnTitle,
          body: warnBody,
          scheduledDate: tz.TZDateTime.from(warningDate, tz.local),
          notificationDetails: _buildDetails(config: config, isUrgent: false),
          androidScheduleMode: scheduleMode,
          payload: entry.id,
        );
      }
    }

    // 2. Due-date rotation alert
    final (dueTitle, dueBody) = renderCopy(
      entry: entry,
      config: config,
      isAdvanceWarning: false,
    );
    final scheduleTime = dueTarget.isAfter(now)
        ? dueTarget
        : now.add(const Duration(seconds: 20));

    await _plugin.zonedSchedule(
      id: _dueNotificationId(entry.id),
      title: dueTitle,
      body: dueBody,
      scheduledDate: tz.TZDateTime.from(scheduleTime, tz.local),
      notificationDetails: _buildDetails(config: config, isUrgent: true),
      androidScheduleMode: scheduleMode,
      payload: entry.id,
    );
  }

  Future<void> snoozeEntryBy24Hours(String entryId) async {
    if (kIsWeb) return;
    await init();
    final scheduleMode = await _resolveAndroidScheduleMode();
    final snoozedUntil = DateTime.now().add(const Duration(hours: 24));

    await _plugin.zonedSchedule(
      id: _dueNotificationId(entryId),
      title: 'Snoozed Reminder • Credential Rotation',
      body: 'Your 24-hour snooze ended. Open Latch Vault to rotate.',
      scheduledDate: tz.TZDateTime.from(snoozedUntil, tz.local),
      notificationDetails: _buildDetails(
        config: const VaultNotificationConfig(),
        isUrgent: true,
      ),
      androidScheduleMode: scheduleMode,
      payload: entryId,
    );
  }

  Future<void> cancelEntryReminder(String entryId) async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancel(id: _dueNotificationId(entryId));
    await _plugin.cancel(id: _warningNotificationId(entryId));
  }

  Future<void> cancelAll() async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();
  }

  Future<void> reconcileAllEntries(
    List<VaultEntry> entries, {
    required VaultNotificationConfig config,
  }) async {
    if (kIsWeb) return;
    await init();
    if (!config.enabled) {
      await cancelAll();
      return;
    }
    for (final entry in entries) {
      await syncEntryReminder(entry, config: config);
    }
  }

  /// Sends a live preview notification after 3 seconds using the user's
  /// currently selected [config] template, sound, and lock-screen privacy.
  Future<bool> sendTemplatePreviewNotification(
    VaultNotificationConfig config,
  ) async {
    if (kIsWeb) return false;
    await init();
    final granted = await requestPermissions();
    if (!granted) return false;

    final sample = VaultEntry(
      id: 'preview_sample',
      type: VaultItemType.confidentialBank,
      title: 'HDFC NetBanking',
      folder: 'Banking',
      username: 'cust_849201',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      rotationDays: 30,
    );

    final (title, body) = renderCopy(
      entry: sample,
      config: config,
      isAdvanceWarning: false,
    );

    await Future<void>.delayed(const Duration(seconds: 3));

    await _plugin.show(
      id: 999999,
      title: title,
      body: body,
      notificationDetails: _buildDetails(config: config, isUrgent: true),
      payload: sample.id,
    );
    return true;
  }

  Future<List<PendingNotificationRequest>> getScheduledReminders() async {
    if (kIsWeb) return const [];
    await init();
    return _plugin.pendingNotificationRequests();
  }
}