import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/repositories/vault_repository.dart';
import 'package:password_manager/presentation/provider/vault_transfer_provider.dart';

Future<void> showVaultImportSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: VaultColors.surface,
    constraints: const BoxConstraints(maxWidth: 520),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _VaultImportBottomSheet(),
  );
}

class _VaultImportBottomSheet extends ConsumerStatefulWidget {
  const _VaultImportBottomSheet();

  @override
  ConsumerState<_VaultImportBottomSheet> createState() =>
      _VaultImportBottomSheetState();
}

class _VaultImportBottomSheetState
    extends ConsumerState<_VaultImportBottomSheet> {
  bool _isCsvTab = false;
  File? _selectedFile;
  final _backupPasswordController = TextEditingController();
  bool _obscurePassword = true;
  VaultImportMode _importMode = VaultImportMode.mergeIntoCurrent;

  @override
  void dispose() {
    _backupPasswordController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    ref.read(vaultTransferProvider.notifier).clearMessages();
    final files = await FilePicker.pickFiles(
      type: FileType.any,
    );

    if (files.isNotEmpty && files.first.path != null) {
      final picked = File(files.first.path!);
      setState(() => _selectedFile = picked);
    }
  }

  Future<void> _runImport() async {
    if (_selectedFile == null) return;
    final notifier = ref.read(vaultTransferProvider.notifier);

    bool success;
    if (_isCsvTab) {
      success = await notifier.importCsvFile(_selectedFile!);
    } else {
      if (_backupPasswordController.text.isEmpty) return;
      success = await notifier.importEncryptedVaultFile(
        file: _selectedFile!,
        backupMasterPassword: _backupPasswordController.text,
        mode: _importMode,
      );
    }

    if (success && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final transfer = ref.watch(vaultTransferProvider);
    final rx = VaultResponsive.of(context);
    final compact = rx.isCompact;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: VaultResponsive.clampedTextScaler(context),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            rx.horizontalPadding,
            compact ? 10 : 12,
            rx.horizontalPadding,
            (compact ? 16 : 22) + bottomInset,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: VaultColors.hairline,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              SizedBox(height: compact ? 12 : 16),
              Text(
                'Import & Restore Vault',
                style: VaultTextStyles.heading(rx.sp(17)),
              ),
              const SizedBox(height: 4),
              Text(
                'All imported credentials are encrypted',
                style: VaultTextStyles.body(
                  rx.sp(12.5),
                  color: VaultColors.inkSlate,
                ),
              ),
              SizedBox(height: compact ? 10 : 14),

              // Format Switcher (.vault vs .csv)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: VaultColors.inputFill,
                  borderRadius: BorderRadius.circular(compact ? 11 : 13),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _FormatChip(
                        rx: rx,
                        label: 'Encrypted .vault',
                        active: !_isCsvTab,
                        onTap: () => setState(() {
                          _isCsvTab = false;
                          _selectedFile = null;
                        }),
                      ),
                    ),
                    Expanded(
                      child: _FormatChip(
                        rx: rx,
                        label:
                            compact ? 'Browser CSV' : 'Chrome / Bitwarden CSV',
                        active: _isCsvTab,
                        onTap: () => setState(() {
                          _isCsvTab = true;
                          _selectedFile = null;
                        }),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: compact ? 10 : 14),

              // File Picker Dropzone
              GestureDetector(
                onTap: transfer.isProcessing ? null : _pickFile,
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(compact ? 10 : 14),
                  decoration: BoxDecoration(
                    color: VaultColors.inputFill,
                    borderRadius: BorderRadius.circular(compact ? 12 : 15),
                    border: Border.all(
                      color: _selectedFile != null
                          ? VaultColors.primaryBlue
                          : VaultColors.hairline,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: compact ? 32 : 38,
                        height: compact ? 32 : 38,
                        decoration: BoxDecoration(
                          color: VaultColors.softBlueBg,
                          borderRadius: BorderRadius.circular(compact ? 8 : 10),
                        ),
                        child: Icon(
                          LucideIcons.file_up,
                          size: compact ? 16 : 19,
                          color: VaultColors.primaryBlue,
                        ),
                      ),
                      SizedBox(width: compact ? 9 : 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedFile != null
                                  ? _selectedFile!.uri.pathSegments.last
                                  : (_isCsvTab
                                      ? 'Select exported .csv file'
                                      : 'Select Latch .vault backup file'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VaultTextStyles.heading(rx.sp(13.5)),
                            ),
                            Text(
                              _selectedFile != null
                                  ? 'Tap to choose a different file'
                                  : 'Browse device storage or USB OTG',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VaultTextStyles.body(
                                rx.sp(11.5),
                                color: VaultColors.inkSlate,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Encrypted .vault Master Password + Merge/Replace Options
              if (!_isCsvTab) ...[
                SizedBox(height: compact ? 10 : 14),
                Text(
                  'Backup Master Password',
                  style: VaultTextStyles.body(
                    rx.sp(12.5),
                    color: VaultColors.inkSlate,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 10 : 12,
                    vertical: compact ? 2 : 3,
                  ),
                  decoration: BoxDecoration(
                    color: VaultColors.inputFill,
                    borderRadius: BorderRadius.circular(compact ? 11 : 13),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.key_round,
                        size: compact ? 15 : 17,
                        color: VaultColors.inkSlate,
                      ),
                      SizedBox(width: compact ? 8 : 10),
                      Expanded(
                        child: TextField(
                          controller: _backupPasswordController,
                          obscureText: _obscurePassword,
                          style: VaultTextStyles.mono(rx.sp(14)),
                          decoration: InputDecoration(
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                            isDense: true,
                            hintText: compact
                                ? 'Backup password'
                                : 'Enter password used when exported',
                            hintStyle: VaultTextStyles.body(
                              rx.sp(13),
                              color: VaultColors.inkSlate,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: compact ? EdgeInsets.zero : null,
                        constraints: compact
                            ? const BoxConstraints(minWidth: 32, minHeight: 32)
                            : null,
                        icon: Icon(
                          _obscurePassword
                              ? LucideIcons.eye
                              : LucideIcons.eye_closed,
                          size: compact ? 16 : 18,
                          color: VaultColors.inkSlate,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: compact ? 10 : 12),
                Row(
                  children: [
                    Expanded(
                      child: _ModeOptionPill(
                        rx: rx,
                        title: 'Merge Items',
                        subtitle: 'Keep current + add new',
                        selected:
                            _importMode == VaultImportMode.mergeIntoCurrent,
                        onTap: () => setState(
                          () => _importMode = VaultImportMode.mergeIntoCurrent,
                        ),
                      ),
                    ),
                    SizedBox(width: compact ? 6 : 8),
                    Expanded(
                      child: _ModeOptionPill(
                        rx: rx,
                        title: 'Replace Vault',
                        subtitle: 'Overwrite all records',
                        selected:
                            _importMode == VaultImportMode.replaceEntireVault,
                        onTap: () => setState(
                          () =>
                              _importMode = VaultImportMode.replaceEntireVault,
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              if (transfer.errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  transfer.errorMessage!,
                  style: VaultTextStyles.body(
                    rx.sp(12.5),
                    weight: FontWeight.w600,
                    color: VaultColors.alertCrimson,
                  ),
                ),
              ],

              SizedBox(height: compact ? 12 : 16),

              SizedBox(
                width: double.infinity,
                height: compact ? 44 : 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VaultColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: (transfer.isProcessing || _selectedFile == null)
                      ? null
                      : _runImport,
                  icon: transfer.isProcessing
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          LucideIcons.shield_check,
                          size: compact ? 16 : 18,
                        ),
                  label: Text(
                    transfer.isProcessing
                        ? 'Decrypting & Importing...'
                        : (_isCsvTab
                            ? 'Encrypt & Import CSV'
                            : 'Decrypt & Restore Backup'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VaultTextStyles.heading(
                      rx.sp(14),
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormatChip extends StatelessWidget {
  final VaultResponsive rx;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FormatChip({
    required this.rx,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final compact = rx.isCompact;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          vertical: compact ? 7 : 9,
          horizontal: 4,
        ),
        decoration: BoxDecoration(
          color: active ? VaultColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(compact ? 8 : 10),
        ),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VaultTextStyles.heading(
              rx.sp(12),
              color: active ? VaultColors.primaryBlue : VaultColors.inkSlate,
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeOptionPill extends StatelessWidget {
  final VaultResponsive rx;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _ModeOptionPill({
    required this.rx,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final compact = rx.isCompact;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(compact ? 8 : 10),
        decoration: BoxDecoration(
          color: selected ? VaultColors.softBlueBg : VaultColors.inputFill,
          borderRadius: BorderRadius.circular(compact ? 10 : 12),
          border: Border.all(
            color: selected ? VaultColors.primaryBlue : VaultColors.hairline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: VaultTextStyles.heading(
                rx.sp(12.5),
                color: selected ? VaultColors.primaryBlue : VaultColors.inkDark,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: VaultTextStyles.body(
                rx.sp(11),
                color: VaultColors.inkSlate,
              ),
            ),
          ],
        ),
      ),
    );
  }
}