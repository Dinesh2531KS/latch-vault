// lib/presentation/provider/vault_theme_provider.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class VaultThemeModeNotifier extends StateNotifier<ThemeMode> {
  static const _kThemeModeKey = 'latch_theme_mode';
  final FlutterSecureStorage _storage;

  VaultThemeModeNotifier(this._storage) : super(ThemeMode.system) {
    _load();
  }

  Future<void> _load() async {
    final saved = await _storage.read(key: _kThemeModeKey);
    state = switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _storage.write(key: _kThemeModeKey, value: raw);
  }
}

final vaultThemeModeProvider =
    StateNotifierProvider<VaultThemeModeNotifier, ThemeMode>((ref) {
  return VaultThemeModeNotifier(const FlutterSecureStorage());
});