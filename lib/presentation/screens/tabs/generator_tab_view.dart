import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/screens/add_edit_screen.dart';
import '../../../core/theme/vault_theme.dart';
import '../../../domain/entities/vault_item_type.dart';

class _PhraseComboOption {
  final String styleLabel;
  final String password;

  const _PhraseComboOption({
    required this.styleLabel,
    required this.password,
  });
}

class GeneratorTabView extends ConsumerStatefulWidget {
  const GeneratorTabView({super.key});

  @override
  ConsumerState<GeneratorTabView> createState() => _GeneratorTabViewState();
}

class _GeneratorTabViewState extends ConsumerState<GeneratorTabView>
    with SingleTickerProviderStateMixin {
  bool _passphraseMode = false;
  double _length = 18;
  int _wordCount = 4;
  bool _upper = true;
  bool _lower = true;
  bool _numbers = true;
  bool _symbols = true;
  String _generatedSecret = '';

  final TextEditingController _phrase1Controller = TextEditingController();
  final TextEditingController _phrase2Controller = TextEditingController();
  List<_PhraseComboOption> _phraseCombos = const [];

  late final AnimationController _spinController;

  static const _wordList = [
    'anchor', 'breeze', 'cipher', 'cobalt', 'delta', 'ember', 'falcon',
    'glacier', 'harbor', 'indigo', 'jasper', 'kinetic', 'lantern', 'marble',
    'nebula', 'obsidian', 'prism', 'quartz', 'ripple', 'summit', 'timber',
    'vortex', 'walnut', 'zenith',
  ];

  static const _symbolPool = '!@#\$%^&*()-_=+[]{}<>?~';
  static const _upperPool = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  static const _lowerPool = 'abcdefghijkmnopqrstuvwxyz';
  static const _digitPool = '23456789';

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _regenerate();
  }

  @override
  void dispose() {
    _phrase1Controller.dispose();
    _phrase2Controller.dispose();
    _spinController.dispose();
    super.dispose();
  }

  bool get _hasAnyPhrase =>
      _phrase1Controller.text.trim().isNotEmpty ||
      _phrase2Controller.text.trim().isNotEmpty;

  void _regenerate() {
    _spinController.forward(from: 0);
    if (_passphraseMode) {
      final rng = Random.secure();
      final words = List.generate(
        _wordCount,
        (_) => _wordList[rng.nextInt(_wordList.length)],
      );
      final pinSuffix = 10 + rng.nextInt(89);
      setState(() {
        _generatedSecret = '${words.join('-')}-$pinSuffix';
        _phraseCombos = _buildPhraseCombos();
      });
    } else {
      final pwd = ref.read(passwordGeneratorProvider).generate(
            length: _length.round(),
            includeUppercase: _upper,
            includeLowercase: _lower,
            includeNumbers: _numbers,
            includeSymbols: _symbols,
          );
      setState(() {
        _generatedSecret = pwd;
        _phraseCombos = _buildPhraseCombos();
      });
    }
  }

  void _regeneratePhraseCombosOnly() {
    setState(() {
      _phraseCombos = _buildPhraseCombos();
    });
  }

  List<_PhraseComboOption> _buildPhraseCombos() {
    final p1Raw = _phrase1Controller.text;
    final p2Raw = _phrase2Controller.text;
    if (p1Raw.trim().isEmpty && p2Raw.trim().isEmpty) {
      return const [];
    }

    final rng = Random.secure();
    final primary = p1Raw.trim().isNotEmpty ? p1Raw : p2Raw;
    final secondary =
        (p1Raw.trim().isNotEmpty && p2Raw.trim().isNotEmpty) ? p2Raw : '';

    final cleanP1 = primary.trim().replaceAll(RegExp(r'\s+'), '_');
    final cleanP2 = secondary.trim().replaceAll(RegExp(r'\s+'), '_');

    String activePool() {
      final buf = StringBuffer();
      if (_upper) buf.write(_upperPool);
      if (_lower) buf.write(_lowerPool);
      if (_numbers) buf.write(_digitPool);
      if (_symbols) buf.write(_symbolPool);
      return buf.isEmpty ? '$_upperPool$_digitPool$_symbolPool' : buf.toString();
    }

    String randomFrom(String charset, int count) {
      return List.generate(
        count,
        (_) => charset[rng.nextInt(charset.length)],
      ).join();
    }

    String symBurst(int count) =>
        randomFrom(_symbols ? _symbolPool : activePool(), count);
    String numBurst(int count) =>
        randomFrom(_numbers ? _digitPool : activePool(), count);
    String upperTag(int count) =>
        randomFrom(_upper ? _upperPool : activePool(), count);

    final combo1 = '$cleanP1${symBurst(6)}${upperTag(3)}'
        '${cleanP2.isNotEmpty ? '_$cleanP2' : ''}';

    final splitPoint = (cleanP1.length / 2).ceil().clamp(1, cleanP1.length);
    final headChars = cleanP1
        .substring(0, splitPoint)
        .toUpperCase()
        .split('')
        .join(',');
    final tailPart =
        splitPoint < cleanP1.length ? cleanP1.substring(splitPoint) : cleanP2;
    final s1 = symBurst(1);
    final s2 = symBurst(1);
    final combo2 =
        '${numBurst(3)}$s1$headChars${numBurst(3)}$s2$tailPart'
        '${cleanP2.isNotEmpty && tailPart != cleanP2 ? '$s1$cleanP2' : ''}';

    final leetTransformed = _applySelectiveLeet(cleanP1, rng);
    final combo3 =
        '${symBurst(1)}$leetTransformed${symBurst(1)}${numBurst(2)}'
        '${cleanP2.isNotEmpty ? '${symBurst(1)}${_applySelectiveLeet(cleanP2, rng)}' : '${symBurst(1)}${upperTag(2)}'}';

    final bridgeTarget = cleanP2.isNotEmpty
        ? cleanP2
        : cleanP1.split('').reversed.join();
    final combo4 =
        '$cleanP1${symBurst(1)}${numBurst(2)}${symBurst(1)}$bridgeTarget${symBurst(1)}';

    final midIdx = (cleanP1.length / 2).floor().clamp(1, cleanP1.length);
    final partA = cleanP1.substring(0, midIdx);
    final partB = midIdx < cleanP1.length ? cleanP1.substring(midIdx) : '';
    final combo5 =
        '${numBurst(2)}${symBurst(1)}$partA'
        '${partB.isNotEmpty ? '${symBurst(1)}$partB' : ''}'
        '${cleanP2.isNotEmpty ? '${symBurst(1)}$cleanP2' : ''}'
        '${symBurst(1)}${numBurst(2)}${upperTag(1)}';

    return [
      _PhraseComboOption(styleLabel: 'Symbol Burst', password: combo1),
      _PhraseComboOption(styleLabel: 'Split Interleave', password: combo2),
      _PhraseComboOption(styleLabel: 'Cipher Leet', password: combo3),
      _PhraseComboOption(
        styleLabel: cleanP2.isNotEmpty ? 'Dual Bridge' : 'Mirror Vault',
        password: combo4,
      ),
      _PhraseComboOption(styleLabel: 'Sandwiched Mix', password: combo5),
    ];
  }

  String _applySelectiveLeet(String input, Random rng) {
    const leetMap = {
      'a': '@',
      'A': '4',
      'e': '3',
      'E': '3',
      'i': '!',
      'I': '1',
      'o': '0',
      'O': '0',
      's': '\$',
      'S': '5',
      't': '7',
      'T': '7',
    };

    final chars = input.split('');
    return List.generate(chars.length, (i) {
      final ch = chars[i];
      if (_symbols || _numbers) {
        if (leetMap.containsKey(ch) && rng.nextBool()) {
          final replacement = leetMap[ch]!;
          final isDigit = RegExp(r'\d').hasMatch(replacement);
          if ((isDigit && _numbers) || (!isDigit && _symbols)) {
            return replacement;
          }
        }
      }
      if (_upper && _lower) {
        return i.isEven ? ch.toUpperCase() : ch.toLowerCase();
      }
      return ch;
    }).join();
  }

  Future<void> _copySecretValue(String value, {String? label}) async {
    if (value.isEmpty) return;
    await ref.read(clipboardSecurityProvider).copySensitiveText(value);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Copied ${label ?? 'secret'} • Auto-wipes in 30s'),
        ),
      );
  }

  void _saveSecretToVault(String secret) {
    if (secret.isEmpty) return;
    final now = DateTime.now();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddEditEntryScreen(
          existingEntry: VaultEntry(
            id: '',
            type: VaultItemType.login,
            title: '',
            password: secret,
            createdAt: now,
            updatedAt: now,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rx = VaultResponsive.of(context, constraints);
        final compact = rx.isCompact;

        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: rx.maxContentWidth),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              top: compact ? 4 : 8,
              bottom: compact ? 20 : 28,
            ),
            child: rx.useSplitLayout
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Column(
                          children: [
                            _buildModeSwitcher(rx),
                            const SizedBox(height: 14),
                            _buildTuningCard(rx),
                            const SizedBox(height: 14),
                            _buildOutputCard(rx),
                          ],
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        flex: 6,
                        child: _buildCustomPhraseSection(rx),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildModeSwitcher(rx),
                      SizedBox(height: compact ? 12 : 14),
                      _buildOutputCard(rx),
                      SizedBox(height: compact ? 12 : 14),
                      _buildTuningCard(rx),
                      SizedBox(height: compact ? 12 : 14),
                      _buildCustomPhraseSection(rx),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildModeSwitcher(VaultResponsive rx) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VaultColors.hairline),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTab(
              label: 'Random',
              fontSize: rx.sp(13),
              active: !_passphraseMode,
              onTap: () {
                setState(() => _passphraseMode = false);
                _regenerate();
              },
            ),
          ),
          Expanded(
            child: _ModeTab(
              label: 'Passphrase',
              fontSize: rx.sp(13),
              active: _passphraseMode,
              onTap: () {
                setState(() => _passphraseMode = true);
                _regenerate();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOutputCard(VaultResponsive rx) {
    final compact = rx.isCompact;

    final copyButton = ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: VaultColors.primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: EdgeInsets.symmetric(vertical: compact ? 10 : 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
      onPressed: () => _copySecretValue(_generatedSecret),
      icon: Icon(LucideIcons.copy, size: compact ? 15 : 17),
      label: Text(
        'Copy Secret',
        style: VaultTextStyles.heading(rx.sp(13.5), color: Colors.white),
      ),
    );

    final saveButton = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: VaultColors.primaryBlue,
        side: BorderSide(color: VaultColors.hairline, width: 1.3),
        padding: EdgeInsets.symmetric(vertical: compact ? 10 : 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
      onPressed: () => _saveSecretToVault(_generatedSecret),
      icon: Icon(LucideIcons.shield_plus, size: compact ? 15 : 17),
      label: Text(
        'Save to Vault',
        style: VaultTextStyles.heading(
          rx.sp(13.5),
          color: VaultColors.primaryBlue,
        ),
      ),
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  _generatedSecret,
                  style: VaultTextStyles.mono(
                    rx.sp(compact ? 17 : 18.5),
                    weight: FontWeight.w700,
                    color: VaultColors.inkDark,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Generate New',
                onPressed: _regenerate,
                icon: RotationTransition(
                  turns: _spinController,
                  child: Icon(
                    LucideIcons.refresh_ccw,
                    size: compact ? 18 : 21,
                    color: VaultColors.primaryBlue,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 12 : 15),
          if (compact) ...[
            SizedBox(width: double.infinity, child: copyButton),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: saveButton),
          ] else
            Row(
              children: [
                Expanded(child: copyButton),
                const SizedBox(width: 10),
                Expanded(child: saveButton),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildCustomPhraseSection(VaultResponsive rx) {
    final compact = rx.isCompact;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(
          color: _hasAnyPhrase
              ? VaultColors.primaryBlue.withValues(alpha: 0.35)
              : VaultColors.hairline,
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: compact ? 30 : 34,
                height: compact ? 30 : 34,
                decoration: BoxDecoration(
                  color: VaultColors.softBlueBg,
                  borderRadius: BorderRadius.circular(compact ? 8 : 10),
                ),
                child: Icon(
                  LucideIcons.sparkles,
                  size: compact ? 15 : 17,
                  color: VaultColors.primaryBlue,
                ),
              ),
              SizedBox(width: compact ? 9 : 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Custom Phrase Mixer',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VaultTextStyles.heading(rx.sp(14.5)),
                    ),
                    Text(
                      'Enter up to 2 phrases (max 16 chars each, spaces allowed)',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: VaultTextStyles.body(
                        rx.sp(11.5),
                        color: VaultColors.inkSlate,
                      ),
                    ),
                  ],
                ),
              ),
              if (_hasAnyPhrase)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Shuffle 5 Combos',
                  onPressed: _regeneratePhraseCombosOnly,
                  icon: Icon(
                    LucideIcons.shuffle,
                    size: compact ? 17 : 19,
                    color: VaultColors.primaryBlue,
                  ),
                ),
            ],
          ),
          SizedBox(height: compact ? 10 : 14),
          if (compact) ...[
            _PhraseInputField(
              rx: rx,
              label: 'Phrase 1',
              hint: 'e.g. Samsung',
              controller: _phrase1Controller,
              onChanged: (_) => _regeneratePhraseCombosOnly(),
            ),
            const SizedBox(height: 8),
            _PhraseInputField(
              rx: rx,
              label: 'Phrase 2 (Optional)',
              hint: 'e.g. Galaxy 26',
              controller: _phrase2Controller,
              onChanged: (_) => _regeneratePhraseCombosOnly(),
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: _PhraseInputField(
                    rx: rx,
                    label: 'Phrase 1',
                    hint: 'e.g. Samsung',
                    controller: _phrase1Controller,
                    onChanged: (_) => _regeneratePhraseCombosOnly(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PhraseInputField(
                    rx: rx,
                    label: 'Phrase 2 (Optional)',
                    hint: 'e.g. Galaxy 26',
                    controller: _phrase2Controller,
                    onChanged: (_) => _regeneratePhraseCombosOnly(),
                  ),
                ),
              ],
            ),
          if (_phraseCombos.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.symmetric(vertical: compact ? 12 : 14),
              child: Divider(height: 1, color: VaultColors.hairline),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '5 Custom Phrase Combos',
                  style: VaultTextStyles.heading(
                    rx.sp(13),
                    color: VaultColors.inkDark,
                  ),
                ),
                GestureDetector(
                  onTap: _regeneratePhraseCombosOnly,
                  child: Text(
                    'Refresh 5',
                    style: VaultTextStyles.heading(
                      rx.sp(12),
                      color: VaultColors.primaryBlue,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: compact ? 8 : 10),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _phraseCombos.length,
              separatorBuilder: (_, __) => SizedBox(height: compact ? 7 : 8),
              itemBuilder: (context, index) {
                final combo = _phraseCombos[index];
                return _PhraseComboRow(
                  rx: rx,
                  index: index + 1,
                  option: combo,
                  onCopy: () => _copySecretValue(
                    combo.password,
                    label: 'combo #${index + 1}',
                  ),
                  onSave: () => _saveSecretToVault(combo.password),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTuningCard(VaultResponsive rx) {
    final compact = rx.isCompact;

    return Container(
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline),
      ),
      child: _passphraseMode
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Word Count',
                      style: VaultTextStyles.heading(rx.sp(14)),
                    ),
                    Text(
                      '$_wordCount words',
                      style: VaultTextStyles.mono(
                        rx.sp(13),
                        color: VaultColors.primaryBlue,
                      ),
                    ),
                  ],
                ),
                Slider(
                  min: 3,
                  max: 7,
                  divisions: 4,
                  activeColor: VaultColors.primaryBlue,
                  value: _wordCount.toDouble(),
                  onChanged: (v) {
                    setState(() => _wordCount = v.round());
                    _regenerate();
                  },
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Character Length',
                      style: VaultTextStyles.heading(rx.sp(14)),
                    ),
                    Text(
                      '${_length.round()} chars',
                      style: VaultTextStyles.mono(
                        rx.sp(13),
                        color: VaultColors.primaryBlue,
                      ),
                    ),
                  ],
                ),
                Slider(
                  min: 8,
                  max: 32,
                  divisions: 24,
                  activeColor: VaultColors.primaryBlue,
                  value: _length,
                  onChanged: (v) {
                    setState(() => _length = v);
                    _regenerate();
                  },
                ),
                const SizedBox(height: 4),
                _SwitchRow(
                  title: 'Uppercase Letters (A–Z)',
                  fontSize: rx.sp(13.5),
                  value: _upper,
                  onChanged: (v) {
                    if (!v && !_lower && !_numbers && !_symbols) return;
                    setState(() => _upper = v);
                    _regenerate();
                  },
                ),
                _SwitchRow(
                  title: 'Lowercase Letters (a–z)',
                  fontSize: rx.sp(13.5),
                  value: _lower,
                  onChanged: (v) {
                    if (!v && !_upper && !_numbers && !_symbols) return;
                    setState(() => _lower = v);
                    _regenerate();
                  },
                ),
                _SwitchRow(
                  title: 'Numbers (2–9)',
                  fontSize: rx.sp(13.5),
                  value: _numbers,
                  onChanged: (v) {
                    if (!v && !_upper && !_lower && !_symbols) return;
                    setState(() => _numbers = v);
                    _regenerate();
                  },
                ),
                _SwitchRow(
                  title: 'Symbols (!@#\$%&*)',
                  fontSize: rx.sp(13.5),
                  value: _symbols,
                  onChanged: (v) {
                    if (!v && !_upper && !_lower && !_numbers) return;
                    setState(() => _symbols = v);
                    _regenerate();
                  },
                ),
              ],
            ),
    );
  }
}

