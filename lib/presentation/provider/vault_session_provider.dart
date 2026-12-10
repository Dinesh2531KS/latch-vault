import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:password_manager/data/datasources/secure_key_datasource.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/provider/vault_expiry_provider.dart';
import '../../domain/repositories/vault_repository.dart';
import '../../services/biometric_service.dart';

class VaultSessionState {
  final SecretKey? masterKey;
  final List<VaultEntry> entries;
  final bool isLoading;
  final bool isSaving;
  final String? errorMessage;

  const VaultSessionState({
    this.masterKey,
    this.entries = const [],
    this.isLoading = false,
    this.isSaving = false,
    this.errorMessage,
  });

  bool get isUnlocked => masterKey != null;

  VaultSessionState copyWith({
    SecretKey? masterKey,
    List<VaultEntry>? entries,
    bool? isLoading,
    bool? isSaving,
    String? errorMessage,
    bool clearMasterKey = false,
  }) {
    return VaultSessionState(
      masterKey: clearMasterKey ? null : (masterKey ?? this.masterKey),
      entries: entries ?? this.entries,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: errorMessage,
    );
  }
}

class VaultSessionNotifier extends StateNotifier<VaultSessionState> {
  final VaultRepository _repository;
  final BiometricService _biometrics;
  final Ref _ref;

  VaultSessionNotifier({
    required VaultRepository repository,
    required BiometricService biometrics,
    required Ref ref,
  })  : _repository = repository,
        _biometrics = biometrics,
        _ref = ref,
        super(const VaultSessionState());

