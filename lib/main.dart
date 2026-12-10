import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/core/security/vault_security_guard.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/provider/vault_session_provider.dart';
import 'package:password_manager/presentation/provider/vault_theme_provider.dart';
import 'package:password_manager/presentation/screens/vault_main_shell.dart';
import 'package:password_manager/presentation/screens/vault_unlock_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: OfflineVaultApp()));
}

class OfflineVaultApp extends ConsumerWidget {
  const OfflineVaultApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initAsync = ref.watch(isVaultInitializedProvider);
    final session = ref.watch(vaultSessionProvider);
    final themeMode = ref.watch(vaultThemeModeProvider);

    return VaultLifecycleGuard(
      isVaultUnlocked: session.isUnlocked,
      onLockRequired: () {
        // Wipes decrypted key from memory & routes back to UnlockScreen
        ref.read(vaultSessionProvider.notifier).lock();
      },
      child: MaterialApp(
        title: 'Latch',
        debugShowCheckedModeBanner: false,
        themeMode: themeMode,
        theme: VaultTheme.light(),
        darkTheme: VaultTheme.dark(),
        builder: (context, child) {
          return child ?? const SizedBox.shrink();
        },
        home: initAsync.when(
          loading: () => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => Scaffold(
            body: Center(child: Text('Initialization error: $err')),
          ),
          data: (isInitialized) {
            if (!isInitialized) {
              return const VaultUnlockScreen(isSetupMode: true);
            }
            if (!session.isUnlocked) {
              return const VaultUnlockScreen(isSetupMode: false);
            }
            return const VaultMainShell();
          },
        ),
      ),
    );
  }
}