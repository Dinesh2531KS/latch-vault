import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_manager/core/constants/vault_presets.dart';
import 'package:password_manager/core/theme/vault_theme.dart';
import 'package:password_manager/core/utils/vault_responsive.dart';
import 'package:password_manager/domain/entities/vault_entity.dart';
import 'package:password_manager/domain/entities/vault_item_type.dart';
import 'package:password_manager/presentation/provider/service_provider.dart';
import 'package:password_manager/presentation/provider/vault_filter_provider.dart';
import 'package:password_manager/presentation/provider/vault_session_provider.dart';
import 'package:password_manager/presentation/screens/vault_main_shell.dart';
import 'package:password_manager/presentation/widgets/brand_logo_badge.dart';
import 'package:password_manager/presentation/widgets/confidential_detail_sheet.dart';
import 'package:password_manager/presentation/widgets/expanded_vault_health_card.dart';
import 'package:password_manager/presentation/widgets/new_item_type_sheet.dart';
import 'package:password_manager/presentation/widgets/vault_entry_card.dart';

class VaultListTabView extends ConsumerStatefulWidget {
  const VaultListTabView({super.key});

  @override
  ConsumerState<VaultListTabView> createState() => _VaultListTabViewState();
}

class _VaultListTabViewState extends ConsumerState<VaultListTabView> {
  final _searchController = TextEditingController();

