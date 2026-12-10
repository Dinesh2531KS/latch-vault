import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/presentation/provider/vault_session_provider.dart';

class AutoLockWrapper extends ConsumerStatefulWidget {
  final Widget child;
  final Duration backgroundTimeout;

  const AutoLockWrapper({
    super.key,
    required this.child,
    this.backgroundTimeout = const Duration(seconds: 30),
  });

  @override
  ConsumerState<AutoLockWrapper> createState() => _AutoLockWrapperState();
}

class _AutoLockWrapperState extends ConsumerState<AutoLockWrapper>
    with WidgetsBindingObserver {
  Timer? _lockTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isUnlocked = ref.read(vaultSessionProvider).isUnlocked;
    if (!isUnlocked) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _lockTimer?.cancel();
      _lockTimer = Timer(widget.backgroundTimeout, () {
        if (mounted) {
          ref.read(vaultSessionProvider.notifier).lock();
        }
      });
    } else if (state == AppLifecycleState.resumed) {
      _lockTimer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}