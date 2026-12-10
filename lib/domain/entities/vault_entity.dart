import 'package:password_manager/domain/entities/vault_item_type.dart';

enum PasswordStrength { weak, fair, strong, veryStrong, notApplicable }

enum PasswordRotationInterval {
  never(null, 'No Expiry'),
  days30(30, 'Every 30 days'),
  days60(60, 'Every 60 days'),
  days90(90, 'Every 90 days'),
  days180(180, 'Every 180 days');

  final int? days;
  final String label;
  const PasswordRotationInterval(this.days, this.label);

  static PasswordRotationInterval fromDays(int? days) {
    if (days == null || days <= 0) return PasswordRotationInterval.never;
    return PasswordRotationInterval.values.firstWhere(
      (e) => e.days == days,
      orElse: () => PasswordRotationInterval.days90,
    );
  }
}

class PasswordHistoryItem {
  final String password;
  final DateTime changedAt;

  const PasswordHistoryItem({
    required this.password,
    required this.changedAt,
  });

  Map<String, dynamic> toJson() => {
        'password': password,
        'changedAt': changedAt.toIso8601String(),
      };

  factory PasswordHistoryItem.fromJson(Map<String, dynamic> json) {
    return PasswordHistoryItem(
      password: json['password'] as String? ?? '',
      changedAt: DateTime.tryParse(json['changedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class VaultEntry {
  static const int maxPasswordHistory = 5;

  final String id;
  final VaultItemType type;
  final String title;
  final String folder;
  final bool isFavorite;
  final String username;
  final String password;
  final String? pin;
  final String? accountNumber;
  final String? routingCode;
  final String? websiteUrl;
  final String? notes;
  final List<PasswordHistoryItem> passwordHistory;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int? rotationDays;
  final DateTime passwordUpdatedAt;

  const VaultEntry({
    required this.id,
    required this.type,
    required this.title,
    this.folder = 'Personal',
    this.isFavorite = false,
    this.username = '',
    this.password = '',
    this.pin,
    this.accountNumber,
    this.routingCode,
    this.websiteUrl,
    this.notes,
    this.passwordHistory = const [],
    required this.createdAt,
    required this.updatedAt,
    this.rotationDays,
    DateTime? passwordUpdatedAt,
  }) : passwordUpdatedAt = passwordUpdatedAt ?? updatedAt;

  /// Confidential bank/PIN entries require extra biometric verification before viewing
  bool get requiresExtraAuth => type == VaultItemType.confidentialBank;

  bool get hasRotationPolicy => rotationDays != null && rotationDays! > 0;

  DateTime? get expiresAt => hasRotationPolicy
      ? passwordUpdatedAt.add(Duration(days: rotationDays!))
      : null;

  int? get daysUntilExpiry {
    final target = expiresAt;
    if (target == null) return null;
    return target.difference(DateTime.now()).inDays;
  }

  bool get isPasswordExpired {
    final target = expiresAt;
    if (target == null) return false;
    return DateTime.now().isAfter(target);
  }

  bool get isPasswordExpiringSoon {
    final target = expiresAt;
    if (target == null || isPasswordExpired) return false;
    final remaining = target.difference(DateTime.now());
    return remaining.inDays <= 7;
  }

  String get expiryBadgeLabel {
    final target = expiresAt;
    if (target == null) return '';
    final diff = target.difference(DateTime.now());
    if (diff.isNegative) {
      final overdueDays = diff.inDays.abs();
      return overdueDays == 0 ? 'Expired today' : 'Expired ${overdueDays}d ago';
    }
    if (diff.inDays == 0) return 'Expires today';
    if (diff.inDays == 1) return 'Expires tomorrow';
    return 'Expires in ${diff.inDays}d';
  }

  /// Builds the updated history list (newest first, max 5 items) when [newPassword]
  /// differs from [previousEntry.password].
  static List<PasswordHistoryItem> buildNextHistory({
    required VaultEntry? previousEntry,
    required String newPassword,
    DateTime? recordedAt,
  }) {
    if (previousEntry == null) return const [];

    final existing = List<PasswordHistoryItem>.from(
      previousEntry.passwordHistory,
    );
    final oldPassword = previousEntry.password;

    if (oldPassword.isEmpty ||
        newPassword.isEmpty ||
        oldPassword == newPassword) {
      return existing.take(maxPasswordHistory).toList();
    }

    // Prevent duplicates if rotating back to an earlier password
    existing.removeWhere((item) => item.password == oldPassword);

    existing.insert(
      0,
      PasswordHistoryItem(
        password: oldPassword,
        changedAt: recordedAt ?? DateTime.now(),
      ),
    );

    return existing.take(maxPasswordHistory).toList();
  }

  VaultEntry copyWith({
    String? id,
    VaultItemType? type,
    String? title,
    String? folder,
    bool? isFavorite,
    String? username,
    String? password,
    String? pin,
    String? accountNumber,
    String? routingCode,
    String? websiteUrl,
    String? notes,
    List<PasswordHistoryItem>? passwordHistory,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? rotationDays,
    bool clearRotationDays = false,
    DateTime? passwordUpdatedAt,
  }) {
    return VaultEntry(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      folder: folder ?? this.folder,
      isFavorite: isFavorite ?? this.isFavorite,
      username: username ?? this.username,
      password: password ?? this.password,
      pin: pin ?? this.pin,
      accountNumber: accountNumber ?? this.accountNumber,
      routingCode: routingCode ?? this.routingCode,
      websiteUrl: websiteUrl ?? this.websiteUrl,
      notes: notes ?? this.notes,
      passwordHistory: passwordHistory ?? this.passwordHistory,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rotationDays:
          clearRotationDays ? null : (rotationDays ?? this.rotationDays),
      passwordUpdatedAt: passwordUpdatedAt ?? this.passwordUpdatedAt,
    );
  }

  PasswordStrength get strength {
    if (type == VaultItemType.secureNote || password.isEmpty) {
      return PasswordStrength.notApplicable;
    }
    int score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 13) score++;
    if (RegExp(r'[A-Z]').hasMatch(password)) score++;
    if (RegExp(r'[a-z]').hasMatch(password)) score++;
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[!@#\$%^&*(),.?":{}|<>_\-+=\[\]\\;/~`]').hasMatch(password)) {
      score++;
    }
    if (score <= 2) return PasswordStrength.weak;
    if (score <= 4) return PasswordStrength.fair;
    if (score == 5) return PasswordStrength.strong;
    return PasswordStrength.veryStrong;
  }

  static List<PasswordHistoryItem> _parseHistory(dynamic raw) {
    if (raw is! List) return const [];
    final result = <PasswordHistoryItem>[];
    for (final item in raw) {
      if (item is Map) {
        final parsed = PasswordHistoryItem.fromJson(
          Map<String, dynamic>.from(item),
        );
        if (parsed.password.isNotEmpty) {
          result.add(parsed);
          if (result.length == maxPasswordHistory) break;
        }
      }
    }
    return result;
  }

  /// Payload map encrypted into SQLite (metadata id/timestamps stay in Drift columns)
  Map<String, dynamic> toEncryptedMap() => {
        'type': type.name,
        'title': title,
        'folder': folder,
        'isFavorite': isFavorite,
        'username': username,
        'password': password,
        'pin': pin,
        'accountNumber': accountNumber,
        'routingCode': routingCode,
        'websiteUrl': websiteUrl,
        'notes': notes,
        'passwordHistory':
            passwordHistory.map((item) => item.toJson()).toList(),
        'rotationDays': rotationDays,
        'passwordUpdatedAt': passwordUpdatedAt.toIso8601String(),
      };

  factory VaultEntry.fromEncryptedMap({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    required Map<String, dynamic> map,
  }) {
    final rawPwdUpdated = map['passwordUpdatedAt'];
    DateTime parsedPwdUpdated = updatedAt;
    if (rawPwdUpdated is String) {
      parsedPwdUpdated = DateTime.tryParse(rawPwdUpdated) ?? updatedAt;
    } else if (rawPwdUpdated is DateTime) {
      parsedPwdUpdated = rawPwdUpdated;
    }

    return VaultEntry(
      id: id,
      type: VaultItemType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => VaultItemType.login,
      ),
      title: map['title'] as String? ?? 'Untitled',
      folder: map['folder'] as String? ?? 'Personal',
      isFavorite: map['isFavorite'] as bool? ?? false,
      username: map['username'] as String? ?? '',
      password: map['password'] as String? ?? '',
      pin: map['pin'] as String?,
      accountNumber: map['accountNumber'] as String?,
      routingCode: map['routingCode'] as String?,
      websiteUrl: map['websiteUrl'] as String?,
      notes: map['notes'] as String?,
      passwordHistory: _parseHistory(map['passwordHistory']),
      createdAt: createdAt,
      updatedAt: updatedAt,
      rotationDays: (map['rotationDays'] as num?)?.toInt(),
      passwordUpdatedAt: parsedPwdUpdated,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        ...toEncryptedMap(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory VaultEntry.fromJson(Map<String, dynamic> json) {
    return VaultEntry.fromEncryptedMap(
      id: json['id'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      map: json,
    );
  }
}