import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/provider/vault_session_provider.dart';
import '../../core/theme/vault_theme.dart';
import '../../domain/entities/vault_item_type.dart';

class VaultUnlockScreen extends ConsumerStatefulWidget {
  final bool isSetupMode;

  const VaultUnlockScreen({super.key, this.isSetupMode = false});

  @override
  ConsumerState<VaultUnlockScreen> createState() => _VaultUnlockScreenState();
}

class _VaultUnlockScreenState extends ConsumerState<VaultUnlockScreen>
    with TickerProviderStateMixin {
  String _enteredPin = '';
  bool _showMasterPasswordMode = false;
  bool _obscureMaster = true;
  bool _biometricAvailable = false;
  String? _localError;

  int _setupStep = 0;
  final _masterController = TextEditingController();
  final _confirmMasterController = TextEditingController();

  late final AnimationController _emblemRotateController;
  late final AnimationController _pulseController;
  late final AnimationController _shakeController;
  late final AnimationController _entryFadeController;

  @override
  void initState() {
    super.initState();
    _showMasterPasswordMode = widget.isSetupMode;

    _emblemRotateController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat(reverse: true);

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );

    _entryFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    )..forward();

    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    final available =
        await ref.read(biometricServiceProvider).isBiometricAvailable();
    if (mounted) {
      setState(() => _biometricAvailable = available);
    }
  }

  @override
  void dispose() {
    _emblemRotateController.dispose();
    _pulseController.dispose();
    _shakeController.dispose();
    _entryFadeController.dispose();
    _masterController.dispose();
    _confirmMasterController.dispose();
    super.dispose();
  }

  void _triggerErrorShake(String message) {
    HapticFeedback.heavyImpact();
    setState(() {
      _localError = message;
      _enteredPin = '';
    });
    _shakeController.forward(from: 0);
  }

  PasswordStrength _evaluateMasterStrength(String pwd) {
    if (pwd.isEmpty) return PasswordStrength.weak;
    return VaultEntry(
      id: '',
      type: VaultItemType.login,
      title: '',
      password: pwd,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ).strength;
  }

  Future<void> _onDigitPressed(String digit) async {
    if (_enteredPin.length >= 6) return;
    HapticFeedback.lightImpact();

    setState(() {
      _localError = null;
      _enteredPin += digit;
    });

    if (_enteredPin.length == 6) {
      if (widget.isSetupMode) {
        await ref.read(vaultSessionProvider.notifier).setupNewVaultWithPin(
              masterPassword: _masterController.text,
              sixDigitPin: _enteredPin,
              secureStorage: ref.read(secureKeyDatasourceProvider),
            );

        final derivedKey = ref.read(vaultSessionProvider).masterKey;
        if (derivedKey != null && _biometricAvailable) {
          await ref
              .read(biometricServiceProvider)
              .enableBiometricUnlock(derivedKey);
        }

        ref.invalidate(isVaultInitializedProvider);
      } else {
        final ok = await ref.read(vaultSessionProvider.notifier).unlockWithPin(
              pin: _enteredPin,
              secureStorage: ref.read(secureKeyDatasourceProvider),
            );
        if (!ok && mounted) {
          final err =
              ref.read(vaultSessionProvider).errorMessage ?? 'Incorrect PIN';
          _triggerErrorShake(err);
        }
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
    });
  }

  Future<void> _handleBiometricUnlock() async {
    HapticFeedback.mediumImpact();
    final ok =
        await ref.read(vaultSessionProvider.notifier).unlockWithBiometrics();
    if (!ok && mounted) {
      setState(() {
        _localError = ref.read(vaultSessionProvider).errorMessage ??
            'Biometric check canceled or not enabled yet';
      });
    }
  }

  Future<void> _handleMasterPasswordSubmit() async {
    final pwd = _masterController.text;
    if (pwd.length < 8) {
      _triggerErrorShake('Master Password must be at least 8 characters');
      return;
    }

    if (widget.isSetupMode) {
      if (pwd != _confirmMasterController.text) {
        _triggerErrorShake('Master Passwords do not match');
        return;
      }
      setState(() {
        _localError = null;
        _setupStep = 1;
        _showMasterPasswordMode = false;
      });
      return;
    }

    final ok =
        await ref.read(vaultSessionProvider.notifier).unlockWithPassword(pwd);
    if (!ok && mounted) {
      _triggerErrorShake(
        ref.read(vaultSessionProvider).errorMessage ??
            'Incorrect Master Password',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(vaultSessionProvider);
    final masterStrength = _evaluateMasterStrength(_masterController.text);

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: VaultResponsive.clampedTextScaler(context),
      ),
      child: Scaffold(
        backgroundColor: VaultColors.canvas,
        body: SafeArea(
          child: FadeTransition(
            opacity: _entryFadeController,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final rx = VaultResponsive.of(context, constraints);

                if (rx.useSplitLayout) {
                  return _buildSplitTabletLayout(
                    rx: rx,
                    isLoading: session.isLoading,
                    masterStrength: masterStrength,
                  );
                }

                return _buildSingleColumnLayout(
                  rx: rx,
                  isLoading: session.isLoading,
                  masterStrength: masterStrength,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSingleColumnLayout({
    required VaultResponsive rx,
    required bool isLoading,
    required PasswordStrength masterStrength,
  }) {
    final compact = rx.isCompact;

    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          rx.horizontalPadding,
          compact ? 8 : 14,
          rx.horizontalPadding,
          compact ? 14 : 24,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildIdentityHeader(rx),
              SizedBox(height: compact ? 12 : 20),
              if (!widget.isSetupMode && !_showMasterPasswordMode) ...[
                _buildBiometricCard(rx, isLoading),
                SizedBox(height: compact ? 10 : 14),
              ],
              if (_showMasterPasswordMode)
                _buildMasterPasswordCard(rx, isLoading, masterStrength)
              else
                _buildPinKeypadCard(rx, isLoading),
              if (!widget.isSetupMode) ...[
                SizedBox(height: compact ? 6 : 12),
                _buildModeSwitcherButton(rx),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSplitTabletLayout({
    required VaultResponsive rx,
    required bool isLoading,
    required PasswordStrength masterStrength,
  }) {
    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: rx.horizontalPadding,
          vertical: 24,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 5,
                child: Padding(
                  padding: const EdgeInsets.only(right: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildIdentityHeader(rx),
                      if (!widget.isSetupMode) ...[
                        const SizedBox(height: 24),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 380),
                          child: _buildBiometricCard(rx, isLoading),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 6,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_showMasterPasswordMode)
                          _buildMasterPasswordCard(rx, isLoading, masterStrength)
                        else
                          _buildPinKeypadCard(rx, isLoading),
                        if (!widget.isSetupMode) ...[
                          const SizedBox(height: 12),
                          _buildModeSwitcherButton(rx),
                        ],
                      ],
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

  Widget _buildIdentityHeader(VaultResponsive rx) {
    final emblemSize = rx.isCompact ? 54.0 : (rx.isTablet ? 86.0 : 76.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _KineticVaultEmblem(
          rotateAnimation: _emblemRotateController,
          size: emblemSize,
        ),
        SizedBox(height: rx.isCompact ? 10 : 14),
        Text(
          'Latch',
          style: VaultTextStyles.heading(
            rx.sp(21),
            weight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          widget.isSetupMode
              ? (_setupStep == 0
                  ? 'Step 1 of 2 • Create your offline Master Password'
                  : 'Step 2 of 2 • Choose a 6-digit Quick Unlock PIN')
              : 'App is locked to protect your passwords',
          textAlign: TextAlign.center,
          style: VaultTextStyles.body(
            rx.sp(13),
            color: VaultColors.inkSlate,
          ),
        ),
        if (_localError != null) ...[
          SizedBox(height: rx.isCompact ? 8 : 12),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: rx.isCompact ? 10 : 14,
              vertical: rx.isCompact ? 6 : 8,
            ),
            decoration: BoxDecoration(
              color: VaultColors.softCrimsonBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: VaultColors.alertCrimson.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.badge_info,
                  size: rx.isCompact ? 14 : 16,
                  color: VaultColors.alertCrimson,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    _localError!,
                    textAlign: TextAlign.center,
                    style: VaultTextStyles.body(
                      rx.sp(12),
                      weight: FontWeight.w600,
                      color: VaultColors.alertCrimson,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBiometricCard(VaultResponsive rx, bool isLoading) {
    final compact = rx.isCompact;
    final circleSize = compact ? 42.0 : (rx.isTablet ? 64.0 : 56.0);

    return GestureDetector(
      onTap: isLoading ? null : _handleBiometricUnlock,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          vertical: compact ? 12 : 20,
          horizontal: compact ? 12 : 18,
        ),
        decoration: BoxDecoration(
          color: VaultColors.surface,
          borderRadius: BorderRadius.circular(compact ? 16 : 22),
          border: Border.all(color: VaultColors.hairline, width: 1.1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: compact
            ? Row(
                children: [
                  Container(
                    width: circleSize,
                    height: circleSize,
                    decoration: BoxDecoration(
                      color: VaultColors.softBlueBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.fingerprint_pattern,
                      size: 22,
                      color: VaultColors.primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Unlock with Biometrics',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: VaultTextStyles.heading(
                        rx.sp(13.5),
                        color: VaultColors.primaryBlue,
                      ),
                    ),
                  ),
                  Icon(
                    LucideIcons.arrow_right,
                    size: 16,
                    color: VaultColors.primaryBlue,
                  ),
                ],
              )
            : Column(
                children: [
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      final scale = 1.0 + (_pulseController.value * 0.07);
                      return Transform.scale(scale: scale, child: child);
                    },
                    child: Container(
                      width: circleSize,
                      height: circleSize,
                      decoration: BoxDecoration(
                        color: VaultColors.softBlueBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        LucideIcons.fingerprint_pattern,
                        size: rx.isTablet ? 32 : 28,
                        color: VaultColors.primaryBlue,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          'Tap to unlock with Biometrics',
                          textAlign: TextAlign.center,
                          style: VaultTextStyles.heading(
                            rx.sp(14.5),
                            color: VaultColors.primaryBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        LucideIcons.arrow_right,
                        size: 17,
                        color: VaultColors.primaryBlue,
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildModeSwitcherButton(VaultResponsive rx) {
    return TextButton.icon(
      onPressed: () {
        setState(() {
          _localError = null;
          _showMasterPasswordMode = !_showMasterPasswordMode;
        });
      },
      icon: Icon(
        _showMasterPasswordMode ? LucideIcons.grip : LucideIcons.key_round,
        size: rx.isCompact ? 15 : 17,
        color: VaultColors.primaryBlue,
      ),
      label: Text(
        _showMasterPasswordMode
            ? 'Unlock with 6-digit PIN'
            : 'Unlock with Master Password',
        style: VaultTextStyles.heading(
          rx.sp(13),
          color: VaultColors.primaryBlue,
        ),
      ),
    );
  }

  Widget _buildMasterPasswordCard(
    VaultResponsive rx,
    bool isLoading,
    PasswordStrength masterStrength,
  ) {
    final compact = rx.isCompact;

    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, child) {
        final dx = math.sin(_shakeController.value * math.pi * 6) * 7;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(compact ? 14 : 20),
        decoration: BoxDecoration(
          color: VaultColors.surface,
          borderRadius: BorderRadius.circular(compact ? 16 : 22),
          border: Border.all(color: VaultColors.hairline, width: 1.1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    widget.isSetupMode
                        ? 'Master Password'
                        : 'Enter Master Password',
                    style: VaultTextStyles.heading(rx.sp(14.5)),
                  ),
                ),
                if (widget.isSetupMode && _masterController.text.isNotEmpty)
                  _MasterStrengthPill(strength: masterStrength),
              ],
            ),
            SizedBox(height: compact ? 8 : 10),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 14,
                vertical: compact ? 2 : 4,
              ),
              decoration: BoxDecoration(
                color: VaultColors.inputFill,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.lock,
                    size: compact ? 16 : 18,
                    color: VaultColors.inkSlate,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _masterController,
                      obscureText: _obscureMaster,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _handleMasterPasswordSubmit(),
                      style: VaultTextStyles.mono(rx.sp(14.5)),
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        isDense: compact,
                        hintText: 'Minimum 8 characters',
                        hintStyle: VaultTextStyles.body(
                          rx.sp(13.5),
                          color: VaultColors.inkSlate,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      _obscureMaster
                          ? LucideIcons.eye
                          : LucideIcons.eye_closed,
                      size: 18,
                      color: VaultColors.inkSlate,
                    ),
                    onPressed: () =>
                        setState(() => _obscureMaster = !_obscureMaster),
                  ),
                ],
              ),
            ),
            if (widget.isSetupMode) ...[
              const SizedBox(height: 10),
              _MasterStrengthBar(strength: masterStrength),
              SizedBox(height: compact ? 10 : 14),
              Text(
                'Confirm Master Password',
                style: VaultTextStyles.heading(rx.sp(14)),
              ),
              const SizedBox(height: 6),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 10 : 14,
                  vertical: compact ? 2 : 4,
                ),
                decoration: BoxDecoration(
                  color: VaultColors.inputFill,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.shield_check,
                      size: compact ? 16 : 18,
                      color: VaultColors.inkSlate,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _confirmMasterController,
                        obscureText: _obscureMaster,
                        onSubmitted: (_) => _handleMasterPasswordSubmit(),
                        style: VaultTextStyles.mono(rx.sp(14.5)),
                        decoration: InputDecoration(
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          isDense: compact,
                          hintText: 'Re-enter Master Password',
                          hintStyle: VaultTextStyles.body(
                            rx.sp(13.5),
                            color: VaultColors.inkSlate,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Zero-Knowledge Warning: Your Master Password is never stored. If forgotten, encrypted records cannot be recovered.',
                style: VaultTextStyles.body(
                  rx.sp(11.5),
                  color: VaultColors.inkSlate,
                ),
              ),
            ],
            SizedBox(height: compact ? 14 : 18),
            SizedBox(
              width: double.infinity,
              height: compact ? 44 : 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: VaultColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                onPressed: isLoading ? null : _handleMasterPasswordSubmit,
                child: isLoading
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Unlocking Vault...',
                            style: VaultTextStyles.mono(
                              rx.sp(12.5),
                              color: Colors.white,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        widget.isSetupMode
                            ? 'Continue to 6-Digit PIN'
                            : 'Decrypt Vault',
                        style: VaultTextStyles.heading(
                          rx.sp(14.5),
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPinKeypadCard(VaultResponsive rx, bool isLoading) {
    final compact = rx.isCompact;
    final keyHeight = compact ? 42.0 : (rx.isTablet ? 60.0 : 54.0);
    final gap = compact ? 7.0 : 10.0;
    final dotSize = compact ? 10.5 : 13.0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        compact ? 12 : 20,
        compact ? 12 : 18,
        compact ? 12 : 20,
        compact ? 12 : 20,
      ),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 22),
        border: Border.all(color: VaultColors.hairline, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.isSetupMode ? 'Choose 6-digit PIN' : 'Or enter 6-digit PIN',
            style: VaultTextStyles.body(
              rx.sp(13.5),
              weight: FontWeight.w500,
              color: VaultColors.inkSlate,
            ),
          ),
          SizedBox(height: compact ? 12 : 18),
          AnimatedBuilder(
            animation: _shakeController,
            builder: (context, child) {
              final dx = math.sin(_shakeController.value * math.pi * 6) * 8;
              return Transform.translate(offset: Offset(dx, 0), child: child);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(6, (index) {
                final filled = index < _enteredPin.length;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  margin: EdgeInsets.symmetric(horizontal: compact ? 5 : 7),
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    color: filled
                        ? VaultColors.primaryBlue
                        : VaultColors.hairline,
                    shape: BoxShape.circle,
                  ),
                );
              }),
            ),
          ),
          SizedBox(height: compact ? 14 : 22),
          if (isLoading)
            Padding(
              padding: EdgeInsets.symmetric(vertical: compact ? 32 : 56),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(
                      color: VaultColors.primaryBlue,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      widget.isSetupMode ? '...' : 'Unlocking Vault...',
                      style: VaultTextStyles.mono(
                        rx.sp(12),
                        color: VaultColors.inkSlate,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            _buildKeypadRow(rx, keyHeight, gap, [
              ('1', ''),
              ('2', 'ABC'),
              ('3', 'DEF'),
            ]),
            SizedBox(height: gap),
            _buildKeypadRow(rx, keyHeight, gap, [
              ('4', 'GHI'),
              ('5', 'JKL'),
              ('6', 'MNO'),
            ]),
            SizedBox(height: gap),
            _buildKeypadRow(rx, keyHeight, gap, [
              ('7', 'PQRS'),
              ('8', 'TUV'),
              ('9', 'WXYZ'),
            ]),
            SizedBox(height: gap),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: keyHeight,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: widget.isSetupMode ? null : _handleBiometricUnlock,
                      child: Center(
                        child: widget.isSetupMode
                            ? const SizedBox.shrink()
                            : Icon(
                                LucideIcons.fingerprint_pattern,
                                size: compact ? 22 : 28,
                                color: VaultColors.primaryBlue,
                              ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: gap),
                Expanded(
                  child: _KeypadTile(
                    digit: '0',
                    letters: compact ? '' : '+',
                    height: keyHeight,
                    fontSize: rx.sp(19),
                    onTap: () => _onDigitPressed('0'),
                  ),
                ),
                SizedBox(width: gap),
                Expanded(
                  child: SizedBox(
                    height: keyHeight,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _onBackspace,
                      child: Center(
                        child: Icon(
                          LucideIcons.arrow_big_left,
                          size: compact ? 19 : 22,
                          color: VaultColors.inkSlate,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildKeypadRow(
    VaultResponsive rx,
    double keyHeight,
    double gap,
    List<(String, String)> keys,
  ) {
    return Row(
      children: [
        for (int i = 0; i < keys.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(
            child: _KeypadTile(
              digit: keys[i].$1,
              letters: rx.isCompact ? '' : keys[i].$2,
              height: keyHeight,
              fontSize: rx.sp(19),
              onTap: () => _onDigitPressed(keys[i].$1),
            ),
          ),
        ],
      ],
    );
  }
}

class _KeypadTile extends StatelessWidget {
  final String digit;
  final String letters;
  final double height;
  final double fontSize;
  final VoidCallback onTap;

  const _KeypadTile({
    required this.digit,
    required this.letters,
    required this.height,
    required this.fontSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: VaultColors.inputFill,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                digit,
                style: VaultTextStyles.heading(
                  fontSize,
                  weight: FontWeight.w600,
                ),
              ),
              if (letters.isNotEmpty)
                Text(
                  letters,
                  style: VaultTextStyles.mono(
                    9.5,
                    weight: FontWeight.w600,
                    color: VaultColors.inkSlate,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KineticVaultEmblem extends StatelessWidget {
  final Animation<double> rotateAnimation;
  final double size;

  const _KineticVaultEmblem({
    required this.rotateAnimation,
    this.size = 78,
  });

  @override
  Widget build(BuildContext context) {
    final innerSize = size * 0.82;
    final badgeSize = size * 0.31;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          RotationTransition(
            turns: rotateAnimation,
            child: CustomPaint(
              size: Size(size, size),
              painter: _CipherTicksPainter(),
            ),
          ),
          Container(
            width: innerSize,
            height: innerSize,
            padding: EdgeInsets.all(size * 0.075),
            decoration: BoxDecoration(
              color: VaultColors.softBlueBg,
              borderRadius: BorderRadius.circular(size * 0.23),
            ),
            child: Container(
              decoration: BoxDecoration(
                color: VaultColors.primaryBlue,
                borderRadius: BorderRadius.circular(size * 0.165),
              ),
              child: const Align(
                alignment: Alignment(-0.55, 0),
                child: CircleAvatar(
                  radius: 2.2,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
          ),
          Positioned(
            right: 2,
            bottom: 2,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              decoration: BoxDecoration(
                color: const Color(0xFF6EE7B7),
                shape: BoxShape.circle,
                border: Border.all(color: VaultColors.canvas, width: 2),
              ),
              child: Icon(
                LucideIcons.shield_check,
                size: badgeSize * 0.58,
                color: const Color(0xFF064E3B),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CipherTicksPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final paint = Paint()
      ..color = VaultColors.primaryBlue.withValues(alpha: 0.22)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    const tickCount = 16;
    for (int i = 0; i < tickCount; i++) {
      final angle = (2 * math.pi / tickCount) * i;
      final start = Offset(
        center.dx + (radius - 3) * math.cos(angle),
        center.dy + (radius - 3) * math.sin(angle),
      );
      final end = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      canvas.drawLine(start, end, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MasterStrengthPill extends StatelessWidget {
  final PasswordStrength strength;
  const _MasterStrengthPill({required this.strength});

  @override
  Widget build(BuildContext context) {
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: VaultTextStyles.heading(11, color: color),
      ),
    );
  }
}

class _MasterStrengthBar extends StatelessWidget {
  final PasswordStrength strength;
  const _MasterStrengthBar({required this.strength});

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