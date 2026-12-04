import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_feedback.dart';
import '../../core/widgets/abid_brand_logo.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state_view.dart';
import '../../models/app_category.dart';
import '../../models/app_entry.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/catalog_dashboard.dart';
import 'add_edit_app_screen.dart';
import 'app_detail_screen.dart';

/// Primary Catalog tab for managing applications listed on abidstore.site.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    required this.onOpenSettings,
    required this.onGeneratePost,
  });

  final VoidCallback onOpenSettings;
  final void Function(AppEntry app) onGeneratePost;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmRemoveSampleData(CatalogProvider catalog) async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Remove Demo Data?',
      message:
          'This removes only the built-in sample applications and keeps any apps you added or edited.',
      confirmLabel: 'Remove Demo Apps',
      isDestructive: true,
      icon: Icons.cleaning_services_outlined,
    );
    if (!confirmed || !mounted) return;
    final removed = await catalog.removeSampleData();
    if (mounted) {
      AppFeedback.showSuccess(context, 'Removed $removed demo application(s).');
    }
  }

  void _openAddApp() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AddEditAppScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final filtered = catalog.filteredApps;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const AbidBrandLogo(size: 30),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('AbidDesk'),
                Text(
                  'abidstore.site Catalog',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (catalog.hasSampleData)
            IconButton(
              tooltip: 'Remove Demo Data',
              icon: const Icon(Icons.cleaning_services_outlined),
              onPressed: () => _confirmRemoveSampleData(catalog),
            ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: widget.onOpenSettings,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddApp,
        icon: const Icon(Icons.add),
        label: const Text('Add App'),
      ),
      body: Column(
        children: [
          const SizedBox(height: 12),
          CatalogDashboard(provider: catalog),
          const SizedBox(height: 10),
          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              onChanged: catalog.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Search name, package, version, or category...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: catalog.searchQuery.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchCtrl.clear();
                          catalog.setSearchQuery('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Category & Status Filter Chips
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                if (catalog.hasActiveFilters) ...[
                  ActionChip(
                    avatar: const Icon(Icons.restart_alt, size: 16),
                    label: const Text('Reset'),
                    onPressed: () {
                      _searchCtrl.clear();
                      catalog.resetFilters();
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                for (final status in AppStatusFilter.values) ...[
                  FilterChip(
                    label: Text(status.label),
                    selected: catalog.selectedStatusFilters.contains(status),
                    onSelected: (_) => catalog.toggleStatusFilter(status),
                  ),
                  const SizedBox(width: 6),
                ],
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  color: cs.outlineVariant,
                ),
                for (final category in AppCategory.values) ...[
                  FilterChip(
                    avatar: Icon(category.icon, size: 15),
                    label: Text(category.label),
                    selected: catalog.selectedCategories.contains(category),
                    onSelected: (_) => catalog.toggleCategoryFilter(category),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          if (catalog.hasSampleData)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.science_outlined,
                      size: 16,
                      color: cs.onSecondaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Demo records are loaded for immediate testing.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSecondaryContainer,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => _confirmRemoveSampleData(catalog),
                      child: const Text('Remove'),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: catalog.allApps.isEmpty
                ? EmptyStateView(
                    icon: Icons.inventory_2_outlined,
                    title: 'No Applications in Catalog',
                    message:
                        'Add an app manually or inspect a local APK/AAB in the Inspector tab to start building your abidstore.site catalog.',
                    actionLabel: 'Add First App',
                    onAction: _openAddApp,
                  )
                : filtered.isEmpty
                    ? EmptyStateView(
                        icon: Icons.filter_list_off_outlined,
                        title: 'No Matching Apps',
                        message:
                            'No local apps match your current search or filter criteria.',
                        actionLabel: 'Reset Filters',
                        onAction: () {
                          _searchCtrl.clear();
                          catalog.resetFilters();
                        },
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final app = filtered[index];
                          return AppCard(
                            app: app,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => AppDetailScreen(
                                    appId: app.id,
                                    onGeneratePost: widget.onGeneratePost,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