  static const _categories = ['All', 'Logins', 'Secure Notes', 'Confidential'];
  static const _folderTabs = [
    'All',
    ...kVaultCanonicalFolders,
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _copyWithFeedback(String secret, String label) async {
    await ref.read(clipboardSecurityProvider).copySensitiveText(secret);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(LucideIcons.timer, color: Color(0xFF47CD89), size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Copied $label • Auto-wipes in 30s'),
              ),
            ],
          ),
        ),
      );
  }

  int _countForCategory(
    List<VaultEntry> allEntries,
    String category,
    String selectedFolder,
  ) {
    return allEntries.where((e) {
      final matchesCat = category == 'All' ||
          e.type.filterLabel.toLowerCase() == category.toLowerCase();
      final matchesFolder = selectedFolder == 'All' ||
          normalizeVaultFolder(e.folder).toLowerCase() ==
              selectedFolder.toLowerCase();
      return matchesCat && matchesFolder;
    }).length;
  }

  int _countForFolder(
    List<VaultEntry> allEntries,
    String folder,
    String selectedCategory,
  ) {
    return allEntries.where((e) {
      final matchesCat = selectedCategory == 'All' ||
          e.type.filterLabel.toLowerCase() == selectedCategory.toLowerCase();
      final matchesFolder = folder == 'All' ||
          normalizeVaultFolder(e.folder).toLowerCase() == folder.toLowerCase();
      return matchesCat && matchesFolder;
    }).length;
  }

  IconData _iconForFolder(String folder) {
    switch (folder.toLowerCase()) {
      case 'personal':
        return LucideIcons.folder;
      case 'work':
        return LucideIcons.briefcase;
      case 'banking':
        return LucideIcons.landmark;
      case 'family':
        return LucideIcons.users;
      case 'investments':
        return LucideIcons.trending_up;
      default:
        return LucideIcons.layers;
    }
  }

  List<List<VaultEntry>> _groupEntriesByName(List<VaultEntry> entries) {
    final grouped = <String, List<VaultEntry>>{};
    for (final entry in entries) {
      final key = '${entry.type.name}::${entry.title.trim().toLowerCase()}';
      grouped.putIfAbsent(key, () => []).add(entry);
    }
    return grouped.values.toList();
  }

  void _clearAllFilters() {
    _searchController.clear();
    setState(() {});
    ref.read(searchQueryProvider.notifier).state = '';
    ref.read(selectedCategoryProvider.notifier).state = 'All';
    ref.read(selectedFolderProvider.notifier).state = 'All';
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(vaultSessionProvider);
    final filteredEntries = ref.watch(filteredVaultEntriesProvider);
    final selectedCategory = ref.watch(selectedCategoryProvider);
    final selectedFolder = ref.watch(selectedFolderProvider);
    final audit = ref.watch(vaultAuditProvider);
    final allEntries = session.entries;
    final entryGroups = _groupEntriesByName(filteredEntries);

    final hasActiveFilter = _searchController.text.isNotEmpty ||
        selectedCategory != 'All' ||
        selectedFolder != 'All';

    return LayoutBuilder(
      builder: (context, constraints) {
        final rx = VaultResponsive.of(context, constraints);
        final compact = rx.isCompact;
        final cols = rx.gridColumns;

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: rx.maxContentWidth),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // 1. Search Bar + "+ New" Button
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: compact ? 4 : 6,
                      bottom: compact ? 8 : 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: compact ? 42 : 48,
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 10 : 14,
                            ),
                            decoration: BoxDecoration(
                              color: VaultColors.surface,
                              borderRadius: BorderRadius.circular(
                                compact ? 12 : 15,
                              ),
                              border: Border.all(
                                color: VaultColors.hairline,
                                width: 1.1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.search,
                                  color: VaultColors.inkSlate,
                                  size: compact ? 17 : 20,
                                ),
                                SizedBox(width: compact ? 7 : 10),
                                Expanded(
                                  child: TextField(
                                    controller: _searchController,
                                    onChanged: (val) {
                                      setState(() {});
                                      ref
                                          .read(searchQueryProvider.notifier)
                                          .state = val;
                                    },
                                    style: VaultTextStyles.body(rx.sp(14)),
                                    decoration: InputDecoration(
                                      filled: false,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      contentPadding: EdgeInsets.zero,
                                      isDense: true,
                                      hintText: compact
                                          ? 'Search (${allEntries.length})...'
                                          : 'Search ${allEntries.length} items...',
                                      hintStyle: VaultTextStyles.body(
                                        rx.sp(14),
                                        color: VaultColors.inkSlate,
                                      ),
                                    ),
                                  ),
                                ),
                                if (_searchController.text.isNotEmpty)
                                  GestureDetector(
                                    onTap: () {
                                      _searchController.clear();
                                      setState(() {});
                                      ref
                                          .read(searchQueryProvider.notifier)
                                          .state = '';
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                        color: VaultColors.inkSlate,
                                      ),
                                    ),
                                  )
                                else if (!compact)
                                  Icon(
                                    Icons.tune_rounded,
                                    size: 19,
                                    color: VaultColors.inkSlate,
                                  ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(width: compact ? 8 : 10),
                        GestureDetector(
                          onTap: () => showNewVaultItemPicker(context),
                          child: Container(
                            height: compact ? 42 : 48,
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 12 : 18,
                            ),
                            decoration: BoxDecoration(
                              color: VaultColors.primaryBlue,
                              borderRadius: BorderRadius.circular(
                                compact ? 12 : 15,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.plus,
                                  color: Colors.white,
                                  size: compact ? 18 : 20,
                                ),
                                if (!compact) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    'New',
                                    style: VaultTextStyles.heading(
                                      rx.sp(14),
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 2. Horizontal Type Filter Pills
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: compact ? 34 : 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length,
                      separatorBuilder: (_, __) =>
                          SizedBox(width: compact ? 6 : 8),
                      itemBuilder: (context, index) {
                        final cat = _categories[index];
                        final isSelected = selectedCategory == cat;
                        final count = _countForCategory(
                          allEntries,
                          cat,
                          selectedFolder,
                        );

                        return GestureDetector(
                          onTap: () => ref
                              .read(selectedCategoryProvider.notifier)
                              .state = cat,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 11 : 15,
                              vertical: compact ? 6 : 8,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? VaultColors.primaryBlue
                                  : VaultColors.surface,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected
                                    ? VaultColors.primaryBlue
                                    : VaultColors.hairline,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                '$cat ($count)',
                                style: VaultTextStyles.heading(
                                  rx.sp(12.5),
                                  weight: FontWeight.w600,
                                  color: isSelected
                                      ? Colors.white
                                      : VaultColors.inkDark,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),

                // 3. Expanded Vault Health Card
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: compact ? 12 : 16,
                      bottom: compact ? 12 : 16,
                    ),
                    child: ExpandedVaultHealthCard(
                      totalEntries: allEntries.length,
                      audit: audit,
                      onReviewTap: () =>
                          ref.read(activeNavTabProvider.notifier).state = 2,
                    ),
                  ),
                ),

                // 4. Folder Chooser Bar
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: compact ? 10 : 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              LucideIcons.folder_open,
                              size: compact ? 13 : 14,
                              color: VaultColors.inkSlate,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'FOLDERS',
                              style: VaultTextStyles.heading(
                                rx.sp(11),
                                weight: FontWeight.w700,
                                color: VaultColors.inkSlate,
                              ).copyWith(letterSpacing: 0.7),
                            ),
                            const Spacer(),
                            if (hasActiveFilter)
                              GestureDetector(
                                onTap: _clearAllFilters,
                                child: Text(
                                  'Reset filters',
                                  style: VaultTextStyles.heading(
                                    rx.sp(11.5),
                                    color: VaultColors.primaryBlue,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: compact ? 6 : 8),
                        SizedBox(
                          height: compact ? 34 : 38,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _folderTabs.length,
                            separatorBuilder: (_, __) =>
                                SizedBox(width: compact ? 6 : 8),
                            itemBuilder: (context, index) {
                              final folder = _folderTabs[index];
                              final isSelected = selectedFolder == folder;
                              final count = _countForFolder(
                                allEntries,
                                folder,
                                selectedCategory,
                              );
                              final label =
                                  folder == 'All' ? 'All Folders' : folder;

                              return GestureDetector(
                                onTap: () => ref
                                    .read(selectedFolderProvider.notifier)
                                    .state = folder,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOut,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: compact ? 10 : 13,
                                    vertical: compact ? 6 : 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? VaultColors.softBlueBg
                                        : VaultColors.surface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSelected
                                          ? VaultColors.primaryBlue
                                          : VaultColors.hairline,
                                      width: isSelected ? 1.3 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _iconForFolder(folder),
                                        size: compact ? 13 : 14.5,
                                        color: isSelected
                                            ? VaultColors.primaryBlue
                                            : VaultColors.inkSlate,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '$label ($count)',
                                        style: VaultTextStyles.heading(
                                          rx.sp(12),
                                          weight: FontWeight.w600,
                                          color: isSelected
                                              ? VaultColors.primaryBlue
                                              : VaultColors.inkDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 5. All Saved Data Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            selectedFolder == 'All'
                                ? 'ALL SAVED ITEMS'
                                : '${selectedFolder.toUpperCase()} ITEMS',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VaultTextStyles.heading(
                              rx.sp(11.5),
                              weight: FontWeight.w700,
                              color: VaultColors.inkSlate,
                            ).copyWith(letterSpacing: 0.7),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${filteredEntries.length} ${filteredEntries.length == 1 ? 'item' : 'items'}',
                          style: VaultTextStyles.body(
                            rx.sp(12),
                            color: VaultColors.inkSlate,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 6. All Saved Vault Entries
                if (entryGroups.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Container(
                        padding: EdgeInsets.all(compact ? 16 : 24),
                        decoration: BoxDecoration(
                          color: VaultColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: VaultColors.hairline),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              LucideIcons.shield_x,
                              size: compact ? 28 : 34,
                              color: VaultColors.primaryBlue,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              allEntries.isEmpty
                                  ? 'No encrypted items yet'
                                  : selectedFolder != 'All'
                                      ? 'No items in $selectedFolder'
                                      : 'No matching items found',
                              textAlign: TextAlign.center,
                              style: VaultTextStyles.heading(rx.sp(15)),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              allEntries.isEmpty
                                  ? 'Tap "+ New" above to encrypt your first login, secure note, or bank PIN.'
                                  : 'Try selecting "All Folders" or clearing active search/category filters.',
                              textAlign: TextAlign.center,
                              style: VaultTextStyles.body(
                                rx.sp(12.5),
                                color: VaultColors.inkSlate,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else if (cols == 1)
                  SliverPadding(
                    padding: const EdgeInsets.only(bottom: 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildAnimatedGroupCard(
                          rx: rx,
                          group: entryGroups[index],
                          index: index,
                          inGrid: false,
                        ),
                        childCount: entryGroups.length,
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.only(bottom: 28),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        mainAxisExtent: 76,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildAnimatedGroupCard(
                          rx: rx,
                          group: entryGroups[index],
                          index: index,
                          inGrid: true,
                        ),
                        childCount: entryGroups.length,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAnimatedGroupCard({
    required VaultResponsive rx,
    required List<VaultEntry> group,
    required int index,
    required bool inGrid,
  }) {
    final primaryEntry = group.first;

    return TweenAnimationBuilder<double>(
      key: ValueKey(
        '${primaryEntry.type.name}_${primaryEntry.title}_${group.length}',
      ),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(
        milliseconds: 240 + (index * 45).clamp(0, 300),
      ),
      curve: Curves.easeOutCubic,
      builder: (context, anim, child) {
        return Opacity(
          opacity: anim,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - anim)),
            child: child,
          ),
        );
      },
      child: group.length == 1
          ? VaultEntryCard(
              entry: primaryEntry,
              bottomMargin: inGrid ? 0 : null,
              onTap: () => openVaultEntrySecurely(
                context: context,
                ref: ref,
                entry: primaryEntry,
              ),
              onCopySecret: _copyWithFeedback,
            )
          : _GroupedVaultEntryCard(
              rx: rx,
              entries: group,
              removeBottomMargin: inGrid,
              onTap: () => openVaultAccountGroup(
                context: context,
                ref: ref,
                entries: group,
                onCopySecret: _copyWithFeedback,
              ),
            ),
    );
  }
}

class _GroupedVaultEntryCard extends StatelessWidget {
  final VaultResponsive rx;
  final List<VaultEntry> entries;
  final VoidCallback onTap;
  final bool removeBottomMargin;

  const _GroupedVaultEntryCard({
    required this.rx,
    required this.entries,
    required this.onTap,
    this.removeBottomMargin = false,
  });

  @override
  Widget build(BuildContext context) {
    final compact = rx.isCompact;
    final primary = entries.first;
    final preset = VaultPresets.matchByTitle(primary.title);
    final hasAnyFavorite = entries.any((e) => e.isFavorite);
    final previewUsernames = entries
        .map((e) => e.username)
        .where((u) => u.isNotEmpty)
        .take(2)
        .join(' • ');
    final badgeSize = compact ? 38.0 : 44.0;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: EdgeInsets.only(bottom: removeBottomMargin ? 0 : 10),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: compact ? 10 : 13,
        ),
        decoration: BoxDecoration(
          color: VaultColors.surface,
          borderRadius: BorderRadius.circular(compact ? 15 : 18),
          border: Border.all(color: VaultColors.hairline, width: 1.1),
        ),
        child: Row(
          children: [
            if (preset != null)
              BrandLogoBadge(preset: preset, size: badgeSize)
            else
              Container(
                width: badgeSize,
                height: badgeSize,
                decoration: BoxDecoration(
                  color: primary.type == VaultItemType.confidentialBank
                      ? VaultColors.softAmberBg
                      : VaultColors.softBlueBg,
                  borderRadius: BorderRadius.circular(compact ? 11 : 13),
                ),
                child: Icon(
                  primary.type == VaultItemType.confidentialBank
                      ? LucideIcons.landmark
                      : primary.type == VaultItemType.secureNote
                          ? LucideIcons.sticky_notes
                          : LucideIcons.lock,
                  color: primary.type == VaultItemType.confidentialBank
                      ? VaultColors.alertAmber
                      : VaultColors.primaryBlue,
                  size: compact ? 18 : 21,
                ),
              ),
            SizedBox(width: compact ? 10 : 13),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          primary.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VaultTextStyles.heading(rx.sp(15)),
                        ),
                      ),
                      if (hasAnyFavorite) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.star_rounded,
                          size: compact ? 14 : 16,
                          color: VaultColors.alertAmber,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    previewUsernames.isNotEmpty
                        ? previewUsernames
                        : '${entries.length} saved accounts',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VaultTextStyles.body(
                      rx.sp(12.5),
                      color: VaultColors.inkSlate,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: compact ? 6 : 8),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 7 : 9,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: VaultColors.softBlueBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                compact ? '${entries.length}' : '${entries.length} accounts',
                style: VaultTextStyles.heading(
                  rx.sp(11.5),
                  color: VaultColors.primaryBlue,
                ),
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 6),
              Icon(
                LucideIcons.chevron_right,
                size: 18,
                color: VaultColors.inkSlate,
              ),
            ],
          ],
        ),
      ),
    );
  }
}