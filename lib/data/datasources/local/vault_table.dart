import 'package:drift/drift.dart';

@DataClassName('VaultItemRow')
class VaultItems extends Table {
  TextColumn get id => text()();
  TextColumn get encryptedBlob => text()();
  IntColumn get createdAtMillis => integer()();
  IntColumn get updatedAtMillis => integer()();

  @override
  Set<Column> get primaryKey => {id};
}