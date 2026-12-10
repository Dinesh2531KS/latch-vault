import 'dart:math';

class PasswordGeneratorService {
  static const _lowercase = 'abcdefghijkmnopqrstuvwxyz'; // Excludes ambiguous 'l'
  static const _uppercase = 'ABCDEFGHJKLMNPQRSTUVWXYZ';  // Excludes ambiguous 'I', 'O'
  static const _numbers = '23456789';                    // Excludes ambiguous '0', '1'
  static const _symbols = '!@#\$%^&*()-_=+[]{}|;:,.<>?';

  final _random = Random.secure();

  String generate({
    int length = 20,
    bool includeUppercase = true,
    bool includeLowercase = true,
    bool includeNumbers = true,
    bool includeSymbols = true,
  }) {
    final charPools = <String>[];
    if (includeLowercase) charPools.add(_lowercase);
    if (includeUppercase) charPools.add(_uppercase);
    if (includeNumbers) charPools.add(_numbers);
    if (includeSymbols) charPools.add(_symbols);

    if (charPools.isEmpty) {
      charPools.add(_lowercase);
    }

    final effectiveLength = max(length, charPools.length);
    final passwordChars = <String>[];

    // Guarantee at least one character from each selected character set
    for (final pool in charPools) {
      passwordChars.add(pool[_random.nextInt(pool.length)]);
    }

    // Fill remaining length from combined pool
    final allChars = charPools.join();
    for (int i = passwordChars.length; i < effectiveLength; i++) {
      passwordChars.add(allChars[_random.nextInt(allChars.length)]);
    }

    // Cryptographically secure Fisher-Yates shuffle
    for (int i = passwordChars.length - 1; i > 0; i--) {
      final j = _random.nextInt(i + 1);
      final temp = passwordChars[i];
      passwordChars[i] = passwordChars[j];
      passwordChars[j] = temp;
    }

    return passwordChars.join();
  }
}