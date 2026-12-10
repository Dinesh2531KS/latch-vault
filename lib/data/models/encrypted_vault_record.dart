
import 'package:password_manager/data/datasources/local/app_database.dart';

class EncryptedVaultRecord {
  final String id;
  final String encryptedBlob; // Base64(Nonce + AES-256-GCM Ciphertext + MAC)
  final int createdAtMillis;
  final int updatedAtMillis;

  const EncryptedVaultRecord({
    required this.id,
    required this.encryptedBlob,
    required this.createdAtMillis,
    required this.updatedAtMillis,
  });

  factory EncryptedVaultRecord.fromDriftRow(VaultItemRow row) {
    return EncryptedVaultRecord(
      id: row.id,
      encryptedBlob: row.encryptedBlob,
      createdAtMillis: row.createdAtMillis,
      updatedAtMillis: row.updatedAtMillis,
    );
  }
}