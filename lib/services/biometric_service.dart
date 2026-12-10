import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:password_manager/data/datasources/secure_key_datasource.dart';

class BiometricService {
  final LocalAuthentication _localAuth;
  final SecureKeyDatasource _secureStorage;

  BiometricService({
    LocalAuthentication? localAuth,
    required SecureKeyDatasource secureStorage,
  })  : _localAuth = localAuth ?? LocalAuthentication(),
        _secureStorage = secureStorage;

  Future<bool> isBiometricAvailable() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      return canCheck && isSupported;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> isBiometricUnlockEnabled() async {
    final storedKey = await _secureStorage.readBiometricKey();
    return storedKey != null;
  }

  /// Saves the derived Master Key into hardware-backed storage after biometric confirmation
  Future<bool> enableBiometricUnlock(SecretKey masterKey) async {
    final authenticated = await _authenticatePrompt(
      reason: 'Confirm biometrics to enable quick vault unlock',
    );
    if (!authenticated) return false;

    final rawBytes = await masterKey.extractBytes();
    await _secureStorage.writeBiometricKey(base64Encode(rawBytes));
    return true;
  }

  Future<void> disableBiometricUnlock() async {
    await _secureStorage.deleteBiometricKey();
  }

  /// Prompts OS biometric dialog and returns the Master Key if verified
  Future<SecretKey?> unlockWithBiometrics() async {
    final storedB64 = await _secureStorage.readBiometricKey();
    if (storedB64 == null) return null;

    final authenticated = await _authenticatePrompt(
      reason: 'Authenticate to unlock your password vault',
    );
    if (!authenticated) return null;

    final keyBytes = base64Decode(storedB64);
    return SecretKey(keyBytes);
  }

  Future<bool> _authenticatePrompt({required String reason}) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true, // Replaces stickyAuth in local_auth v3+
      );
    } on PlatformException {
      return false;
    }
  }
}