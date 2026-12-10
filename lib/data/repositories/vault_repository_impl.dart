import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:password_manager/data/datasources/secure_key_datasource.dart' show SecureKeyDatasource;
import 'package:password_manager/domain/entities/vault_entity.dart';
import '../../domain/repositories/vault_repository.dart';
import '../../services/crypto_service.dart';
import '../datasources/local/app_database.dart';
import '../models/encrypted_vault_record.dart';
import '../models/vault_backup_bundle.dart';

class VaultRepositoryImpl implements VaultRepository {
  final AppDatabase _db;
  final SecureKeyDatasource _secureStorage;
  final CryptoService _crypto;

  static const _canaryPlaintext = 'OFFLINE_VAULT_VERIFIED_OK_V1';

  VaultRepositoryImpl({
    required AppDatabase db,
    required SecureKeyDatasource secureStorage,
    required CryptoService crypto,
  })  : _db = db,
        _secureStorage = secureStorage,
        _crypto = crypto;

  @override
  Future<bool> isVaultInitialized() async {
    final salt = await _secureStorage.readSalt();
    final canary = await _secureStorage.readCanary();
    return salt != null && canary != null;
  }

  @override
  Future<SecretKey> initializeVault(String masterPassword) async {
    final salt = _crypto.generateSalt();
    final masterKey = await _crypto.deriveMasterKey(
      masterPassword: masterPassword,
      salt: salt,
    );

    final encryptedCanary = await _crypto.encryptPayload(
      plaintext: _canaryPlaintext,
      masterKey: masterKey,
    );

    await _secureStorage.writeSalt(base64Encode(salt));
    await _secureStorage.writeCanary(encryptedCanary);
    return masterKey;
  }

