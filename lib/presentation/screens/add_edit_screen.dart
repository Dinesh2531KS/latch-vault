import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/core/constants/vault_presets.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/domain/entities/vault_item_type.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/provider/vault_expiry_provider.dart';
import 'package:password_manager/presentation/provider/vault_filter_provider.dart';
import 'package:password_manager/presentation/provider/vault_session_provider.dart';
import 'package:password_manager/presentation/widgets/brand_logo_badge.dart';
import 'package:password_manager/presentation/widgets/folder_selector_fields.dart';
import 'package:password_manager/presentation/widgets/preset_selector_field.dart';
import 'package:uuid/uuid.dart';

class AddEditEntryScreen extends ConsumerStatefulWidget {
  final VaultEntry? existingEntry;
  final VaultItemType initialType;

  const AddEditEntryScreen({
    super.key,
    this.existingEntry,
    this.initialType = VaultItemType.login,
  });

  @override
  ConsumerState<AddEditEntryScreen> createState() => _AddEditEntryScreenState();
}

class _AddEditEntryScreenState extends ConsumerState<AddEditEntryScreen>
    with SingleTickerProviderStateMixin {
  late VaultItemType _selectedType;
  late String _selectedFolder;
  late bool _isFavorite;
  late PasswordRotationInterval _rotationInterval;
  VaultPreset? _selectedPreset;

  late final TextEditingController _titleController;
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _pinController;
  late final TextEditingController _accountNumberController;
  late final TextEditingController _routingCodeController;
  late final TextEditingController _websiteController;
  late final TextEditingController _notesController;

  bool _obscurePassword = true;
  bool _obscurePin = true;
  bool _isSaving = false;

  // Generator Engine state
  double _passwordLength = 16;
  bool _includeUpper = true;
  bool _includeLower = true;
  bool _includeNumbers = true;
  bool _includeSymbols = true;

  late final AnimationController _refreshSpinController;

  /// True only when editing a persisted item with a non-empty ID
  bool get _isEditing =>
      widget.existingEntry != null && widget.existingEntry!.id.isNotEmpty;

  @override
  void initState() {
    super.initState();
    final e = widget.existingEntry;
    _selectedType = e?.type ?? widget.initialType;
    _selectedFolder = e != null
        ? normalizeVaultFolder(e.folder)
        : (_selectedType == VaultItemType.confidentialBank
            ? 'Banking'
            : 'Personal');
    _isFavorite = e?.isFavorite ?? false;

    final defaultDays =
        ref.read(expiryReminderSettingsProvider).defaultRotationDays;
    _rotationInterval = e != null
        ? PasswordRotationInterval.fromDays(e.rotationDays)
        : PasswordRotationInterval.fromDays(defaultDays);

    _selectedPreset = e != null ? VaultPresets.matchByTitle(e.title) : null;

    _titleController = TextEditingController(text: e?.title ?? '');
    _usernameController = TextEditingController(text: e?.username ?? '');
    _passwordController = TextEditingController(text: e?.password ?? '');
    _pinController = TextEditingController(text: e?.pin ?? '');
    _accountNumberController =
        TextEditingController(text: e?.accountNumber ?? '');
    _routingCodeController = TextEditingController(text: e?.routingCode ?? '');
    _websiteController = TextEditingController(text: e?.websiteUrl ?? '');
    _notesController = TextEditingController(text: e?.notes ?? '');

    _refreshSpinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );

    if (!_isEditing &&
        _selectedType != VaultItemType.secureNote &&
        _passwordController.text.isEmpty) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _regeneratePassword());
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _pinController.dispose();
    _accountNumberController.dispose();
    _routingCodeController.dispose();
    _websiteController.dispose();
    _notesController.dispose();
    _refreshSpinController.dispose();
    super.dispose();
  }

  void _regeneratePassword() {
    _refreshSpinController.forward(from: 0);
    final generated = ref.read(passwordGeneratorProvider).generate(
          length: _passwordLength.round(),
          includeUppercase: _includeUpper,
          includeLowercase: _includeLower,
          includeNumbers: _includeNumbers,
          includeSymbols: _includeSymbols,
        );
    setState(() => _passwordController.text = generated);
  }

  void _toggleCharset(String key) {
    final activeCount = [
      _includeUpper,
      _includeLower,
      _includeNumbers,
      _includeSymbols,
    ].where((v) => v).length;

    setState(() {
      if (key == 'upper' && (!_includeUpper || activeCount > 1)) {
        _includeUpper = !_includeUpper;
      } else if (key == 'lower' && (!_includeLower || activeCount > 1)) {
        _includeLower = !_includeLower;
      } else if (key == 'num' && (!_includeNumbers || activeCount > 1)) {
        _includeNumbers = !_includeNumbers;
      } else if (key == 'sym' && (!_includeSymbols || activeCount > 1)) {
        _includeSymbols = !_includeSymbols;
      }
    });
    _regeneratePassword();
  }

  Future<void> _copyText(String text, String label) async {
    if (text.isEmpty) return;
    await ref.read(clipboardSecurityProvider).copySensitiveText(text);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Copied $label • Auto-wipes in 30s'),
        ),
      );
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  Future<void> _handleSave() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      _showValidationError('Please enter a title before encrypting.');
      return;
    }

    if (_selectedType == VaultItemType.secureNote &&
        _notesController.text.trim().isEmpty) {
      _showValidationError('Please write your note content before saving.');
      return;
    }

    if (_selectedType == VaultItemType.login &&
        _passwordController.text.isEmpty) {
      _showValidationError('Please enter or generate a password.');
      return;
    }

    if (_selectedType == VaultItemType.confidentialBank &&
        _passwordController.text.isEmpty &&
        _pinController.text.trim().isEmpty) {
      _showValidationError('Enter at least a NetBanking password or a PIN.');
      return;
    }

    setState(() => _isSaving = true);
    final now = DateTime.now();

    final entryId = _isEditing ? widget.existingEntry!.id : const Uuid().v4();
    final newSecret = _selectedType == VaultItemType.secureNote
        ? _notesController.text.trim()
        : _passwordController.text;

    final secretChanged = !_isEditing ||
        (_selectedType == VaultItemType.secureNote
            ? newSecret != (widget.existingEntry!.notes ?? '')
            : (newSecret != widget.existingEntry!.password ||
                _pinController.text.trim() !=
                    (widget.existingEntry!.pin ?? '')));

    final nextHistory = _selectedType == VaultItemType.secureNote
        ? const <PasswordHistoryItem>[]
        : VaultEntry.buildNextHistory(
            previousEntry: _isEditing ? widget.existingEntry : null,
            newPassword: _passwordController.text,
            recordedAt: now,
          );

    final entry = VaultEntry(
      id: entryId,
      type: _selectedType,
      title: title,
      folder: normalizeVaultFolder(_selectedFolder),
      isFavorite: _isFavorite,
      username: _selectedType == VaultItemType.secureNote
          ? ''
          : _usernameController.text.trim(),
      password: _selectedType == VaultItemType.secureNote
          ? ''
          : _passwordController.text,
      pin: _selectedType == VaultItemType.confidentialBank &&
              _pinController.text.trim().isNotEmpty
          ? _pinController.text.trim()
          : null,
      accountNumber: _selectedType == VaultItemType.confidentialBank &&
              _accountNumberController.text.trim().isNotEmpty
          ? _accountNumberController.text.trim()
          : null,
      routingCode: _selectedType == VaultItemType.confidentialBank &&
              _routingCodeController.text.trim().isNotEmpty
          ? _routingCodeController.text.trim()
          : null,
      websiteUrl: _selectedType == VaultItemType.login &&
              _websiteController.text.trim().isNotEmpty
          ? _websiteController.text.trim()
          : null,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      passwordHistory: nextHistory,
      createdAt: _isEditing ? widget.existingEntry!.createdAt : now,
      updatedAt: now,
      rotationDays: _rotationInterval.days,
      passwordUpdatedAt: secretChanged
          ? now
          : widget.existingEntry!.passwordUpdatedAt,
    );

    final saved = await ref.read(vaultSessionProvider.notifier).saveEntry(entry);

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (saved) {
      Navigator.of(context).pop();
    } else {
      final err = ref.read(vaultSessionProvider).errorMessage ??
          'Vault locked or encryption failed. Please unlock and retry.';
      _showValidationError(err);
    }
  }

  Future<void> _handleDelete() async {
    if (!_isEditing) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VaultColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Delete Encrypted Item?',
          style: VaultTextStyles.heading(17),
        ),
        content: Text(
          'This permanently erases "${widget.existingEntry!.title}" from your local SQLite vault.',
          style: VaultTextStyles.body(13.5, color: VaultColors.inkSlate),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: VaultTextStyles.body(13.5, color: VaultColors.inkSlate),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Delete',
              style: VaultTextStyles.heading(
                13.5,
                color: VaultColors.alertCrimson,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref
          .read(vaultSessionProvider.notifier)
          .deleteEntry(widget.existingEntry!.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  void _showValidationError(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: VaultColors.alertCrimson,
          content: Text(msg, style: VaultTextStyles.body(13, color: Colors.white)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final screenRx = VaultResponsive.of(context);
    final compactAppBar = screenRx.isCompact;

    final previewEntry = VaultEntry(
      id: '',
      type: _selectedType,
      title: '',
      password: _passwordController.text,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final activeLogoPreset =
        _selectedPreset ?? VaultPresets.matchByTitle(_titleController.text);

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: VaultResponsive.clampedTextScaler(context),
      ),
      child: Scaffold(
        backgroundColor: VaultColors.canvas,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leadingWidth: compactAppBar ? 38 : 44,
          leading: IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(
              LucideIcons.arrow_left,
              size: compactAppBar ? 20 : 22,
              color: VaultColors.inkDark,
            ),
          ),
          titleSpacing: compactAppBar ? 4 : 8,
          title: Text(
            _isEditing ? 'Edit Item' : 'New Item',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VaultTextStyles.heading(
              screenRx.sp(17.5),
              weight: FontWeight.w600,
            ),
          ),
          actions: [
            IconButton(
              visualDensity: compactAppBar ? VisualDensity.compact : null,
              padding: compactAppBar ? EdgeInsets.zero : null,
              constraints: compactAppBar
                  ? const BoxConstraints(minWidth: 34, minHeight: 34)
                  : null,
              tooltip: _isFavorite ? 'Remove Favorite' : 'Mark Favorite',
              onPressed: () => setState(() => _isFavorite = !_isFavorite),
              icon: Icon(
                _isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                size: compactAppBar ? 20 : 24,
                color: _isFavorite
                    ? VaultColors.alertAmber
                    : VaultColors.inkSlate,
              ),
            ),
            IconButton(
              visualDensity: compactAppBar ? VisualDensity.compact : null,
              padding: compactAppBar ? EdgeInsets.zero : null,
              constraints: compactAppBar
                  ? const BoxConstraints(minWidth: 34, minHeight: 34)
                  : null,
              tooltip: 'Lock Vault',
              onPressed: () {
                ref.read(vaultSessionProvider.notifier).lock();
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
              icon: Icon(
                LucideIcons.lock,
                color: VaultColors.alertCrimson,
                size: compactAppBar ? 18 : 21,
              ),
            ),
            Padding(
              padding: EdgeInsets.only(
                right: compactAppBar ? 8 : 12,
                left: compactAppBar ? 2 : 4,
              ),
              child: GestureDetector(
                onTap: _isSaving ? null : _handleSave,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compactAppBar ? 12 : 18,
                    vertical: compactAppBar ? 7 : 9,
                  ),
                  decoration: BoxDecoration(
                    color: VaultColors.primaryBlue,
                    borderRadius: BorderRadius.circular(compactAppBar ? 10 : 13),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Save',
                          style: VaultTextStyles.heading(
                            screenRx.sp(14),
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final rx = VaultResponsive.of(context, constraints);
              final isNote = _selectedType == VaultItemType.secureNote;
              final useSplit = rx.useSplitLayout && !isNote;

              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isNote && rx.isTablet ? 680 : rx.maxContentWidth,
                  ),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      rx.horizontalPadding,
                      rx.isCompact ? 4 : 6,
                      rx.horizontalPadding,
                      rx.isCompact ? 20 : 28,
                    ),
                    child: useSplit
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 5,
                                child: Column(
                                  children: [
                                    _buildIdentityCard(rx, activeLogoPreset),
                                    const SizedBox(height: 16),
                                    _buildRotationPolicyCard(rx),
                                    const SizedBox(height: 16),
                                    _buildNotesCard(rx),
                                    if (_isEditing) ...[
                                      const SizedBox(height: 18),
                                      _buildDeleteButton(rx),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                flex: 6,
                                child: _buildCredentialsCard(rx, previewEntry),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              _buildIdentityCard(rx, activeLogoPreset),
                              SizedBox(height: rx.isCompact ? 10 : 14),
                              if (!isNote) ...[
                                _buildCredentialsCard(rx, previewEntry),
                                SizedBox(height: rx.isCompact ? 10 : 14),
                              ],
                              _buildRotationPolicyCard(rx),
                              SizedBox(height: rx.isCompact ? 10 : 14),
                              _buildNotesCard(rx),
                              if (_isEditing) ...[
                                SizedBox(height: rx.isCompact ? 14 : 18),
                                _buildDeleteButton(rx),
                              ],
                            ],
                          ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildIdentityCard(
    VaultResponsive rx,
    VaultPreset? activeLogoPreset,
  ) {
    final compact = rx.isCompact;
    final badgeDim = compact ? 38.0 : 46.0;

    return _FormCard(
      compact: compact,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: VaultItemType.values.map((t) {
              final active = _selectedType == t;
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      if (_selectedType != t) {
                        _selectedType = t;
                        _selectedPreset = null;
                      }
                      if (t == VaultItemType.confidentialBank &&
                          _selectedFolder == 'Personal') {
                        _selectedFolder = 'Banking';
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: EdgeInsets.symmetric(horizontal: compact ? 2 : 3),
                    padding: EdgeInsets.symmetric(
                      vertical: compact ? 7 : 9,
                      horizontal: 4,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? VaultColors.primaryBlue
                          : VaultColors.inputFill,
                      borderRadius: BorderRadius.circular(compact ? 9 : 11),
                    ),
                    child: Center(
                      child: Text(
                        t == VaultItemType.confidentialBank
                            ? 'Bank / PIN'
                            : t.filterLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VaultTextStyles.heading(
                          rx.sp(12),
                          color: active ? Colors.white : VaultColors.inkSlate,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          if (_selectedType != VaultItemType.secureNote) ...[
            SizedBox(height: compact ? 12 : 16),
            PresetSelectorDropdown(
              itemType: _selectedType,
              selectedPreset: _selectedPreset,
              onPresetSelected: (preset) {
                setState(() {
                  _selectedPreset = preset;
                  if (preset != null) {
                    _titleController.text = preset.name;
                    _selectedFolder = normalizeVaultFolder(preset.defaultFolder);
                    if (_selectedType == VaultItemType.login) {
                      _websiteController.text = preset.defaultUrl;
                    }
                  } else {
                    _titleController.clear();
                    _websiteController.clear();
                  }
                });
              },
              onCustomNameEntered: (customName) {
                setState(() => _titleController.text = customName);
              },
            ),
          ],
          SizedBox(height: compact ? 14 : 18),
          Row(
            children: [
              if (activeLogoPreset != null)
                BrandLogoBadge(preset: activeLogoPreset, size: badgeDim)
              else
                Container(
                  width: badgeDim,
                  height: badgeDim,
                  decoration: BoxDecoration(
                    color: _selectedType == VaultItemType.confidentialBank
                        ? VaultColors.softAmberBg
                        : VaultColors.softBlueBg,
                    borderRadius: BorderRadius.circular(compact ? 11 : 13),
                  ),
                  child: Icon(
                    _selectedType == VaultItemType.confidentialBank
                        ? LucideIcons.landmark
                        : _selectedType == VaultItemType.secureNote
                            ? LucideIcons.sticky_notes
                            : LucideIcons.lock,
                    color: _selectedType == VaultItemType.confidentialBank
                        ? VaultColors.alertAmber
                        : VaultColors.primaryBlue,
                    size: compact ? 18 : 22,
                  ),
                ),
              SizedBox(width: compact ? 10 : 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedType == VaultItemType.confidentialBank
                          ? 'Bank / Institution Name'
                          : 'Item Title',
                      style: VaultTextStyles.body(
                        rx.sp(12),
                        color: VaultColors.inkSlate,
                      ),
                    ),
                    const SizedBox(height: 2),
                    TextField(
                      controller: _titleController,
                      onChanged: (val) {
                        setState(() {
                          _selectedPreset = VaultPresets.matchByTitle(val);
                        });
                      },
                      style: VaultTextStyles.heading(
                        rx.sp(16.5),
                        weight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: _selectedType ==
                                VaultItemType.confidentialBank
                            ? 'e.g., HDFC Bank, SBI NetBanking'
                            : _selectedType == VaultItemType.secureNote
                                ? 'e.g., Crypto Seed, Wi-Fi Backup'
                                : 'e.g., Google, Microsoft, Netflix',
                        hintStyle: VaultTextStyles.heading(
                          rx.sp(15.5),
                          weight: FontWeight.w500,
                          color: VaultColors.inkSlate.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 12 : 16),
          FolderSelectorDropdown(
            folders: kVaultCanonicalFolders,
            selectedFolder: _selectedFolder,
            onFolderSelected: (v) =>
                setState(() => _selectedFolder = normalizeVaultFolder(v)),
          ),
        ],
      ),
    );
  }

  Widget _buildRotationPolicyCard(VaultResponsive rx) {
    final compact = rx.isCompact;
    final baseDate = _isEditing
        ? widget.existingEntry!.passwordUpdatedAt
        : DateTime.now();
    final nextDue = _rotationInterval.days != null
        ? baseDate.add(Duration(days: _rotationInterval.days!))
        : null;

    return _FormCard(
      compact: compact,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.calendar_clock,
                size: compact ? 16 : 18,
                color: VaultColors.primaryBlue,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Rotation & Expiry Schedule',
                  style: VaultTextStyles.heading(rx.sp(14)),
                ),
              ),
              if (nextDue != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: VaultColors.softBlueBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Due ${_formatDate(nextDue)}',
                    style: VaultTextStyles.heading(
                      rx.sp(11),
                      color: VaultColors.primaryBlue,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Get an offline push reminder 3 days before and on the due date',
            style: VaultTextStyles.body(
              rx.sp(12),
              color: VaultColors.inkSlate,
            ),
          ),
          SizedBox(height: compact ? 10 : 12),
          Wrap(
            spacing: compact ? 6 : 8,
            runSpacing: compact ? 6 : 8,
            children: PasswordRotationInterval.values.map((interval) {
              final selected = _rotationInterval == interval;
              return GestureDetector(
                onTap: () => setState(() => _rotationInterval = interval),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 10 : 12,
                    vertical: compact ? 7 : 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? VaultColors.primaryBlue
                        : VaultColors.inputFill,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: selected
                          ? VaultColors.primaryBlue
                          : VaultColors.hairline,
                    ),
                  ),
                  child: Text(
                    interval.label,
                    style: VaultTextStyles.heading(
                      rx.sp(12),
                      color: selected ? Colors.white : VaultColors.inkDark,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildCredentialsCard(VaultResponsive rx, VaultEntry previewEntry) {
    final compact = rx.isCompact;

    return _FormCard(
      compact: compact,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_selectedType == VaultItemType.confidentialBank) ...[
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 12,
                vertical: compact ? 7 : 8,
              ),
              margin: EdgeInsets.only(bottom: compact ? 10 : 14),
              decoration: BoxDecoration(
                color: VaultColors.softAmberBg.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: VaultColors.alertAmber.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.shield_check,
                    size: compact ? 14 : 16,
                    color: VaultColors.alertAmber,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Biometric or PIN re-check is enforced before viewing this card.',
                      style: VaultTextStyles.body(
                        rx.sp(11.5),
                        weight: FontWeight.w600,
                        color: VaultColors.alertAmber,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Username / Customer ID
          _FieldLabel(
            _selectedType == VaultItemType.confidentialBank
                ? 'Customer ID / NetBanking User'
                : 'Username / Email',
            fontSize: rx.sp(12.5),
          ),
          const SizedBox(height: 6),
          _SoftInputBox(
            compact: compact,
            fontSize: rx.sp(14.5),
            prefixIcon: LucideIcons.at_sign,
            controller: _usernameController,
            hintText: _selectedType == VaultItemType.confidentialBank
                ? 'e.g., 84920194'
                : 'alex.chen@gmail.com',
            trailing: IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(
                LucideIcons.copy,
                size: 18,
                color: VaultColors.inkSlate,
              ),
              onPressed: () => _copyText(_usernameController.text, 'username'),
            ),
          ),

          SizedBox(height: compact ? 12 : 16),

          // Password + Strength Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: _FieldLabel(
                  _selectedType == VaultItemType.confidentialBank
                      ? 'NetBanking / Login Password'
                      : 'Password',
                  fontSize: rx.sp(12.5),
                ),
              ),
              const SizedBox(width: 6),
              _StrengthBadge(strength: previewEntry.strength),
            ],
          ),
          const SizedBox(height: 6),
          _SoftInputBox(
            compact: compact,
            fontSize: rx.sp(14.5),
            prefixIcon: Icons.lock_outline_rounded,
            controller: _passwordController,
            obscureText: _obscurePassword,
            isMonospace: true,
            hintText: 'Enter or generate strong password',
            onChanged: (_) => setState(() {}),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  icon: Icon(
                    _obscurePassword ? LucideIcons.eye : LucideIcons.eye_closed,
                    size: 18,
                    color: VaultColors.inkSlate,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  icon: Icon(
                    LucideIcons.copy,
                    size: 17,
                    color: VaultColors.inkSlate,
                  ),
                  onPressed: () =>
                      _copyText(_passwordController.text, 'password'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),
          _SegmentedStrengthMeter(strength: previewEntry.strength),

          // Confidential Bank Extra Fields (PIN, Account No, IFSC)
          if (_selectedType == VaultItemType.confidentialBank) ...[
            SizedBox(height: compact ? 12 : 16),
            _FieldLabel(
              'ATM / UPI / Transaction PIN',
              fontSize: rx.sp(12.5),
            ),
            const SizedBox(height: 6),
            _SoftInputBox(
              compact: compact,
              fontSize: rx.sp(14.5),
              prefixIcon: LucideIcons.hash,
              controller: _pinController,
              obscureText: _obscurePin,
              isMonospace: true,
              keyboardType: TextInputType.number,
              hintText: '4 or 6-digit PIN',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    icon: Icon(
                      _obscurePin ? LucideIcons.eye : LucideIcons.eye_closed,
                      size: 18,
                      color: VaultColors.inkSlate,
                    ),
                    onPressed: () => setState(() => _obscurePin = !_obscurePin),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    icon: Icon(
                      LucideIcons.copy,
                      size: 17,
                      color: VaultColors.inkSlate,
                    ),
                    onPressed: () => _copyText(_pinController.text, 'PIN'),
                  ),
                ],
              ),
            ),
            SizedBox(height: compact ? 10 : 14),
            _FieldLabel('Account / Card No.', fontSize: rx.sp(12.5)),
            const SizedBox(height: 6),
            _SoftInputBox(
              compact: compact,
              fontSize: rx.sp(14.5),
              prefixIcon: LucideIcons.hash,
              controller: _accountNumberController,
              isMonospace: true,
              keyboardType: TextInputType.number,
              hintText: '50100XXXX',
              trailing: IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  LucideIcons.copy,
                  size: 18,
                  color: VaultColors.inkSlate,
                ),
                onPressed: () => _copyText(
                  _accountNumberController.text,
                  'account number',
                ),
              ),
            ),
            SizedBox(height: compact ? 10 : 14),
            _FieldLabel('IFSC / SWIFT', fontSize: rx.sp(12.5)),
            const SizedBox(height: 6),
            _SoftInputBox(
              compact: compact,
              fontSize: rx.sp(14.5),
              prefixIcon: LucideIcons.qr_code,
              controller: _routingCodeController,
              isMonospace: true,
              hintText: 'HDFC0001',
              trailing: IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  LucideIcons.copy,
                  size: 18,
                  color: VaultColors.inkSlate,
                ),
                onPressed: () => _copyText(
                  _routingCodeController.text,
                  'IFSC / SWIFT',
                ),
              ),
            ),
          ],

          // Website URL for standard Logins
          if (_selectedType == VaultItemType.login) ...[
            SizedBox(height: compact ? 10 : 14),
            _FieldLabel(
              'Website / App Domain (Optional)',
              fontSize: rx.sp(12.5),
            ),
            const SizedBox(height: 6),
            _SoftInputBox(
              compact: compact,
              fontSize: rx.sp(14.5),
              prefixIcon: LucideIcons.globe,
              controller: _websiteController,
              keyboardType: TextInputType.url,
              hintText: 'https://accounts.google.com',
            ),
          ],

          SizedBox(height: compact ? 12 : 16),

          // Embedded Generator Engine
          Container(
            padding: EdgeInsets.all(compact ? 10 : 14),
            decoration: BoxDecoration(
              color: VaultColors.inputFill,
              borderRadius: BorderRadius.circular(compact ? 13 : 16),
              border: Border.all(color: VaultColors.hairline),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      LucideIcons.sparkles,
                      size: compact ? 15 : 17,
                      color: VaultColors.primaryBlue,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Generator Engine',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VaultTextStyles.heading(rx.sp(13.5)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: _regeneratePassword,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 8 : 11,
                          vertical: compact ? 5 : 6,
                        ),
                        decoration: BoxDecoration(
                          color: VaultColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: VaultColors.hairline),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            RotationTransition(
                              turns: _refreshSpinController,
                              child: Icon(
                                LucideIcons.refresh_ccw,
                                size: compact ? 13 : 15,
                                color: VaultColors.primaryBlue,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Refresh',
                              style: VaultTextStyles.heading(
                                rx.sp(12),
                                color: VaultColors.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Length',
                      style: VaultTextStyles.body(
                        rx.sp(12.5),
                        color: VaultColors.inkSlate,
                      ),
                    ),
                    Text(
                      '${_passwordLength.round()} characters',
                      style: VaultTextStyles.heading(
                        rx.sp(12.5),
                        color: VaultColors.primaryBlue,
                      ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4.5,
                    activeTrackColor: VaultColors.primaryBlue,
                    inactiveTrackColor: VaultColors.hairline,
                    thumbColor: VaultColors.primaryBlue,
                    overlayShape: SliderComponentShape.noOverlay,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Slider(
                      min: 8,
                      max: 32,
                      divisions: 24,
                      value: _passwordLength,
                      onChanged: (v) {
                        setState(() => _passwordLength = v);
                        _regeneratePassword();
                      },
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: _CharsetToggle(
                        label: 'A-Z',
                        fontSize: rx.sp(12.5),
                        compact: compact,
                        active: _includeUpper,
                        onTap: () => _toggleCharset('upper'),
                      ),
                    ),
                    SizedBox(width: compact ? 5 : 8),
                    Expanded(
                      child: _CharsetToggle(
                        label: 'a-z',
                        fontSize: rx.sp(12.5),
                        compact: compact,
                        active: _includeLower,
                        onTap: () => _toggleCharset('lower'),
                      ),
                    ),
                    SizedBox(width: compact ? 5 : 8),
                    Expanded(
                      child: _CharsetToggle(
                        label: '0-9',
                        fontSize: rx.sp(12.5),
                        compact: compact,
                        active: _includeNumbers,
                        onTap: () => _toggleCharset('num'),
                      ),
                    ),
                    SizedBox(width: compact ? 5 : 8),
                    Expanded(
                      child: _CharsetToggle(
                        label: '!@#',
                        fontSize: rx.sp(12.5),
                        compact: compact,
                        active: _includeSymbols,
                        onTap: () => _toggleCharset('sym'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesCard(VaultResponsive rx) {
    final compact = rx.isCompact;

    return _FormCard(
      compact: compact,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.file_text,
                size: compact ? 15 : 17,
                color: VaultColors.inkSlate,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _selectedType == VaultItemType.secureNote
                      ? 'Encrypted Note Content'
                      : 'Secure Notes & Recovery Codes',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VaultTextStyles.heading(rx.sp(13.5)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 14,
              vertical: compact ? 8 : 10,
            ),
            decoration: BoxDecoration(
              color: VaultColors.inputFill,
              borderRadius: BorderRadius.circular(compact ? 11 : 14),
            ),
            child: TextField(
              controller: _notesController,
              maxLines: _selectedType == VaultItemType.secureNote ? 10 : 4,
              minLines: _selectedType == VaultItemType.secureNote ? 7 : 3,
              style: VaultTextStyles.body(rx.sp(13.5)),
              decoration: InputDecoration(
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                isDense: true,
                hintText: _selectedType == VaultItemType.secureNote
                    ? 'Write private notes, recovery phrases, or confidential records...'
                    : 'Add 2FA backup codes, security questions, or branch notes...',
                hintStyle: VaultTextStyles.body(
                  rx.sp(13),
                  color: VaultColors.inkSlate,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeleteButton(VaultResponsive rx) {
    final compact = rx.isCompact;

    return GestureDetector(
      onTap: _handleDelete,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(vertical: compact ? 12 : 14),
        decoration: BoxDecoration(
          color: VaultColors.softCrimsonBg,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: VaultColors.alertCrimson.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              LucideIcons.trash,
              size: compact ? 17 : 19,
              color: VaultColors.alertCrimson,
            ),
            const SizedBox(width: 8),
            Text(
              'Delete Item Permanently',
              style: VaultTextStyles.heading(
                rx.sp(13.5),
                color: VaultColors.alertCrimson,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  final Widget child;
  final bool compact;

  const _FormCard({required this.child, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(color: VaultColors.hairline, width: 1.1),
      ),
      child: child,
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  final double fontSize;

  const _FieldLabel(this.text, {this.fontSize = 12.5});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: VaultTextStyles.body(fontSize, color: VaultColors.inkSlate),
    );
  }
}

class _SoftInputBox extends StatelessWidget {
  final IconData prefixIcon;
  final TextEditingController controller;
  final String hintText;
  final bool obscureText;
  final bool isMonospace;
  final bool compact;
  final double fontSize;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final Widget? trailing;

  const _SoftInputBox({
    required this.prefixIcon,
    required this.controller,
    required this.hintText,
    this.obscureText = false,
    this.isMonospace = false,
    this.compact = false,
    this.fontSize = 14.5,
    this.keyboardType,
    this.onChanged,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 12,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: VaultColors.inputFill,
        borderRadius: BorderRadius.circular(compact ? 11 : 13),
      ),
      child: Row(
        children: [
          Icon(
            prefixIcon,
            size: compact ? 15 : 17,
            color: VaultColors.inkSlate,
          ),
          SizedBox(width: compact ? 7 : 10),
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: obscureText,
              keyboardType: keyboardType,
              onChanged: onChanged,
              style: isMonospace
                  ? VaultTextStyles.mono(fontSize, weight: FontWeight.w600)
                  : VaultTextStyles.body(fontSize),
              decoration: InputDecoration(
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                isDense: true,
                hintText: hintText,
                hintStyle: VaultTextStyles.body(
                  fontSize - 1,
                  color: VaultColors.inkSlate,
                ),
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _StrengthBadge extends StatelessWidget {
  final PasswordStrength strength;
  const _StrengthBadge({required this.strength});

  @override
  Widget build(BuildContext context) {
    if (strength == PasswordStrength.notApplicable) {
      return const SizedBox.shrink();
    }
    final (label, color, bg) = switch (strength) {
      PasswordStrength.weak => (
          'Weak',
          VaultColors.alertCrimson,
          VaultColors.softCrimsonBg
        ),
      PasswordStrength.fair => (
          'Fair',
          VaultColors.alertAmber,
          VaultColors.softAmberBg
        ),
      _ => ('Strong', VaultColors.cipherTeal, VaultColors.softTealBg),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.shield, size: 13, color: color),
          const SizedBox(width: 4),
          Text(label, style: VaultTextStyles.heading(11.5, color: color)),
        ],
      ),
    );
  }
}

class _SegmentedStrengthMeter extends StatelessWidget {
  final PasswordStrength strength;
  const _SegmentedStrengthMeter({required this.strength});

  @override
  Widget build(BuildContext context) {
    final (segments, color) = switch (strength) {
      PasswordStrength.weak => (1, VaultColors.alertCrimson),
      PasswordStrength.fair => (2, VaultColors.alertAmber),
      PasswordStrength.strong => (3, VaultColors.cipherTeal),
      PasswordStrength.veryStrong => (4, VaultColors.cipherTeal),
      PasswordStrength.notApplicable => (0, VaultColors.hairline),
    };

    return Row(
      children: List.generate(4, (i) {
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 4,
            margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
            decoration: BoxDecoration(
              color: i < segments ? color : VaultColors.hairline,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        );
      }),
    );
  }
}

class _CharsetToggle extends StatelessWidget {
  final String label;
  final double fontSize;
  final bool compact;
  final bool active;
  final VoidCallback onTap;

  const _CharsetToggle({
    required this.label,
    required this.fontSize,
    required this.compact,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(vertical: compact ? 8 : 10),
        decoration: BoxDecoration(
          color: active ? VaultColors.primaryBlue : VaultColors.surface,
          borderRadius: BorderRadius.circular(compact ? 9 : 11),
          border: Border.all(
            color: active ? VaultColors.primaryBlue : VaultColors.hairline,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: VaultTextStyles.mono(
              fontSize,
              weight: FontWeight.w700,
              color: active ? Colors.white : VaultColors.inkSlate,
            ),
          ),
        ),
      ),
    );
  }
}