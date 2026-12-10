import 'dart:io';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:password_manager/domain/repositories/vault_repository.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/provider/vault_session_provider.dart';
import 'package:password_manager/services/vault_csv_import_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class VaultTransferState {
  final bool isProcessing;
  final String? statusMessage;
  final String? errorMessage;
  final File? lastExportedFile;

  const VaultTransferState({
    this.isProcessing = false,
    this.statusMessage,
    this.errorMessage,
    this.lastExportedFile,
  });

  VaultTransferState copyWith({
    bool? isProcessing,
    String? statusMessage,
    String? errorMessage,
    File? lastExportedFile,
  }) {
    return VaultTransferState(
      isProcessing: isProcessing ?? this.isProcessing,
      statusMessage: statusMessage,
      errorMessage: errorMessage,
      lastExportedFile: lastExportedFile ?? this.lastExportedFile,
    );
  }
}

final vaultCsvImportServiceProvider = Provider<VaultCsvImportService>(
  (_) => VaultCsvImportService(),
);

final vaultTransferProvider =
    StateNotifierProvider<VaultTransferNotifier, VaultTransferState>((ref) {
  return VaultTransferNotifier(ref);
});

class VaultTransferNotifier extends StateNotifier<VaultTransferState> {
  final Ref _ref;

  VaultTransferNotifier(this._ref) : super(const VaultTransferState());

  void clearMessages() {
    state = state.copyWith(statusMessage: null, errorMessage: null);
  }

  /// Exports an AES-256-GCM encrypted `.vault` bundle and optionally triggers OS share sheet.
  Future<File?> exportEncryptedVault({bool shareAfterExport = false}) async {
    state = state.copyWith(
      isProcessing: true,
      statusMessage: null,
      errorMessage: null,
    );

    try {
      final repo = _ref.read(vaultRepositoryProvider);
      final jsonBundle = await repo.exportEncryptedBackup();

      final dir = await getApplicationDocumentsDirectory();
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
      final file = File('${dir.path}/latch_backup_$stamp.vault');
      await file.writeAsString(jsonBundle);

      if (shareAfterExport) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path)],
            subject: 'Latch Vault Encrypted Backup ($stamp)',
          ),
        );
      }

      final count = _ref.read(vaultSessionProvider).entries.length;
      state = state.copyWith(
        isProcessing: false,
        lastExportedFile: file,
        statusMessage: 'Exported $count encrypted items to ${file.uri.pathSegments.last}',
      );
      return file;
    } catch (e) {
      state = state.copyWith(
        isProcessing: false,
        errorMessage: 'Export failed: $e',
      );
      return null;
    }
  }

  /// Imports and decrypts an external `.vault` backup file.
  Future<bool> importEncryptedVaultFile({
    required File file,
    required String backupMasterPassword,
    required VaultImportMode mode,
  }) async {
    final session = _ref.read(vaultSessionProvider);
    final currentKey = session.masterKey;
    if (currentKey == null) {
      state = state.copyWith(errorMessage: 'Unlock vault before importing.');
      return false;
    }

    state = state.copyWith(
      isProcessing: true,
      statusMessage: null,
      errorMessage: null,
    );

    try {
      final rawJson = await file.readAsString();
      final repo = _ref.read(vaultRepositoryProvider);

      final summary = await repo.importEncryptedBackup(
        backupJson: rawJson,
        backupMasterPassword: backupMasterPassword,
        currentMasterKey: currentKey,
        mode: mode,
      );

      if (summary == null) {
        state = state.copyWith(
          isProcessing: false,
          errorMessage: 'Incorrect backup Master Password or tampered file.',
        );
        return false;
      }

      await _refreshSessionAfterRestore(summary.activeMasterKey, mode);

      final dupNote = summary.skippedDuplicates > 0
          ? ' (${summary.skippedDuplicates} duplicates skipped)'
          : '';
      state = state.copyWith(
        isProcessing: false,
        statusMessage: 'Restored ${summary.importedCount} items$dupNote',
      );
      return true;
    } on FormatException catch (e) {
      state = state.copyWith(
        isProcessing: false,
        errorMessage: e.message,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isProcessing: false,
        errorMessage: 'Restore failed: $e',
      );
      return false;
    }
  }

  /// Parses a plaintext Chrome/Bitwarden CSV and encrypts each item into SQLite.
  Future<bool> importCsvFile(File file) async {
    final session = _ref.read(vaultSessionProvider);
    final currentKey = session.masterKey;
    if (currentKey == null) {
      state = state.copyWith(errorMessage: 'Unlock vault before importing.');
      return false;
    }

    state = state.copyWith(
      isProcessing: true,
      statusMessage: null,
      errorMessage: null,
    );

    try {
      final rawCsv = await file.readAsString();
      final parser = _ref.read(vaultCsvImportServiceProvider);
      final parsed = parser.parseCsv(rawCsv);

      if (parsed.entries.isEmpty) {
        state = state.copyWith(
          isProcessing: false,
          errorMessage: 'No valid login or note rows found in CSV.',
        );
        return false;
      }

      // Deduplicate against existing entries in RAM
      final existingSignatures = session.entries
          .map((e) => '${e.title.toLowerCase()}|${e.username.toLowerCase()}|${e.password}')
          .toSet();

      final newEntries = parsed.entries.where((e) {
        final sig =
            '${e.title.toLowerCase()}|${e.username.toLowerCase()}|${e.password}';
        return !existingSignatures.contains(sig);
      }).toList();

      final repo = _ref.read(vaultRepositoryProvider);
      await repo.saveEntriesBatch(newEntries, currentKey);
      await _ref.read(vaultSessionProvider.notifier).reloadEntries();

      final skippedTotal =
          parsed.skippedRows + (parsed.entries.length - newEntries.length);

      state = state.copyWith(
        isProcessing: false,
        statusMessage:
            'Encrypted & imported ${newEntries.length} items ($skippedTotal skipped)',
      );
      return true;
    } on FormatException catch (e) {
      state = state.copyWith(
        isProcessing: false,
        errorMessage: e.message,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isProcessing: false,
        errorMessage: 'CSV import failed: $e',
      );
      return false;
    }
  }

  Future<void> _refreshSessionAfterRestore(
    SecretKey activeKey,
    VaultImportMode mode,
  ) async {
    final notifier = _ref.read(vaultSessionProvider.notifier);
    if (mode == VaultImportMode.replaceEntireVault) {
      await notifier.applyReplacedVaultKey(activeKey);
    } else {
      await notifier.reloadEntries();
    }
  }
}