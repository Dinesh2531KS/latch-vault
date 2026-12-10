import 'package:cryptography/cryptography.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';

enum VaultImportMode { mergeIntoCurrent, replaceEntireVault }

class VaultRestoreSummary {
  final SecretKey activeMasterKey;
  final int importedCount;
  final int skippedDuplicates;

  const VaultRestoreSummary({
    required this.activeMasterKey,
    required this.importedCount,
    this.skippedDuplicates = 0,
  });
}

abstract class VaultRepository {
  Future<bool> isVaultInitialized();
  Future<SecretKey> initializeVault(String masterPassword);
  Future<SecretKey?> unlockVault(String masterPassword);
  Future<List<VaultEntry>> getAllEntries(SecretKey masterKey);
  Future<void> saveEntry(VaultEntry entry, SecretKey masterKey);
  Future<void> saveEntriesBatch(List<VaultEntry> entries, SecretKey masterKey);
  Future<void> deleteEntry(String id);
  Future<SecretKey> changeMasterPassword({
    required SecretKey currentKey,
    required String newMasterPassword,
  });
  Future<String> exportEncryptedBackup();
  Future<VaultRestoreSummary?> importEncryptedBackup({
    required String backupJson,
    required String backupMasterPassword,
    required SecretKey currentMasterKey,
    required VaultImportMode mode,
  });
}