  List<VaultEntry> _sortEntries(List<VaultEntry> list) {
    final sorted = [...list];
    sorted.sort((a, b) {
      if (a.isFavorite != b.isFavorite) {
        return a.isFavorite ? -1 : 1;
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return sorted;
  }

  Future<void> _reconcileNotifications(List<VaultEntry> entries) async {
    final config = _ref.read(expiryReminderSettingsProvider);
    await _ref.read(expiryNotificationServiceProvider).reconcileAllEntries(
          entries,
          config: config,
        );
  }

  /// First-time vault setup: Argon2id Master Key + salted SHA-256 Quick PIN
  Future<void> setupNewVaultWithPin({
    required String masterPassword,
    required String sixDigitPin,
    required SecureKeyDatasource secureStorage,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final key = await _repository.initializeVault(masterPassword);
      final rawBytes = await key.extractBytes();
      await secureStorage.saveQuickPin(
        sixDigitPin: sixDigitPin,
        base64MasterKey: base64Encode(rawBytes),
      );

      state = VaultSessionState(
        masterKey: key,
        entries: const [],
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to initialize vault: $e',
      );
    }
  }

  /// Unlock with Master Password
  Future<bool> unlockWithPassword(String masterPassword) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final key = await _repository.unlockVault(masterPassword);
      if (key == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Incorrect Master Password.',
        );
        return false;
      }

      final entries = _sortEntries(await _repository.getAllEntries(key));
      state = VaultSessionState(
        masterKey: key,
        entries: entries,
        isLoading: false,
      );
      await _reconcileNotifications(entries);
      return true;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Decryption failed.',
      );
      return false;
    }
  }

  /// Unlock with 6-digit Quick PIN
  Future<bool> unlockWithPin({
    required String pin,
    required SecureKeyDatasource secureStorage,
  }) async {
    final wrappedKeyB64 = await secureStorage.readPinWrappedKey();
    final hasPin = await secureStorage.hasQuickPin();

    if (!hasPin || wrappedKeyB64 == null) {
      state = state.copyWith(
        errorMessage: 'Quick PIN disabled. Enter Master Password.',
      );
      return false;
    }

    final isMatch = await secureStorage.verifyQuickPin(pin);
    if (!isMatch) {
      final attempts = (await secureStorage.readPinAttempts()) + 1;
      if (attempts >= 5) {
        await secureStorage.clearPinData();
        state = state.copyWith(
          errorMessage: 'Too many attempts. PIN wiped — use Master Password.',
        );
      } else {
        await secureStorage.writePinAttempts(attempts);
        state = state.copyWith(
          errorMessage: 'Incorrect PIN (${5 - attempts} attempts left)',
        );
      }
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    await secureStorage.writePinAttempts(0);

    final key = SecretKey(base64Decode(wrappedKeyB64));
    final entries = _sortEntries(await _repository.getAllEntries(key));

    state = VaultSessionState(
      masterKey: key,
      entries: entries,
      isLoading: false,
    );
    await _reconcileNotifications(entries);
    return true;
  }

  /// Unlock with Biometrics
  Future<bool> unlockWithBiometrics() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final key = await _biometrics.unlockWithBiometrics();
      if (key == null) {
        state = state.copyWith(isLoading: false);
        return false;
      }

      final entries = _sortEntries(await _repository.getAllEntries(key));
      state = VaultSessionState(
        masterKey: key,
        entries: entries,
        isLoading: false,
      );
      await _reconcileNotifications(entries);
      return true;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Biometric unlock failed.',
      );
      return false;
    }
  }

  /// Reloads and decrypts all entries from SQLite using the active in-memory [masterKey]
  /// (used after CSV import or merge-mode `.vault` restore).
  Future<void> reloadEntries() async {
    final key = state.masterKey;
    if (key == null) return;

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final entries = _sortEntries(await _repository.getAllEntries(key));
      state = state.copyWith(
        entries: entries,
        isLoading: false,
      );
      await _reconcileNotifications(entries);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to reload vault entries: $e',
      );
    }
  }

  /// Replaces the active in-memory [masterKey] after a full-vault `.vault` restore
  /// and decrypts the newly restored SQLite records.
  Future<void> applyReplacedVaultKey(SecretKey newMasterKey) async {
    state = state.copyWith(
      isLoading: true,
      masterKey: newMasterKey,
      errorMessage: null,
    );
    try {
      final entries =
          _sortEntries(await _repository.getAllEntries(newMasterKey));
      state = VaultSessionState(
        masterKey: newMasterKey,
        entries: entries,
        isLoading: false,
      );
      await _reconcileNotifications(entries);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load restored vault: $e',
      );
    }
  }

  /// Encrypts & persists a Login, Secure Note, or Confidential Bank/PIN record,
  /// updates the reactive list, and schedules/cancels offline rotation alerts.
  Future<bool> saveEntry(VaultEntry entry) async {
    final key = state.masterKey;
    if (key == null) return false;

    state = state.copyWith(isSaving: true, errorMessage: null);
    try {
      // 1. Encrypt with fresh AES-256-GCM nonce & upsert to Drift SQLite
      await _repository.saveEntry(entry, key);

      // 2. Incrementally update in-memory list (insert or replace by ID)
      final existingIndex = state.entries.indexWhere((e) => e.id == entry.id);
      final updatedList = [...state.entries];
      if (existingIndex >= 0) {
        updatedList[existingIndex] = entry;
      } else {
        updatedList.add(entry);
      }

      state = state.copyWith(
        entries: _sortEntries(updatedList),
        isSaving: false,
      );

      // 3. Sync offline rotation push notification schedule using active template config
      final config = _ref.read(expiryReminderSettingsProvider);
      await _ref.read(expiryNotificationServiceProvider).syncEntryReminder(
            entry,
            config: config,
          );

      return true;
    } catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Failed to encrypt and save item: $e',
      );
      return false;
    }
  }  

  /// Toggles favorite star directly from a card or detail view
  Future<void> toggleFavorite(VaultEntry entry) async {
    final updated = entry.copyWith(
      isFavorite: !entry.isFavorite,
      updatedAt: DateTime.now(),
    );
    await saveEntry(updated);
  }

  /// Deletes an entry from SQLite, updates state immediately, and cancels its reminders
  Future<void> deleteEntry(String id) async {
    if (!state.isUnlocked) return;
    await _repository.deleteEntry(id);
    await _ref.read(expiryNotificationServiceProvider).cancelEntryReminder(id);
    state = state.copyWith(
      entries: state.entries.where((e) => e.id != id).toList(),
    );
  }

  /// Verifies [currentMasterPassword], atomically re-encrypts every item under
  /// [newMasterPassword], and binds a fresh 6-digit Quick PIN (+ biometrics if active).
  Future<String?> rotateMasterPasswordWithPin({
    required String currentMasterPassword,
    required String newMasterPassword,
    required String newSixDigitPin,
    required SecureKeyDatasource secureStorage,
    required bool keepBiometricsEnabled,
  }) async {
    if (state.masterKey == null) return 'Vault is locked.';

    if (newMasterPassword.length < 8) {
      return 'New Master Password must be at least 8 characters.';
    }
    if (newSixDigitPin.length != 6 || int.tryParse(newSixDigitPin) == null) {
      return 'Please set a valid 6-digit Quick PIN.';
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final verifiedCurrentKey =
          await _repository.unlockVault(currentMasterPassword);
      if (verifiedCurrentKey == null) {
        state = state.copyWith(isLoading: false);
        return 'Current Master Password is incorrect.';
      }

      final newKey = await _repository.changeMasterPassword(
        currentKey: verifiedCurrentKey,
        newMasterPassword: newMasterPassword,
      );

      final rawBytes = await newKey.extractBytes();
      await secureStorage.saveQuickPin(
        sixDigitPin: newSixDigitPin,
        base64MasterKey: base64Encode(rawBytes),
      );
      await secureStorage.writePinAttempts(0);

      if (keepBiometricsEnabled) {
        await _biometrics.enableBiometricUnlock(newKey);
      }

      final refreshed = _sortEntries(await _repository.getAllEntries(newKey));
      state = VaultSessionState(
        masterKey: newKey,
        entries: refreshed,
        isLoading: false,
      );
      return null;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to change Master Password: $e',
      );
      return 'Master Password change failed. Original vault unchanged.';
    }
  }

  /// Updates or sets a new 6-digit Quick PIN bound to the active [masterKey].
  Future<String?> updateQuickPin({
    String? currentPin,
    String? currentMasterPassword,
    required String newSixDigitPin,
    required SecureKeyDatasource secureStorage,
  }) async {
    final activeKey = state.masterKey;
    if (activeKey == null) return 'Vault is locked.';

    if (newSixDigitPin.length != 6 || int.tryParse(newSixDigitPin) == null) {
      return 'New Quick PIN must be exactly 6 digits.';
    }

    final hasExistingPin = await secureStorage.hasQuickPin();
    if (hasExistingPin) {
      if (currentPin != null && currentPin.isNotEmpty) {
        final validPin = await secureStorage.verifyQuickPin(currentPin);
        if (!validPin) {
          return 'Current 6-digit PIN is incorrect.';
        }
      } else if (currentMasterPassword != null &&
          currentMasterPassword.isNotEmpty) {
        final verifiedKey =
            await _repository.unlockVault(currentMasterPassword);
        if (verifiedKey == null) {
          return 'Current Master Password is incorrect.';
        }
      } else {
        return 'Enter your current PIN or Master Password to authorize.';
      }
    }

    final rawBytes = await activeKey.extractBytes();
    await secureStorage.saveQuickPin(
      sixDigitPin: newSixDigitPin,
      base64MasterKey: base64Encode(rawBytes),
    );
    await secureStorage.writePinAttempts(0);
    return null;
  }

  /// Immediately clears Master Key and all decrypted items from RAM
  void lock() {
    state = const VaultSessionState();
  }
}

final vaultSessionProvider =
    StateNotifierProvider<VaultSessionNotifier, VaultSessionState>((ref) {
  return VaultSessionNotifier(
    repository: ref.watch(vaultRepositoryProvider),
    biometrics: ref.watch(biometricServiceProvider),
    ref: ref,
  );
});