class _PhraseInputField extends StatelessWidget {
  final VaultResponsive rx;
  final String label;
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const _PhraseInputField({
    required this.rx,
    required this.label,
    required this.hint,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final compact = rx.isCompact;
    final len = controller.text.length;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 7 : 8,
      ),
      decoration: BoxDecoration(
        color: VaultColors.inputFill,
        borderRadius: BorderRadius.circular(compact ? 11 : 13),
        border: Border.all(
          color: len > 0
              ? VaultColors.primaryBlue.withValues(alpha: 0.45)
              : VaultColors.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VaultTextStyles.body(
                    rx.sp(11),
                    weight: FontWeight.w600,
                    color: VaultColors.inkSlate,
                  ),
                ),
              ),
              Text(
                '$len/16',
                style: VaultTextStyles.mono(
                  rx.sp(10),
                  weight: FontWeight.w700,
                  color: len >= 16
                      ? VaultColors.alertAmber
                      : VaultColors.inkSlate,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  maxLength: 16,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(16),
                  ],
                  onChanged: onChanged,
                  style: VaultTextStyles.mono(
                    rx.sp(13.5),
                    weight: FontWeight.w600,
                    color: VaultColors.inkDark,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    hintText: hint,
                    hintStyle: VaultTextStyles.body(
                      rx.sp(12.5),
                      color: VaultColors.inkSlate.withValues(alpha: 0.65),
                    ),
                  ),
                ),
              ),
              if (len > 0)
                GestureDetector(
                  onTap: () {
                    controller.clear();
                    onChanged('');
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      LucideIcons.x,
                      size: compact ? 14 : 15,
                      color: VaultColors.inkSlate,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PhraseComboRow extends StatelessWidget {
  final VaultResponsive rx;
  final int index;
  final _PhraseComboOption option;
  final VoidCallback onCopy;
  final VoidCallback onSave;

  const _PhraseComboRow({
    required this.rx,
    required this.index,
    required this.option,
    required this.onCopy,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final compact = rx.isCompact;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 8 : 9,
      ),
      decoration: BoxDecoration(
        color: VaultColors.inputFill,
        borderRadius: BorderRadius.circular(compact ? 11 : 13),
        border: Border.all(color: VaultColors.hairline),
      ),
      child: Row(
        children: [
          Container(
            width: compact ? 22 : 24,
            height: compact ? 22 : 24,
            decoration: BoxDecoration(
              color: VaultColors.softBlueBg,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Center(
              child: Text(
                '$index',
                style: VaultTextStyles.mono(
                  rx.sp(11),
                  weight: FontWeight.w700,
                  color: VaultColors.primaryBlue,
                ),
              ),
            ),
          ),
          SizedBox(width: compact ? 8 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  option.styleLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VaultTextStyles.body(
                    rx.sp(10.5),
                    weight: FontWeight.w600,
                    color: VaultColors.primaryBlue,
                  ),
                ),
                const SizedBox(height: 1),
                SelectableText(
                  option.password,
                  style: VaultTextStyles.mono(
                    rx.sp(13.5),
                    weight: FontWeight.w700,
                    color: VaultColors.inkDark,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: compact ? EdgeInsets.zero : null,
            constraints: compact
                ? const BoxConstraints(minWidth: 30, minHeight: 30)
                : null,
            tooltip: 'Copy Combo',
            icon: Icon(
              LucideIcons.copy,
              size: compact ? 16 : 17,
              color: VaultColors.primaryBlue,
            ),
            onPressed: onCopy,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: compact ? EdgeInsets.zero : null,
            constraints: compact
                ? const BoxConstraints(minWidth: 30, minHeight: 30)
                : null,
            tooltip: 'Save Combo to Vault',
            icon: Icon(
              LucideIcons.shield_plus,
              size: compact ? 16 : 17,
              color: VaultColors.inkSlate,
            ),
            onPressed: onSave,
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final double fontSize;
  final bool active;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.fontSize,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: active ? VaultColors.primaryBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VaultTextStyles.heading(
              fontSize,
              color: active ? Colors.white : VaultColors.inkSlate,
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final String title;
  final double fontSize;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.title,
    required this.fontSize,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: VaultTextStyles.body(fontSize),
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(
            value: value,
            activeThumbColor: VaultColors.primaryBlue,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}