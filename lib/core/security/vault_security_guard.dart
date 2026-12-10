import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum AutoLockTimeout {
  immediateOnBackground('Immediate (on leave)', Duration.zero),
  oneMinute('1 minute', Duration(minutes: 1)),
  fiveMinutes('5 minutes', Duration(minutes: 5)),
  fifteenMinutes('15 minutes', Duration(minutes: 15)),
  never('Never', Duration(days: 3650));

  final String label;
  final Duration duration;
  const AutoLockTimeout(this.label, this.duration);

  static AutoLockTimeout fromStorage(String? raw) {
    return AutoLockTimeout.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AutoLockTimeout.oneMinute,
    );
  }
}

class VaultGuardSettings {
  final AutoLockTimeout timeout;
  final bool flagSecureEnabled;

  const VaultGuardSettings({
    this.timeout = AutoLockTimeout.oneMinute,
    this.flagSecureEnabled = true,
  });

  VaultGuardSettings copyWith({
    AutoLockTimeout? timeout,
    bool? flagSecureEnabled,
  }) {
    return VaultGuardSettings(
      timeout: timeout ?? this.timeout,
      flagSecureEnabled: flagSecureEnabled ?? this.flagSecureEnabled,
    );
  }
}

class ScreenSecurityBridge {
  static const _channel = MethodChannel('com.krypta.vault/screen_security');

  static Future<void> setSecureScreen(bool enabled) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('setSecureScreen', {'enabled': enabled});
    } on MissingPluginException {
      // Safe fallback on desktop/test runners
    }
  }
}

class VaultGuardController extends StateNotifier<VaultGuardSettings> {
  static const _kTimeoutKey = 'vault_auto_lock_timeout';
  static const _kFlagSecureKey = 'vault_flag_secure_enabled';

  final FlutterSecureStorage _storage;

  VaultGuardController(this._storage) : super(const VaultGuardSettings()) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final rawTimeout = await _storage.read(key: _kTimeoutKey);
    final rawSecure = await _storage.read(key: _kFlagSecureKey);
    final flagSecure = rawSecure == null ? true : rawSecure == 'true';

    state = VaultGuardSettings(
      timeout: AutoLockTimeout.fromStorage(rawTimeout),
      flagSecureEnabled: flagSecure,
    );
    await ScreenSecurityBridge.setSecureScreen(flagSecure);
  }

  Future<void> setAutoLockTimeout(AutoLockTimeout timeout) async {
    state = state.copyWith(timeout: timeout);
    await _storage.write(key: _kTimeoutKey, value: timeout.name);
  }

  Future<void> setFlagSecure(bool enabled) async {
    state = state.copyWith(flagSecureEnabled: enabled);
    await _storage.write(key: _kFlagSecureKey, value: enabled.toString());
    await ScreenSecurityBridge.setSecureScreen(enabled);
  }
}

final vaultGuardProvider =
    StateNotifierProvider<VaultGuardController, VaultGuardSettings>((ref) {
  return VaultGuardController(const FlutterSecureStorage());
});

/// Wraps the root MaterialApp / Home shell to enforce idle auto-lock,
/// background lifecycle lock, and FLAG_SECURE synchronization.
class VaultLifecycleGuard extends ConsumerStatefulWidget {
  final Widget child;
  final bool isVaultUnlocked;
  final VoidCallback onLockRequired;

  const VaultLifecycleGuard({
    super.key,
    required this.child,
    required this.isVaultUnlocked,
    required this.onLockRequired,
  });

  @override
  ConsumerState<VaultLifecycleGuard> createState() =>
      _VaultLifecycleGuardState();
}

class _VaultLifecycleGuardState extends ConsumerState<VaultLifecycleGuard>
    with WidgetsBindingObserver {
  Timer? _idleTimer;
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resetIdleTimer();
  }

  @override
  void didUpdateWidget(covariant VaultLifecycleGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVaultUnlocked && !oldWidget.isVaultUnlocked) {
      _backgroundedAt = null;
      _resetIdleTimer();
    } else if (!widget.isVaultUnlocked) {
      _idleTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _triggerLock() {
    _idleTimer?.cancel();
    _backgroundedAt = null;
    if (widget.isVaultUnlocked) {
      widget.onLockRequired();
    }
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    if (!widget.isVaultUnlocked) return;

    final timeout = ref.read(vaultGuardProvider).timeout;
    if (timeout == AutoLockTimeout.never) return;

    // For "Immediate on background", enforce a 60s safety net if left idle in foreground
    final effectiveDuration = timeout == AutoLockTimeout.immediateOnBackground
        ? const Duration(minutes: 1)
        : timeout.duration;

    _idleTimer = Timer(effectiveDuration, _triggerLock);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.isVaultUnlocked) return;
    final timeout = ref.read(vaultGuardProvider).timeout;

    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _idleTimer?.cancel();
        if (timeout == AutoLockTimeout.immediateOnBackground) {
          _triggerLock();
        } else {
          _backgroundedAt ??= DateTime.now();
        }
        break;

      case AppLifecycleState.resumed:
        if (timeout == AutoLockTimeout.never) return;
        if (_backgroundedAt != null) {
          final awayDuration = DateTime.now().difference(_backgroundedAt!);
          _backgroundedAt = null;
          if (awayDuration >= timeout.duration) {
            _triggerLock();
            return;
          }
        }
        _resetIdleTimer();
        break;

      case AppLifecycleState.inactive:
        // Transient system dialogs (e.g., biometric prompt / permission sheet)
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Re-arm timer whenever timeout setting changes
    ref.listen<VaultGuardSettings>(vaultGuardProvider, (prev, next) {
      if (prev?.timeout != next.timeout) {
        _resetIdleTimer();
      }
    });

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _resetIdleTimer(),
      onPointerSignal: (_) => _resetIdleTimer(),
      child: widget.child,
    );
  }
}