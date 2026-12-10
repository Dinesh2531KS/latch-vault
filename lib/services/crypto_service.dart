import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

class CryptoService {
  final _aesGcm = AesGcm.with256bits();

  static const int _argon2Parallelism = 2;
  static const int _argon2MemoryKiB = 65536; // 64 MB
  static const int _argon2Iterations = 3;
  static const int _keyLengthBytes = 32; // 256-bit

  /// Generates a cryptographically secure 128-bit random salt
  Uint8List generateSalt() {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
  }

  /// Derives a 256-bit Master Key in a background Isolate so the UI never stutters
  Future<SecretKey> deriveMasterKey({
    required String masterPassword,
    required Uint8List salt,
  }) async {
    final keyBytes = await Isolate.run(() async {
      final argon2 = Argon2id(
        parallelism: _argon2Parallelism,
        memory: _argon2MemoryKiB,
        iterations: _argon2Iterations,
        hashLength: _keyLengthBytes,
      );

      final derivedKey = await argon2.deriveKeyFromPassword(
        password: masterPassword,
        nonce: salt,
      );

      final bytes = await derivedKey.extractBytes();
      return Uint8List.fromList(bytes);
    });

    return SecretKey(keyBytes);
  }

  /// Encrypts plaintext using AES-256-GCM with a unique 96-bit nonce per record
  Future<String> encryptPayload({
    required String plaintext,
    required SecretKey masterKey,
  }) async {
    final nonce = _aesGcm.newNonce();
    final secretBox = await _aesGcm.encrypt(
      utf8.encode(plaintext),
      secretKey: masterKey,
      nonce: nonce,
    );

    // Format: [12-byte Nonce] + [Ciphertext] + [16-byte GCM Authentication Tag]
    final combined = Uint8List.fromList([
      ...secretBox.nonce,
      ...secretBox.cipherText,
      ...secretBox.mac.bytes,
    ]);

    return base64Encode(combined);
  }

  /// Decrypts and verifies authenticity. Throws SecretBoxAuthenticationError on tampering.
  Future<String> decryptPayload({
    required String base64Payload,
    required SecretKey masterKey,
  }) async {
    final combined = base64Decode(base64Payload);
    if (combined.length < 28) {
      throw const FormatException('Corrupted encrypted payload.');
    }

    final nonce = combined.sublist(0, 12);
    final macBytes = combined.sublist(combined.length - 16);
    final cipherText = combined.sublist(12, combined.length - 16);

    final secretBox = SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(macBytes),
    );

    final clearBytes = await _aesGcm.decrypt(
      secretBox,
      secretKey: masterKey,
    );

    return utf8.decode(clearBytes);
  }
}