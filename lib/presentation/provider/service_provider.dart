import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/data/datasources/secure_key_datasource.dart';
import 'package:password_manager/services/clipboard_security_service.dart';
import 'package:password_manager/services/password_genertor_service.dart';
import '../../data/datasources/local/app_database.dart';
import '../../data/repositories/vault_repository_impl.dart';
import '../../domain/repositories/vault_repository.dart';
import '../../services/biometric_service.dart';
import '../../services/crypto_service.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final secureKeyDatasourceProvider = Provider<SecureKeyDatasource>((ref) {
  return SecureKeyDatasource();
});

final cryptoServiceProvider = Provider<CryptoService>((ref) {
  return CryptoService();
});

final passwordGeneratorProvider = Provider<PasswordGeneratorService>((ref) {
  return PasswordGeneratorService();
});

final biometricServiceProvider = Provider<BiometricService>((ref) {
  return BiometricService(
    secureStorage: ref.watch(secureKeyDatasourceProvider),
  );
});

final clipboardSecurityProvider = Provider<ClipboardSecurityService>((ref) {
  final service = ClipboardSecurityService();
  ref.onDispose(() => service.dispose());
  return service;
});

final vaultRepositoryProvider = Provider<VaultRepository>((ref) {
  return VaultRepositoryImpl(
    db: ref.watch(appDatabaseProvider),
    secureStorage: ref.watch(secureKeyDatasourceProvider),
    crypto: ref.watch(cryptoServiceProvider),
  );
});

/// Checks on startup whether the user needs Onboarding (Create Master Password) or Unlock
final isVaultInitializedProvider = FutureProvider<bool>((ref) async {
  return ref.watch(vaultRepositoryProvider).isVaultInitialized();
});