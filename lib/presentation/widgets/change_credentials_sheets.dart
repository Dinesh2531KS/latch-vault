import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/provider/vault_session_provider.dart';

Future<void> showChangeQuickPinSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: VaultColors.surface,
    constraints: const BoxConstraints(maxWidth: 520),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _ChangeQuickPinSheet(),
  );
}

Future<void> showChangeMasterPasswordSheet(
  BuildContext context, {
  required bool biometricsCurrentlyEnabled,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: VaultColors.surface,
    constraints: const BoxConstraints(maxWidth: 520),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ChangeMasterPasswordSheet(
      biometricsCurrentlyEnabled: biometricsCurrentlyEnabled,
    ),
  );
}

class _ChangeQuickPinSheet extends ConsumerStatefulWidget {
  const _ChangeQuickPinSheet();

  @override
  ConsumerState<_ChangeQuickPinSheet> createState() =>
      _ChangeQuickPinSheetState();
}

class _ChangeQuickPinSheetState extends ConsumerState<_ChangeQuickPinSheet> {
  final _currentPinController = TextEditingController();
  final _masterPwdFallbackController = TextEditingController();
  final _newPinController = TextEditingController();
  final _confirmPinController = TextEditingController();

  bool _useMasterPasswordAuth = false;
  bool _hasExistingPin = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkExistingPin();
  }

  Future<void> _checkExistingPin() async {
    final hasPin = await ref.read(secureKeyDatasourceProvider).hasQuickPin();
    if (mounted) {
      setState(() => _hasExistingPin = hasPin);
    }
  }

  @override
  void dispose() {
    _currentPinController.dispose();
    _masterPwdFallbackController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final newPin = _newPinController.text.trim();
    final confirmPin = _confirmPinController.text.trim();

    if (newPin.length != 6) {
      setState(() => _error = 'Enter a 6-digit numeric PIN.');
      return;
    }
    if (newPin != confirmPin) {
      setState(() => _error = 'New PIN and confirmation do not match.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final err = await ref.read(vaultSessionProvider.notifier).updateQuickPin(
          currentPin:
              !_useMasterPasswordAuth ? _currentPinController.text.trim() : null,
          currentMasterPassword:
              _useMasterPasswordAuth ? _masterPwdFallbackController.text : null,
          newSixDigitPin: newPin,
          secureStorage: ref.read(secureKeyDatasourceProvider),
        );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (err != null) {
      setState(() => _error = err);
      return;
    }

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(
                LucideIcons.circle_check,
                color: Color(0xFF34D399),
                size: 18,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text('6-Digit PIN updated successfully'),
              ),
            ],
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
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
                _hasExistingPin ? 'Change 6-Digit PIN' : 'Set 6-Digit PIN',
                style: VaultTextStyles.heading(rx.sp(17)),
              ),
              const SizedBox(height: 4),
              Text(
                'Your PIN wraps your active encryption key locally on this device.',
                style: VaultTextStyles.body(
                  rx.sp(12.5),
                  color: VaultColors.inkSlate,
                ),
              ),
              SizedBox(height: compact ? 10 : 14),
              if (_hasExistingPin) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _useMasterPasswordAuth
                            ? 'Current Master Password'
                            : 'Current 6-Digit PIN',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VaultTextStyles.body(
                          rx.sp(12.5),
                          color: VaultColors.inkSlate,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => setState(() {
                        _useMasterPasswordAuth = !_useMasterPasswordAuth;
                        _error = null;
                      }),
                      child: Text(
                        _useMasterPasswordAuth
                            ? 'Use current PIN'
                            : 'Forgot PIN?',
                        style: VaultTextStyles.heading(
                          rx.sp(11.5),
                          color: VaultColors.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (_useMasterPasswordAuth)
                  _CredentialTextField(
                    rx: rx,
                    controller: _masterPwdFallbackController,
                    hint: 'Enter Master Password',
                    obscure: true,
                    icon: LucideIcons.key_round,
                  )
                else
                  _PinInputField(
                    rx: rx,
                    controller: _currentPinController,
                    hint: '••••••',
                  ),
                SizedBox(height: compact ? 10 : 12),
              ],
              Text(
                'New 6-Digit PIN',
                style: VaultTextStyles.body(
                  rx.sp(12.5),
                  color: VaultColors.inkSlate,
                ),
              ),
              const SizedBox(height: 6),
              _PinInputField(
                rx: rx,
                controller: _newPinController,
                hint: 'Enter 6 digits',
              ),
              SizedBox(height: compact ? 10 : 12),
              Text(
                'Confirm New PIN',
                style: VaultTextStyles.body(
                  rx.sp(12.5),
                  color: VaultColors.inkSlate,
                ),
              ),
              const SizedBox(height: 6),
              _PinInputField(
                rx: rx,
                controller: _confirmPinController,
                hint: 'Re-enter 6 digits',
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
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
                  onPressed: _isSaving ? null : _submit,
                  icon: _isSaving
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
                    _isSaving ? 'Updating PIN...' : 'Save New PIN',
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

class _ChangeMasterPasswordSheet extends ConsumerStatefulWidget {
  final bool biometricsCurrentlyEnabled;

  const _ChangeMasterPasswordSheet({
    required this.biometricsCurrentlyEnabled,
  });

  @override
  ConsumerState<_ChangeMasterPasswordSheet> createState() =>
      _ChangeMasterPasswordSheetState();
}

class _ChangeMasterPasswordSheetState
    extends ConsumerState<_ChangeMasterPasswordSheet> {
  final _currentPwdController = TextEditingController();
  final _newPwdController = TextEditingController();
  final _confirmPwdController = TextEditingController();
  final _newPinController = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _isRotating = false;
  String? _error;

  @override
  void dispose() {
    _currentPwdController.dispose();
    _newPwdController.dispose();
    _confirmPwdController.dispose();
    _newPinController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final currentPwd = _currentPwdController.text;
    final newPwd = _newPwdController.text;
    final confirmPwd = _confirmPwdController.text;
    final newPin = _newPinController.text.trim();

    if (currentPwd.isEmpty) {
      setState(() => _error = 'Enter your current Master Password.');
      return;
    }
    if (newPwd.length < 8) {
      setState(
        () => _error = 'New Master Password must be at least 8 characters.',
      );
      return;
    }
    if (newPwd == currentPwd) {
      setState(
        () => _error = 'New Master Password must differ from the current one.',
      );
      return;
    }
    if (newPwd != confirmPwd) {
      setState(() => _error = 'New Master Passwords do not match.');
      return;
    }
    if (newPin.length != 6) {
      setState(() => _error = 'Enter a 6-digit PIN for the new key.');
      return;
    }

    setState(() {
      _isRotating = true;
      _error = null;
    });

    final err = await ref
        .read(vaultSessionProvider.notifier)
        .rotateMasterPasswordWithPin(
          currentMasterPassword: currentPwd,
          newMasterPassword: newPwd,
          newSixDigitPin: newPin,
          secureStorage: ref.read(secureKeyDatasourceProvider),
          keepBiometricsEnabled: widget.biometricsCurrentlyEnabled,
        );

    if (!mounted) return;
    setState(() => _isRotating = false);

    if (err != null) {
      setState(() => _error = err);
      return;
    }

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(
                LucideIcons.circle_check,
                color: Color(0xFF34D399),
                size: 18,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Vault re-encrypted with new Master Password & PIN',
                ),
              ),
            ],
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final rx = VaultResponsive.of(context);
    final compact = rx.isCompact;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final entryCount = ref.watch(vaultSessionProvider).entries.length;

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
                'Change Master Password',
                style: VaultTextStyles.heading(rx.sp(17)),
              ),
              const SizedBox(height: 4),
              Text(
                'Re-encrypts all $entryCount entries with a fresh password.',
                style: VaultTextStyles.body(
                  rx.sp(12.5),
                  color: VaultColors.inkSlate,
                ),
              ),
              SizedBox(height: compact ? 10 : 14),
              Text(
                'Current Master Password',
                style: VaultTextStyles.body(
                  rx.sp(12.5),
                  color: VaultColors.inkSlate,
                ),
              ),
              const SizedBox(height: 6),
              _CredentialTextField(
                rx: rx,
                controller: _currentPwdController,
                hint: 'Verify current Master Password',
                obscure: _obscureCurrent,
                icon: LucideIcons.lock,
                onToggleObscure: () =>
                    setState(() => _obscureCurrent = !_obscureCurrent),
              ),
              SizedBox(height: compact ? 10 : 12),
              Text(
                'New Master Password (min 8 chars)',
                style: VaultTextStyles.body(
                  rx.sp(12.5),
                  color: VaultColors.inkSlate,
                ),
              ),
              const SizedBox(height: 6),
              _CredentialTextField(
                rx: rx,
                controller: _newPwdController,
                hint: 'Create strong new Master Password',
                obscure: _obscureNew,
                icon: LucideIcons.key_round,
                onToggleObscure: () =>
                    setState(() => _obscureNew = !_obscureNew),
              ),
              SizedBox(height: compact ? 10 : 12),
              Text(
                'Confirm New Master Password',
                style: VaultTextStyles.body(
                  rx.sp(12.5),
                  color: VaultColors.inkSlate,
                ),
              ),
              const SizedBox(height: 6),
              _CredentialTextField(
                rx: rx,
                controller: _confirmPwdController,
                hint: 'Re-enter new Master Password',
                obscure: _obscureNew,
                icon: LucideIcons.shield_check,
              ),
              SizedBox(height: compact ? 10 : 12),
              Text(
                'New 6-Digit PIN (bound to new key)',
                style: VaultTextStyles.body(
                  rx.sp(12.5),
                  color: VaultColors.inkSlate,
                ),
              ),
              const SizedBox(height: 6),
              _PinInputField(
                rx: rx,
                controller: _newPinController,
                hint: 'Enter 6-digit PIN',
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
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
                  onPressed: _isRotating ? null : _submit,
                  icon: _isRotating
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          LucideIcons.refresh_cw,
                          size: compact ? 15 : 17,
                        ),
                  label: Text(
                    _isRotating
                        ? 'Re-encrypting Vault...'
                        : 'Re-encrypt & Update Password',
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

class _CredentialTextField extends StatelessWidget {
  final VaultResponsive rx;
  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final IconData icon;
  final VoidCallback? onToggleObscure;

  const _CredentialTextField({
    required this.rx,
    required this.controller,
    required this.hint,
    required this.obscure,
    required this.icon,
    this.onToggleObscure,
  });

  @override
  Widget build(BuildContext context) {
    final compact = rx.isCompact;

    return Container(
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
            icon,
            size: compact ? 15 : 17,
            color: VaultColors.inkSlate,
          ),
          SizedBox(width: compact ? 8 : 10),
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: obscure,
              style: VaultTextStyles.mono(rx.sp(14)),
              decoration: InputDecoration(
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                isDense: true,
                hintText: hint,
                hintStyle: VaultTextStyles.body(
                  rx.sp(13),
                  color: VaultColors.inkSlate,
                ),
              ),
            ),
          ),
          if (onToggleObscure != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: compact ? EdgeInsets.zero : null,
              constraints: compact
                  ? const BoxConstraints(minWidth: 32, minHeight: 32)
                  : null,
              icon: Icon(
                obscure ? LucideIcons.eye : LucideIcons.eye_closed,
                size: compact ? 16 : 18,
                color: VaultColors.inkSlate,
              ),
              onPressed: onToggleObscure,
            ),
        ],
      ),
    );
  }
}

class _PinInputField extends StatelessWidget {
  final VaultResponsive rx;
  final TextEditingController controller;
  final String hint;

  const _PinInputField({
    required this.rx,
    required this.controller,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final compact = rx.isCompact;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: VaultColors.inputFill,
        borderRadius: BorderRadius.circular(compact ? 11 : 13),
      ),
      child: Row(
        children: [
          Icon(
            LucideIcons.grip,
            size: compact ? 15 : 17,
            color: VaultColors.inkSlate,
          ),
          SizedBox(width: compact ? 8 : 10),
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: VaultTextStyles.mono(rx.sp(16), weight: FontWeight.w700),
              decoration: InputDecoration(
                filled: false,
                counterText: '',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                isDense: true,
                hintText: hint,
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
}