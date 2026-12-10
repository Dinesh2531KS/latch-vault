import 'dart:convert';
import 'encrypted_vault_record.dart';

class VaultBackupBundle {
  static const int currentSchemaVersion = 1;
  static const String magicHeader = 'LATCH_VAULT_OFFLINE_BACKUP';

  final String header;
  final int version;
  final DateTime exportedAt;
  final String saltBase64;
  final String canaryBase64;
  final List<EncryptedVaultRecord> records;

  const VaultBackupBundle({
    this.header = magicHeader,
    this.version = currentSchemaVersion,
    required this.exportedAt,
    required this.saltBase64,
    required this.canaryBase64,
    required this.records,
  });

  String toJsonString() {
    return const JsonEncoder.withIndent('  ').convert({
      'header': header,
      'version': version,
      'exportedAt': exportedAt.toUtc().toIso8601String(),
      'saltBase64': saltBase64,
      'canaryBase64': canaryBase64,
      'recordCount': records.length,
      'records': records
          .map(
            (r) => {
              'id': r.id,
              'encryptedBlob': r.encryptedBlob,
              'createdAtMillis': r.createdAtMillis,
              'updatedAtMillis': r.updatedAtMillis,
            },
          )
          .toList(),
    });
  }

  factory VaultBackupBundle.fromJsonString(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid .vault file structure.');
    }

    if (decoded['header'] != magicHeader) {
      throw const FormatException('Unrecognized backup file signature.');
    }

    final salt = decoded['saltBase64'];
    final canary = decoded['canaryBase64'];
    final rawRecords = decoded['records'];

    if (salt is! String ||
        salt.isEmpty ||
        canary is! String ||
        canary.isEmpty ||
        rawRecords is! List) {
      throw const FormatException('Corrupted cryptographic metadata in backup.');
    }

    final parsedRecords = <EncryptedVaultRecord>[];
    for (final item in rawRecords) {
      if (item is Map) {
        final m = Map<String, dynamic>.from(item);
        parsedRecords.add(
          EncryptedVaultRecord(
            id: m['id'] as String,
            encryptedBlob: m['encryptedBlob'] as String,
            createdAtMillis: m['createdAtMillis'] as int,
            updatedAtMillis: m['updatedAtMillis'] as int,
          ),
        );
      }
    }

    return VaultBackupBundle(
      header: decoded['header'] as String,
      version: decoded['version'] as int? ?? 1,
      exportedAt: DateTime.tryParse(decoded['exportedAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
      saltBase64: salt,
      canaryBase64: canary,
      records: parsedRecords,
    );
  }
}