  @override
  Future<SecretKey?> unlockVault(String masterPassword) async {
    final saltB64 = await _secureStorage.readSalt();
    final canaryB64 = await _secureStorage.readCanary();
    if (saltB64 == null || canaryB64 == null) return null;

    final candidateKey = await _crypto.deriveMasterKey(
      masterPassword: masterPassword,
      salt: base64Decode(saltB64),
    );

    try {
      final decrypted = await _crypto.decryptPayload(
        base64Payload: canaryB64,
        masterKey: candidateKey,
      );
      return decrypted == _canaryPlaintext ? candidateKey : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<VaultEntry>> getAllEntries(SecretKey masterKey) async {
    final rows = await _db.fetchAllRecords();
    final entries = <VaultEntry>[];

    for (final row in rows) {
      final record = EncryptedVaultRecord.fromDriftRow(row);
      final decryptedJson = await _crypto.decryptPayload(
        base64Payload: record.encryptedBlob,
        masterKey: masterKey,
      );

      final map = jsonDecode(decryptedJson) as Map<String, dynamic>;
      entries.add(
        VaultEntry.fromEncryptedMap(
          id: record.id,
          createdAt: DateTime.fromMillisecondsSinceEpoch(record.createdAtMillis),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(record.updatedAtMillis),
          map: map,
        ),
      );
    }

    // Sort favorites first, then most recently updated
    entries.sort((a, b) {
      if (a.isFavorite != b.isFavorite) {
        return a.isFavorite ? -1 : 1;
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });

    return entries;
  }

  @override
  Future<void> saveEntry(VaultEntry entry, SecretKey masterKey) async {
    final plaintextJson = jsonEncode(entry.toEncryptedMap());
    final encryptedBlob = await _crypto.encryptPayload(
      plaintext: plaintextJson,
      masterKey: masterKey,
    );

    await _db.upsertRecord(
      VaultItemsCompanion(
        id: Value(entry.id),
        encryptedBlob: Value(encryptedBlob),
        createdAtMillis: Value(entry.createdAt.millisecondsSinceEpoch),
        updatedAtMillis: Value(entry.updatedAt.millisecondsSinceEpoch),
      ),
    );
  }

  @override
  Future<void> deleteEntry(String id) async {
    await _db.deleteRecord(id);
  }

  @override
  Future<SecretKey> changeMasterPassword({
    required SecretKey currentKey,
    required String newMasterPassword,
  }) async {
    final decryptedEntries = await getAllEntries(currentKey);
    final newSalt = _crypto.generateSalt();
    final newMasterKey = await _crypto.deriveMasterKey(
      masterPassword: newMasterPassword,
      salt: newSalt,
    );

    final newCanary = await _crypto.encryptPayload(
      plaintext: _canaryPlaintext,
      masterKey: newMasterKey,
    );

    final companions = <VaultItemsCompanion>[];
    for (final entry in decryptedEntries) {
      final newBlob = await _crypto.encryptPayload(
        plaintext: jsonEncode(entry.toEncryptedMap()),
        masterKey: newMasterKey,
      );
      companions.add(
        VaultItemsCompanion(
          id: Value(entry.id),
          encryptedBlob: Value(newBlob),
          createdAtMillis: Value(entry.createdAt.millisecondsSinceEpoch),
          updatedAtMillis: Value(entry.updatedAt.millisecondsSinceEpoch),
        ),
      );
    }

    await _db.replaceAllRecords(companions);
    await _secureStorage.writeSalt(base64Encode(newSalt));
    await _secureStorage.writeCanary(newCanary);
    await _secureStorage.deleteBiometricKey();
    await _secureStorage.clearPinData();

    return newMasterKey;
  }

  @override
  Future<void> saveEntriesBatch(
    List<VaultEntry> entries,
    SecretKey masterKey,
  ) async {
    for (final entry in entries) {
      await saveEntry(entry, masterKey);
    }
  }

 @override
  Future<String> exportEncryptedBackup() async {
    final salt = await _secureStorage.readSalt();
    final canary = await _secureStorage.readCanary();
    if (salt == null || canary == null) {
      throw StateError('Vault not initialized.');
    }
    final rows = await _db.fetchAllRecords();
    return VaultBackupBundle(
      exportedAt: DateTime.now().toUtc(),
      saltBase64: salt,
      canaryBase64: canary,
      records: rows.map(EncryptedVaultRecord.fromDriftRow).toList(),
    ).toJsonString();
  }

  @override
  Future<VaultRestoreSummary?> importEncryptedBackup({
    required String backupJson,
    required String backupMasterPassword,
    required SecretKey currentMasterKey,
    required VaultImportMode mode,
  }) async {
    final bundle = VaultBackupBundle.fromJsonString(backupJson);
    final backupKey = await _crypto.deriveMasterKey(
      masterPassword: backupMasterPassword,
      salt: base64Decode(bundle.saltBase64),
    );

    try {
      final verified = await _crypto.decryptPayload(
        base64Payload: bundle.canaryBase64,
        masterKey: backupKey,
      );
      if (verified != _canaryPlaintext) return null;
    } catch (_) {
      return null;
    }

    // Decrypt all entries from the backup bundle using its derived backupKey
    final backupEntries = <VaultEntry>[];
    for (final record in bundle.records) {
      final plaintextJson = await _crypto.decryptPayload(
        base64Payload: record.encryptedBlob,
        masterKey: backupKey,
      );
      final map = jsonDecode(plaintextJson) as Map<String, dynamic>;
      backupEntries.add(
        VaultEntry.fromEncryptedMap(
          id: record.id,
          createdAt: DateTime.fromMillisecondsSinceEpoch(record.createdAtMillis),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(record.updatedAtMillis),
          map: map,
        ),
      );
    }

    if (mode == VaultImportMode.replaceEntireVault) {
      final companions = bundle.records
          .map(
            (r) => VaultItemsCompanion(
              id: Value(r.id),
              encryptedBlob: Value(r.encryptedBlob),
              createdAtMillis: Value(r.createdAtMillis),
              updatedAtMillis: Value(r.updatedAtMillis),
            ),
          )
          .toList();

      await _db.replaceAllRecords(companions);
      await _secureStorage.writeSalt(bundle.saltBase64);
      await _secureStorage.writeCanary(bundle.canaryBase64);
      await _secureStorage.deleteBiometricKey();
      await _secureStorage.clearPinData();

      return VaultRestoreSummary(
        activeMasterKey: backupKey,
        importedCount: backupEntries.length,
      );
    }

    // Merge mode: re-encrypt backup entries with currentMasterKey & skip exact duplicates
    final existingEntries = await getAllEntries(currentMasterKey);
    final existingSignatures = existingEntries
        .map((e) => '${e.type.name}|${e.title.toLowerCase()}|${e.username.toLowerCase()}|${e.password}')
        .toSet();
    final existingIds = existingEntries.map((e) => e.id).toSet();

    int imported = 0;
    int skipped = 0;

    for (final entry in backupEntries) {
      final sig =
          '${entry.type.name}|${entry.title.toLowerCase()}|${entry.username.toLowerCase()}|${entry.password}';
      if (existingSignatures.contains(sig)) {
        skipped++;
        continue;
      }

      final targetEntry = existingIds.contains(entry.id)
          ? entry.copyWith(id: '${entry.id}_${DateTime.now().microsecondsSinceEpoch}')
          : entry;

      await saveEntry(targetEntry, currentMasterKey);
      imported++;
    }

    return VaultRestoreSummary(
      activeMasterKey: currentMasterKey,
      importedCount: imported,
      skippedDuplicates: skipped,
    );
  }
}