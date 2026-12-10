import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';

class FolderSelectorDropdown extends StatefulWidget {
  final List<String> folders;
  final String selectedFolder;
  final ValueChanged<String> onFolderSelected;

  const FolderSelectorDropdown({
    super.key,
    required this.folders,
    required this.selectedFolder,
    required this.onFolderSelected,
  });

  @override
  State<FolderSelectorDropdown> createState() => _FolderSelectorDropdownState();
}

class _FolderSelectorDropdownState extends State<FolderSelectorDropdown>
    with SingleTickerProviderStateMixin {
  final LayerLink _layerLink = LayerLink();
  final GlobalKey _triggerKey = GlobalKey();
  OverlayEntry? _overlayEntry;
  bool _isOpen = false;

  late final AnimationController _menuAnimController;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _menuAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _fadeAnim = CurvedAnimation(
      parent: _menuAnimController,
      curve: Curves.easeOut,
    );
    _scaleAnim = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(parent: _menuAnimController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _closeMenu(immediate: true);
    _menuAnimController.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    if (_isOpen) {
      _closeMenu();
    } else {
      _openMenu();
    }
  }

  void _openMenu() {
    final renderBox =
        _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final triggerSize = renderBox.size;
    final triggerPos = renderBox.localToGlobal(Offset.zero);
    final mq = MediaQuery.of(context);
    final rx = VaultResponsive.of(context);
    final compact = rx.isCompact;

    final safeTop = mq.padding.top + 8;
    final safeBottom =
        mq.size.height - mq.viewInsets.bottom - mq.padding.bottom - 8;
    final spaceBelow = safeBottom - (triggerPos.dy + triggerSize.height + 6);
    final spaceAbove = triggerPos.dy - safeTop - 6;

    final openUpward = spaceBelow < 180 && spaceAbove > spaceBelow;
    final availableHeight =
        (openUpward ? spaceAbove : spaceBelow).clamp(120.0, 320.0);

    final badgeDim = compact ? 26.0 : 32.0;

    _overlayEntry = OverlayEntry(
      builder: (_) {
        return MediaQuery(
          data: mq.copyWith(
            textScaler: VaultResponsive.clampedTextScaler(context),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _closeMenu,
                ),
              ),
              CompositedTransformFollower(
                link: _layerLink,
                showWhenUnlinked: false,
                targetAnchor:
                    openUpward ? Alignment.topLeft : Alignment.bottomLeft,
                followerAnchor:
                    openUpward ? Alignment.bottomLeft : Alignment.topLeft,
                offset: Offset(0, openUpward ? -6 : 6),
                child: Material(
                  color: Colors.transparent,
                  child: FadeTransition(
                    opacity: _fadeAnim,
                    child: ScaleTransition(
                      scale: _scaleAnim,
                      alignment: openUpward
                          ? Alignment.bottomCenter
                          : Alignment.topCenter,
                      child: Container(
                        width: triggerSize.width,
                        constraints: BoxConstraints(maxHeight: availableHeight),
                        padding: EdgeInsets.all(compact ? 6 : 8),
                        decoration: BoxDecoration(
                          color: VaultColors.surface,
                          borderRadius:
                              BorderRadius.circular(compact ? 14 : 18),
                          border: Border.all(
                            color: VaultColors.hairline,
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0B1324)
                                  .withValues(alpha: 0.14),
                              blurRadius: 24,
                              offset: Offset(0, openUpward ? -10 : 10),
                            ),
                          ],
                        ),
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: widget.folders.map((folder) {
                              final isSelected =
                                  folder == widget.selectedFolder;
                              final meta = _FolderMeta.of(
                                folder,
                                dark: Theme.of(context).brightness ==
                                    Brightness.dark,
                              );

                              return InkWell(
                                borderRadius:
                                    BorderRadius.circular(compact ? 9 : 11),
                                onTap: () {
                                  widget.onFolderSelected(folder);
                                  _closeMenu();
                                },
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: compact ? 8 : 10,
                                    vertical: compact ? 7 : 8.5,
                                  ),
                                  margin: const EdgeInsets.only(bottom: 3),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? VaultColors.softBlueBg
                                            .withValues(alpha: 0.7)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(
                                      compact ? 9 : 11,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: badgeDim,
                                        height: badgeDim,
                                        decoration: BoxDecoration(
                                          color: meta.bg,
                                          borderRadius: BorderRadius.circular(
                                            compact ? 7 : 9,
                                          ),
                                        ),
                                        child: Icon(
                                          meta.icon,
                                          size: compact ? 14 : 16,
                                          color: meta.fg,
                                        ),
                                      ),
                                      SizedBox(width: compact ? 8 : 11),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              folder,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: VaultTextStyles.heading(
                                                rx.sp(13.5),
                                                weight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              meta.subtitle,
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
                                      if (isSelected) ...[
                                        const SizedBox(width: 4),
                                        Icon(
                                          LucideIcons.check,
                                          size: compact ? 14 : 16,
                                          color: VaultColors.primaryBlue,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    Overlay.of(context).insert(_overlayEntry!);
    setState(() => _isOpen = true);
    _menuAnimController.forward(from: 0);
  }

  Future<void> _closeMenu({bool immediate = false}) async {
    if (!_isOpen) return;
    if (!immediate && mounted) {
      await _menuAnimController.reverse();
    }
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (mounted) {
      setState(() => _isOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rx = VaultResponsive.of(context);
    final compact = rx.isCompact;
    final badgeDim = compact ? 26.0 : 32.0;

    final current = widget.folders.contains(widget.selectedFolder)
        ? widget.selectedFolder
        : widget.folders.first;
    final meta = _FolderMeta.of(
      current,
      dark: Theme.of(context).brightness == Brightness.dark,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Folder',
          style: VaultTextStyles.body(
            rx.sp(12),
            color: VaultColors.inkSlate,
          ),
        ),
        const SizedBox(height: 6),
        CompositedTransformTarget(
          link: _layerLink,
          child: GestureDetector(
            key: _triggerKey,
            onTap: _toggleMenu,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 9 : 12,
                vertical: compact ? 8 : 10,
              ),
              decoration: BoxDecoration(
                color: _isOpen ? VaultColors.surface : VaultColors.inputFill,
                borderRadius: BorderRadius.circular(compact ? 11 : 14),
                border: Border.all(
                  color: _isOpen
                      ? VaultColors.primaryBlue
                      : VaultColors.hairline,
                  width: _isOpen ? 1.4 : 1.1,
                ),
                boxShadow: _isOpen
                    ? [
                        BoxShadow(
                          color: VaultColors.primaryBlue.withValues(alpha: 0.12),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    width: badgeDim,
                    height: badgeDim,
                    decoration: BoxDecoration(
                      color: meta.bg,
                      borderRadius: BorderRadius.circular(compact ? 7 : 9),
                    ),
                    child: Icon(
                      meta.icon,
                      size: compact ? 14 : 16,
                      color: meta.fg,
                    ),
                  ),
                  SizedBox(width: compact ? 8 : 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          current,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VaultTextStyles.heading(
                            rx.sp(13.5),
                            weight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          meta.subtitle,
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
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      LucideIcons.chevron_down,
                      size: compact ? 16 : 18,
                      color: _isOpen
                          ? VaultColors.primaryBlue
                          : VaultColors.inkSlate,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FolderMeta {
  final IconData icon;
  final Color bg;
  final Color fg;
  final String subtitle;

  const _FolderMeta({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.subtitle,
  });

  static _FolderMeta of(String folder, {required bool dark}) {
    switch (folder.toLowerCase()) {
      case 'work':
        return _FolderMeta(
          icon: LucideIcons.briefcase,
          bg: dark
              ? const Color(0xFF6366F1).withValues(alpha: 0.16)
              : const Color(0xFFEEF2FF),
          fg: dark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
          subtitle: 'Office, developer & enterprise logins',
        );
      case 'banking':
        return _FolderMeta(
          icon: LucideIcons.landmark,
          bg: VaultColors.softAmberBg,
          fg: VaultColors.alertAmber,
          subtitle: 'NetBanking, cards & PIN credentials',
        );
      case 'investments':
        return _FolderMeta(
          icon: LucideIcons.trending_up,
          bg: VaultColors.softTealBg,
          fg: VaultColors.cipherTeal,
          subtitle: 'Brokers, demat & wealth accounts',
        );
      case 'family':
        return _FolderMeta(
          icon: LucideIcons.users,
          bg: dark
              ? const Color(0xFFEC4899).withValues(alpha: 0.16)
              : const Color(0xFFFDF2F8),
          fg: dark ? const Color(0xFFF472B6) : const Color(0xFFDB2777),
          subtitle: 'Shared household & family records',
        );
      case 'personal':
      default:
        return _FolderMeta(
          icon: LucideIcons.folder,
          bg: VaultColors.softBlueBg,
          fg: VaultColors.primaryBlue,
          subtitle: 'Everyday private accounts & apps',
        );
    }
  }
}