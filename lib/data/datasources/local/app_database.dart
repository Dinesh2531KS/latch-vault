import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:password_manager/data/datasources/local/vault_table.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [VaultItems])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  // Fetch all encrypted records ordered by last updated
  Future<List<VaultItemRow>> fetchAllRecords() {
    return (select(vaultItems)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAtMillis)]))
        .get();
  }

  // Insert or update a single encrypted record
  Future<void> upsertRecord(VaultItemsCompanion entry) {
    return into(vaultItems).insertOnConflictUpdate(entry);
  }

  // Batch insert (used during offline backup restore or Master Password rotation)
  Future<void> replaceAllRecords(List<VaultItemsCompanion> entries) async {
    await transaction(() async {
      await delete(vaultItems).go();
      await batch((batch) {
        batch.insertAll(vaultItems, entries);
      });
    });
  }

  // Delete a specific entry
  Future<int> deleteRecord(String id) {
    return (delete(vaultItems)..where((t) => t.id.equals(id))).go();
  }

  // Wipe entire database
  Future<int> wipeAllRecords() => delete(vaultItems).go();
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'offline_vault.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}