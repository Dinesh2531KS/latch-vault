import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureKeyDatasource {
  final FlutterSecureStorage _storage;

  SecureKeyDatasource({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                resetOnError: false,
              ),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  static const _saltKey = 'vault_argon2_salt_v1';
  static const _canaryKey = 'vault_aes_canary_v1';
  static const _biometricKey = 'vault_biometric_wrapped_key_v1';

  // Quick 6-digit PIN keys
  static const _pinHashKey = 'vault_quick_pin_hash_v1';
  static const _pinSaltKey = 'vault_quick_pin_salt_v1';
  static const _pinWrappedKey = 'vault_pin_wrapped_key_v1';
  static const _pinAttemptsKey = 'vault_pin_attempts_v1';

  // --- Master Key Salt & Canary ---
  Future<String?> readSalt() => _storage.read(key: _saltKey);
  Future<void> writeSalt(String base64Salt) =>
      _storage.write(key: _saltKey, value: base64Salt);

  Future<String?> readCanary() => _storage.read(key: _canaryKey);
  Future<void> writeCanary(String base64Canary) =>
      _storage.write(key: _canaryKey, value: base64Canary);

  // --- Biometric Wrapped Key ---
  Future<String?> readBiometricKey() => _storage.read(key: _biometricKey);
  Future<void> writeBiometricKey(String base64Key) =>
      _storage.write(key: _biometricKey, value: base64Key);
  Future<void> deleteBiometricKey() => _storage.delete(key: _biometricKey);

  // --- 6-Digit PIN Storage, Hashing & Brute-Force Protection ---
  Future<String?> readPinHash() => _storage.read(key: _pinHashKey);
  Future<void> writePinHash(String hash) =>
      _storage.write(key: _pinHashKey, value: hash);

  Future<String?> readPinSalt() => _storage.read(key: _pinSaltKey);
  Future<void> writePinSalt(String base64Salt) =>
      _storage.write(key: _pinSaltKey, value: base64Salt);

  Future<String?> readPinWrappedKey() => _storage.read(key: _pinWrappedKey);
  Future<void> writePinWrappedKey(String base64Key) =>
      _storage.write(key: _pinWrappedKey, value: base64Key);

  Future<int> readPinAttempts() async {
    final val = await _storage.read(key: _pinAttemptsKey);
    return int.tryParse(val ?? '0') ?? 0;
  }

  Future<void> writePinAttempts(int count) =>
      _storage.write(key: _pinAttemptsKey, value: count.toString());

  Future<bool> hasQuickPin() async {
    final hash = await readPinHash();
    final key = await readPinWrappedKey();
    return hash != null && key != null;
  }

  /// Hashes a 6-digit PIN with a fresh random salt and saves the wrapped Master Key
  Future<void> saveQuickPin({
    required String sixDigitPin,
    required String base64MasterKey,
  }) async {
    final random = Random.secure();
    final pinSalt = Uint8List.fromList(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    final pinHash = await _computePinHash(sixDigitPin, pinSalt);

    await writePinSalt(base64Encode(pinSalt));
    await writePinHash(pinHash);
    await writePinWrappedKey(base64MasterKey);
    await writePinAttempts(0);
  }

  /// Verifies an entered 6-digit PIN against the stored salted SHA-256 hash
  Future<bool> verifyQuickPin(String candidatePin) async {
    final storedHash = await readPinHash();
    final storedSaltB64 = await readPinSalt();
    if (storedHash == null || storedSaltB64 == null) return false;

    final candidateHash = await _computePinHash(
      candidatePin,
      base64Decode(storedSaltB64),
    );
    return candidateHash == storedHash;
  }

  Future<String> _computePinHash(String pin, Uint8List salt) async {
    final digest = await Sha256().hash([
      ...salt,
      ...utf8.encode(pin),
    ]);
    return base64Encode(digest.bytes);
  }

  Future<void> clearPinData() async {
    await _storage.delete(key: _pinHashKey);
    await _storage.delete(key: _pinSaltKey);
    await _storage.delete(key: _pinWrappedKey);
    await _storage.delete(key: _pinAttemptsKey);
  }

  Future<void> clearAllVaultMetadata() async {
    await _storage.delete(key: _saltKey);
    await _storage.delete(key: _canaryKey);
    await _storage.delete(key: _biometricKey);
    await clearPinData();
  }
}