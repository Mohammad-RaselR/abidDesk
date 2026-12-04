import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/stat_chip_card.dart';
import '../providers/catalog_provider.dart';

/// Top summary dashboard displaying live metrics computed from local Catalog records.
class CatalogDashboard extends StatelessWidget {
  const CatalogDashboard({super.key, required this.provider});

  final CatalogProvider provider;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final abid = context.abidColors;

    final cards = [
      StatChipCard(
        label: 'Total Apps',
        value: provider.totalAppsCount,
        icon: Icons.apps_rounded,
        accentColor: cs.primary,
        selected: !provider.hasActiveFilters,
        onTap: provider.hasActiveFilters ? provider.resetFilters : null,
      ),
      StatChipCard(
        label: 'Published',
        value: provider.publishedAppsCount,
        icon: Icons.check_circle_outline,
        accentColor: abid.statusAlive,
        selected:
            provider.selectedStatusFilters.contains(AppStatusFilter.published),
        onTap: () => provider.toggleStatusFilter(AppStatusFilter.published),
      ),
      StatChipCard(
        label: 'Hidden',
        value: provider.hiddenAppsCount,
        icon: Icons.visibility_off_outlined,
        accentColor: abid.statusNeutral,
        selected:
            provider.selectedStatusFilters.contains(AppStatusFilter.hidden),
        onTap: () => provider.toggleStatusFilter(AppStatusFilter.hidden),
      ),
      StatChipCard(
        label: 'Needs Update',
        value: provider.needsUpdateCount,
        icon: Icons.system_update_alt_rounded,
        accentColor: abid.statusWarning,
        selected:
            provider.selectedStatusFilters.contains(AppStatusFilter.needsUpdate),
        onTap: () => provider.toggleStatusFilter(AppStatusFilter.needsUpdate),
      ),
      StatChipCard(
        label: 'Categories',
        value: provider.totalCategoriesCount,
        icon: Icons.category_outlined,
        accentColor: abid.tealAccent,
      ),
    ];

    return SizedBox(
      height: 66,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 108),
          child: cards[index],
        ),
      ),
    );
  }
}

