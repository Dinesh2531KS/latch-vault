import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:password_manager/core/constants/vault_presets.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/entities/vault_item_type.dart';
import 'package:password_manager/presentation/widgets/brand_logo_badge.dart';

class PresetSelectorDropdown extends StatefulWidget {
  final VaultItemType itemType;
  final VaultPreset? selectedPreset;
  final ValueChanged<VaultPreset?> onPresetSelected;
  final ValueChanged<String>? onCustomNameEntered;

  const PresetSelectorDropdown({
    super.key,
    required this.itemType,
    required this.selectedPreset,
    required this.onPresetSelected,
    this.onCustomNameEntered,
  });

  @override
  State<PresetSelectorDropdown> createState() => _PresetSelectorDropdownState();
}

class _PresetSelectorDropdownState extends State<PresetSelectorDropdown>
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
  void didUpdateWidget(covariant PresetSelectorDropdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemType != widget.itemType && _isOpen) {
      _closeMenu(immediate: true);
    }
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
    final triggerOffset = renderBox.localToGlobal(Offset.zero);
    final presets = VaultPresets.forType(widget.itemType);
    if (presets.isEmpty) return;

    _overlayEntry = OverlayEntry(
      builder: (overlayContext) {
        final media = MediaQuery.of(overlayContext);
        final rx = VaultResponsive.of(overlayContext);
        final safeTop = media.padding.top + 8;
        final safeBottom = media.size.height -
            media.viewInsets.bottom -
            media.padding.bottom -
            8;

        final spaceBelow =
            safeBottom - (triggerOffset.dy + triggerSize.height + 6);
        final spaceAbove = triggerOffset.dy - safeTop - 6;

        final openUpward = spaceBelow < 210 && spaceAbove > spaceBelow;
        final rawAvailable = openUpward ? spaceAbove : spaceBelow;
        final menuMaxHeight = rawAvailable.clamp(150.0, 360.0);

        return MediaQuery(
          data: media.copyWith(
            textScaler: VaultResponsive.clampedTextScaler(overlayContext),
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
                      child: _SearchableDropdownMenuBody(
                        rx: rx,
                        width: triggerSize.width,
                        maxHeight: menuMaxHeight,
                        openUpward: openUpward,
                        itemType: widget.itemType,
                        presets: presets,
                        selectedPresetId: widget.selectedPreset?.id,
                        onSelect: (preset, customQuery) {
                          widget.onPresetSelected(preset);
                          if (preset == null && customQuery.isNotEmpty) {
                            widget.onCustomNameEntered?.call(customQuery);
                          }
                          _closeMenu();
                        },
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
    if (widget.itemType == VaultItemType.secureNote) {
      return const SizedBox.shrink();
    }

    final rx = VaultResponsive.of(context);
    final compact = rx.isCompact;
    final isBank = widget.itemType == VaultItemType.confidentialBank;
    final preset = widget.selectedPreset;

    final previewAssets = isBank
        ? const [
            'assets/images/logos/bank/hdfc.png',
            'assets/images/logos/bank/sbi.png',
            'assets/images/logos/bank/icici.png',
          ]
        : const [
            'assets/images/logos/apps/google.png',
            'assets/images/logos/apps/netflix.png',
            'assets/images/logos/apps/spotify.png',
          ];

    final stackTileDim = compact ? 24.0 : 30.0;
    final stackStep = compact ? 11.0 : 14.0;
    final stackTotalWidth = stackTileDim + (stackStep * 2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isBank ? 'Select Bank / Institution' : 'Select Account / Service',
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
                  if (preset != null) ...[
                    BrandLogoBadge(preset: preset, size: compact ? 28 : 32),
                    SizedBox(width: compact ? 8 : 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            preset.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VaultTextStyles.heading(
                              rx.sp(13.5),
                              weight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            preset.categoryTag,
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
                  ] else ...[
                    SizedBox(
                      width: stackTotalWidth,
                      height: stackTileDim,
                      child: Stack(
                        children: List.generate(previewAssets.length, (i) {
                          return Positioned(
                            left: i * stackStep,
                            child: Container(
                              width: stackTileDim,
                              height: stackTileDim,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius:
                                    BorderRadius.circular(compact ? 6 : 8),
                                border: Border.all(
                                  color: VaultColors.hairline,
                                  width: 1.1,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(compact ? 4 : 6),
                                child: Image.asset(
                                  previewAssets[i],
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    SizedBox(width: compact ? 8 : 10),
                    Expanded(
                      child: Text(
                        isBank
                            ? (compact
                                ? 'Search Banks or Custom...'
                                : 'Search 39 Banks or Custom...')
                            : (compact
                                ? 'Search Apps or Custom...'
                                : 'Search 32 Apps & Sites or Custom...'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VaultTextStyles.body(
                          rx.sp(13),
                          color: VaultColors.inkSlate,
                        ),
                      ),
                    ),
                  ],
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

class _SearchableDropdownMenuBody extends StatefulWidget {
  final VaultResponsive rx;
  final double width;
  final double maxHeight;
  final bool openUpward;
  final VaultItemType itemType;
  final List<VaultPreset> presets;
  final String? selectedPresetId;
  final void Function(VaultPreset? preset, String customQuery) onSelect;

  const _SearchableDropdownMenuBody({
    required this.rx,
    required this.width,
    required this.maxHeight,
    required this.openUpward,
    required this.itemType,
    required this.presets,
    required this.selectedPresetId,
    required this.onSelect,
  });

  @override
  State<_SearchableDropdownMenuBody> createState() =>
      _SearchableDropdownMenuBodyState();
}

class _SearchableDropdownMenuBodyState
    extends State<_SearchableDropdownMenuBody> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rx = widget.rx;
    final compact = rx.isCompact;
    final isBank = widget.itemType == VaultItemType.confidentialBank;

    final filtered = widget.presets.where((p) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.categoryTag.toLowerCase().contains(q) ||
          p.defaultUrl.toLowerCase().contains(q);
    }).toList();

    return Container(
      width: widget.width,
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      decoration: BoxDecoration(
        color: VaultColors.surface,
        borderRadius: BorderRadius.circular(compact ? 14 : 18),
        border: Border.all(color: VaultColors.hairline, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B1324).withValues(alpha: 0.14),
            blurRadius: 24,
            offset: Offset(0, widget.openUpward ? -10 : 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Pinned Search Input inside the Dropdown
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 8 : 10,
              compact ? 8 : 10,
              compact ? 8 : 10,
              compact ? 6 : 8,
            ),
            child: Container(
              height: compact ? 36 : 40,
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
              decoration: BoxDecoration(
                color: VaultColors.inputFill,
                borderRadius: BorderRadius.circular(compact ? 9 : 11),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.search,
                    size: compact ? 14 : 16,
                    color: VaultColors.primaryBlue,
                  ),
                  SizedBox(width: compact ? 6 : 8),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      autofocus: true,
                      onChanged: (v) => setState(() => _query = v.trim()),
                      style: VaultTextStyles.body(rx.sp(13.5)),
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        isDense: true,
                        hintText: isBank
                            ? (compact
                                ? 'Search bank...'
                                : 'Type bank name (e.g., HDFC, SBI)...')
                            : (compact
                                ? 'Search service...'
                                : 'Type service (e.g., Netflix, Google)...'),
                        hintStyle: VaultTextStyles.body(
                          rx.sp(12.5),
                          color: VaultColors.inkSlate,
                        ),
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                      child: Icon(
                        LucideIcons.x,
                        size: compact ? 14 : 15,
                        color: VaultColors.inkSlate,
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: VaultColors.surface,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${filtered.length}',
                        style: VaultTextStyles.mono(
                          rx.sp(10.5),
                          weight: FontWeight.w700,
                          color: VaultColors.inkSlate,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 2. "Custom / Unlisted" Action Option
          Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(compact ? 9 : 11),
              onTap: () => widget.onSelect(null, _query),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 8 : 10,
                  vertical: compact ? 6 : 8,
                ),
                decoration: BoxDecoration(
                  color: VaultColors.softBlueBg.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(compact ? 9 : 11),
                ),
                child: Row(
                  children: [
                    Container(
                      width: compact ? 24 : 28,
                      height: compact ? 24 : 28,
                      decoration: BoxDecoration(
                        color: VaultColors.surface,
                        borderRadius: BorderRadius.circular(compact ? 6 : 8),
                      ),
                      child: Icon(
                        LucideIcons.pencil_line,
                        size: compact ? 13 : 14,
                        color: VaultColors.primaryBlue,
                      ),
                    ),
                    SizedBox(width: compact ? 8 : 10),
                    Expanded(
                      child: Text(
                        _query.isNotEmpty
                            ? 'Use custom "$_query"'
                            : (isBank
                                ? 'Custom / Other Bank'
                                : 'Custom / Other Account'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VaultTextStyles.heading(
                          rx.sp(12.5),
                          color: VaultColors.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Padding(
            padding: EdgeInsets.only(top: compact ? 6 : 8),
            child: Divider(height: 1, color: VaultColors.hairline),
          ),

          // 3. Scrollable Brand / Bank Items
          Flexible(
            child: filtered.isEmpty
                ? Padding(
                    padding: EdgeInsets.all(compact ? 14 : 20),
                    child: Text(
                      'No preset matches "$_query". Tap "Use custom" above.',
                      textAlign: TextAlign.center,
                      style: VaultTextStyles.body(
                        rx.sp(12.5),
                        color: VaultColors.inkSlate,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.all(compact ? 6 : 8),
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final isSelected = item.id == widget.selectedPresetId;

                      return InkWell(
                        borderRadius: BorderRadius.circular(compact ? 9 : 11),
                        onTap: () => widget.onSelect(item, ''),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 8 : 10,
                            vertical: compact ? 6.5 : 8,
                          ),
                          margin: const EdgeInsets.only(bottom: 3),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? VaultColors.softBlueBg.withValues(alpha: 0.7)
                                : Colors.transparent,
                            borderRadius:
                                BorderRadius.circular(compact ? 9 : 11),
                          ),
                          child: Row(
                            children: [
                              BrandLogoBadge(
                                preset: item,
                                size: compact ? 28 : 34,
                              ),
                              SizedBox(width: compact ? 8 : 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: VaultTextStyles.heading(
                                        rx.sp(13.5),
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      item.defaultUrl
                                          .replaceFirst('https://', ''),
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
                              if (!compact) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: VaultColors.inputFill,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    item.categoryTag,
                                    style: VaultTextStyles.body(
                                      rx.sp(10),
                                      weight: FontWeight.w600,
                                      color: VaultColors.inkSlate,
                                    ),
                                  ),
                                ),
                              ],
                              if (isSelected) ...[
                                const SizedBox(width: 6),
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
                    },
                  ),
          ),
        ],
      ),
    );
  }
}