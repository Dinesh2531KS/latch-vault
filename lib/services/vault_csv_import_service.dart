import 'package:password_manager/core/constants/vault_presets.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/domain/entities/vault_item_type.dart';
import 'package:uuid/uuid.dart';

class CsvImportParseResult {
  final List<VaultEntry> entries;
  final int skippedRows;

  const CsvImportParseResult({
    required this.entries,
    required this.skippedRows,
  });
}

class VaultCsvImportService {
  static const _uuid = Uuid();

  CsvImportParseResult parseCsv(String rawCsv) {
    final rows = _parseRfc4180Rows(rawCsv);
    if (rows.length < 2) {
      throw const FormatException('CSV file is empty or missing data rows.');
    }

    final headers = rows.first.map((h) => h.trim().toLowerCase()).toList();

    final titleIdx = _findColumn(headers, ['name', 'title', 'account']);
    final urlIdx = _findColumn(headers, ['url', 'login_uri', 'website', 'uri']);
    final userIdx = _findColumn(headers, ['username', 'login_username', 'email', 'login']);
    final passIdx = _findColumn(headers, ['password', 'login_password']);
    final noteIdx = _findColumn(headers, ['note', 'notes', 'extra']);
    final folderIdx = _findColumn(headers, ['folder', 'group', 'category']);
    final favIdx = _findColumn(headers, ['favorite', 'is_favorite']);
    final typeIdx = _findColumn(headers, ['type']);

    if (passIdx == -1 && noteIdx == -1) {
      throw const FormatException(
        'Unsupported CSV format. Expected Chrome or Bitwarden CSV headers.',
      );
    }

    final now = DateTime.now();
    final entries = <VaultEntry>[];
    int skipped = 0;

    for (int r = 1; r < rows.length; r++) {
      final row = rows[r];
      if (row.every((cell) => cell.trim().isEmpty)) continue;

      String cellAt(int idx) =>
          (idx >= 0 && idx < row.length) ? row[idx].trim() : '';

      final rawTitle = cellAt(titleIdx);
      final rawUrl = cellAt(urlIdx);
      final rawUser = cellAt(userIdx);
      final rawPass = cellAt(passIdx);
      final rawNote = cellAt(noteIdx);
      final rawFolder = cellAt(folderIdx);
      final rawType = cellAt(typeIdx).toLowerCase();
      final isFav = cellAt(favIdx) == '1' ||
          cellAt(favIdx).toLowerCase() == 'true';

      final derivedTitle = rawTitle.isNotEmpty
          ? rawTitle
          : _extractHostTitle(rawUrl);

      if (derivedTitle.isEmpty && rawPass.isEmpty && rawNote.isEmpty) {
        skipped++;
        continue;
      }

      final isNote = rawType == 'note' ||
          (rawPass.isEmpty && rawUser.isEmpty && rawNote.isNotEmpty);

      final preset = VaultPresets.matchByTitle(derivedTitle);
      final itemType = isNote
          ? VaultItemType.secureNote
          : (preset?.type ?? VaultItemType.login);

      final folder = rawFolder.isNotEmpty
          ? rawFolder
          : (preset?.defaultFolder ?? 'Personal');

      entries.add(
        VaultEntry(
          id: _uuid.v4(),
          type: itemType,
          title: derivedTitle.isEmpty ? 'Imported Entry' : derivedTitle,
          folder: folder,
          isFavorite: isFav,
          username: isNote ? '' : rawUser,
          password: isNote ? '' : rawPass,
          websiteUrl: (!isNote && rawUrl.isNotEmpty) ? rawUrl : null,
          notes: rawNote.isNotEmpty ? rawNote : null,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    return CsvImportParseResult(entries: entries, skippedRows: skipped);
  }

  int _findColumn(List<String> headers, List<String> candidates) {
    for (final candidate in candidates) {
      final idx = headers.indexOf(candidate);
      if (idx != -1) return idx;
    }
    return -1;
  }

  String _extractHostTitle(String rawUrl) {
    if (rawUrl.isEmpty) return '';
    final uri = Uri.tryParse(
      rawUrl.contains('://') ? rawUrl : 'https://$rawUrl',
    );
    final host = uri?.host ?? '';
    if (host.isEmpty) return rawUrl;
    final clean = host.replaceFirst(RegExp(r'^www\.'), '');
    final parts = clean.split('.');
    if (parts.isEmpty || parts.first.isEmpty) return clean;
    return parts.first[0].toUpperCase() + parts.first.substring(1);
  }

  /// Parses full CSV text respecting quoted commas and multiline cells.
  List<List<String>> _parseRfc4180Rows(String input) {
    final rows = <List<String>>[];
    var currentRow = <String>[];
    final currentCell = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < input.length; i++) {
      final char = input[i];

      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < input.length && input[i + 1] == '"') {
            currentCell.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          currentCell.write(char);
        }
      } else {
        if (char == '"') {
          inQuotes = true;
        } else if (char == ',') {
          currentRow.add(currentCell.toString());
          currentCell.clear();
        } else if (char == '\r' || char == '\n') {
          if (char == '\r' && i + 1 < input.length && input[i + 1] == '\n') {
            i++;
          }
          currentRow.add(currentCell.toString());
          currentCell.clear();
          rows.add(currentRow);
          currentRow = <String>[];
        } else {
          currentCell.write(char);
        }
      }
    }

    if (currentCell.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(currentCell.toString());
      rows.add(currentRow);
    }

    return rows;
  }
}