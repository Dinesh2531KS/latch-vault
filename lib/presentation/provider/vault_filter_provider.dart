import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import '../../domain/entities/vault_item_type.dart';
import 'vault_session_provider.dart';

const List<String> kVaultCanonicalFolders = [
  'Personal',
  'Work',
  'Banking',
  'Family',
  'Investments',
];

/// Normalizes any stored folder string (including legacy/case/typo variants)
/// into one of the 5 canonical vault folders, defaulting to 'Personal'.
String normalizeVaultFolder(String? raw) {
  final cleaned = (raw ?? '').trim().toLowerCase();
  if (cleaned.isEmpty) return 'Personal';

  switch (cleaned) {
    case 'work':
      return 'Work';
    case 'banking':
    case 'bank':
      return 'Banking';
    case 'family':
      return 'Family';
    case 'investments':
    case 'investment':
    case 'investements':
      return 'Investments';
    case 'personal':
    default:
      return 'Personal';
  }
}

final searchQueryProvider = StateProvider<String>((ref) => '');
final selectedCategoryProvider = StateProvider<String>((ref) => 'All');
final selectedFolderProvider = StateProvider<String>((ref) => 'All');

final filteredVaultEntriesProvider = Provider<List<VaultEntry>>((ref) {
  final entries = ref.watch(vaultSessionProvider).entries;
  final query = ref.watch(searchQueryProvider).trim().toLowerCase();
  final category = ref.watch(selectedCategoryProvider);
  final selectedFolder = ref.watch(selectedFolderProvider);

  final filtered = entries.where((entry) {
    final matchesCategory = category == 'All' ||
        entry.type.filterLabel.toLowerCase() == category.toLowerCase();

    final normalizedFolder = normalizeVaultFolder(entry.folder);
    final matchesFolder = selectedFolder == 'All' ||
        normalizedFolder.toLowerCase() == selectedFolder.toLowerCase();

    final matchesQuery = query.isEmpty ||
        entry.title.toLowerCase().contains(query) ||
        entry.username.toLowerCase().contains(query) ||
        normalizedFolder.toLowerCase().contains(query) ||
        (entry.websiteUrl?.toLowerCase().contains(query) ?? false) ||
        (entry.notes?.toLowerCase().contains(query) ?? false);

    return matchesCategory && matchesFolder && matchesQuery;
  }).toList();

  // Display all matching vault data cleanly: favorites first, then most recently updated
  filtered.sort((a, b) {
    if (a.isFavorite != b.isFavorite) {
      return a.isFavorite ? -1 : 1;
    }
    return b.updatedAt.compareTo(a.updatedAt);
  });

  return filtered;
});

class VaultSecurityAudit {
  final List<VaultEntry> weakEntries;
  final List<VaultEntry> reusedEntries;

  const VaultSecurityAudit({
    required this.weakEntries,
    required this.reusedEntries,
  });

  int get totalIssues => weakEntries.length + reusedEntries.length;
}

final vaultAuditProvider = Provider<VaultSecurityAudit>((ref) {
  final entries = ref.watch(vaultSessionProvider).entries;

  final credentialEntries = entries
      .where((e) => e.type != VaultItemType.secureNote && e.password.isNotEmpty)
      .toList();

  final weakEntries = credentialEntries
      .where((e) =>
          e.strength == PasswordStrength.weak ||
          e.strength == PasswordStrength.fair)
      .toList();

  final passwordCounts = <String, int>{};
  for (final e in credentialEntries) {
    passwordCounts[e.password] = (passwordCounts[e.password] ?? 0) + 1;
  }

  final reusedEntries = credentialEntries
      .where((e) => (passwordCounts[e.password] ?? 0) > 1)
      .toList();

  return VaultSecurityAudit(
    weakEntries: weakEntries,
    reusedEntries: reusedEntries,
  );
});