import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/empty_state_view.dart';
import '../../core/widgets/stat_chip_card.dart';
import '../../models/link_record.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/link_checker_provider.dart';
import '../../widgets/link_record_tile.dart';
import 'link_detail_screen.dart';

/// Download URL health monitor tab for Primary and Mirror app links.
class LinkCheckerScreen extends StatefulWidget {
  const LinkCheckerScreen({super.key, required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  State<LinkCheckerScreen> createState() => _LinkCheckerScreenState();
}

class _LinkCheckerScreenState extends State<LinkCheckerScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _editUrlDialog(
    LinkCheckerProvider provider,
    LinkRecord record,
  ) async {
    final ctrl = TextEditingController(text: record.url);
    final formKey = GlobalKey<FormState>();

    final newUrl = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit ${record.urlType.label} URL'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            decoration: const InputDecoration(
              labelText: 'Download URL *',
              hintText: 'https://abidstore.site/...',
            ),
            keyboardType: TextInputType.url,
            autocorrect: false,
            maxLines: 2,
            validator: (v) => Validators.validateHttpUrl(v, required: true),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(ctx).pop(ctrl.text.trim());
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (newUrl == null || !mounted) return;
    await provider.editRecordUrl(record: record, newUrl: newUrl);
    if (mounted) {
      context.read<CatalogProvider>().reload();
      AppFeedback.showSuccess(
        context,
        'Updated URL and reset status to Unchecked.',
      );
    }
  }

  Future<void> _checkAll(LinkCheckerProvider provider) async {
    final ok = await provider.checkAllLinks();
    if (!mounted) return;
    if (!ok && provider.lastBannerError != null) {
      AppFeedback.showError(context, provider.lastBannerError!);
    } else if (ok) {
      AppFeedback.showSuccess(
        context,
        'Completed link check (${provider.aliveCount} alive, ${provider.brokenCount} broken).',
      );
    }
  }

  Future<void> _checkSingle(
    LinkCheckerProvider provider,
    LinkRecord record,
  ) async {
    final updated = await provider.checkSingleRecord(record);
    if (!mounted) return;
    if (updated == null && provider.lastBannerError != null) {
      AppFeedback.showError(context, provider.lastBannerError!);
    } else if (updated != null) {
      AppFeedback.showInfo(
        context,
        '${updated.urlType.label} URL: ${updated.status.label}'
        '${updated.httpStatusCode != null ? ' (HTTP ${updated.httpStatusCode})' : ''}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LinkCheckerProvider>();
    final records = provider.filteredRecords;
    final cs = Theme.of(context).colorScheme;
    final abid = context.abidColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Link Checker'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: widget.onOpenSettings,
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 12),
          // Overview cards
          SizedBox(
            height: 66,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 100),
                  child: StatChipCard(
                    label: 'Total URLs',
                    value: provider.totalUrlsCount,
                    icon: Icons.link_rounded,
                    accentColor: cs.primary,
                    selected: provider.statusFilter == null,
                    onTap: () => provider.setStatusFilter(null),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 96),
                  child: StatChipCard(
                    label: 'Alive',
                    value: provider.aliveCount,
                    icon: Icons.check_circle_outline,
                    accentColor: abid.statusAlive,
                    selected: provider.statusFilter == LinkStatus.alive,
                    onTap: () => provider.setStatusFilter(LinkStatus.alive),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 96),
                  child: StatChipCard(
                    label: 'Broken',
                    value: provider.brokenCount,
                    icon: Icons.broken_image_outlined,
                    accentColor: abid.statusBroken,
                    selected: provider.statusFilter == LinkStatus.broken,
                    onTap: () => provider.setStatusFilter(LinkStatus.broken),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 102),
                  child: StatChipCard(
                    label: 'Unchecked',
                    value: provider.uncheckedCount,
                    icon: Icons.help_outline,
                    accentColor: abid.statusNeutral,
                    selected: provider.statusFilter == LinkStatus.unchecked,
                    onTap: () => provider.setStatusFilter(LinkStatus.unchecked),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 112),
                  child: StatChipCard(
                    label: 'Restricted',
                    value: provider.restrictedOrUnknownCount,
                    icon: Icons.warning_amber_rounded,
                    accentColor: abid.statusWarning,
                    selected: provider.statusFilter ==
                        LinkStatus.restrictedOrUnknown,
                    onTap: () => provider.setStatusFilter(
                      LinkStatus.restrictedOrUnknown,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Action & Search bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: provider.setSearchQuery,
                    decoration: InputDecoration(
                      hintText: 'Filter by app or URL...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: provider.searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _searchCtrl.clear();
                                provider.setSearchQuery('');
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: provider.isCheckingBatch ||
                          provider.totalUrlsCount == 0
                      ? null
                      : () => _checkAll(provider),
                  icon: provider.isCheckingBatch
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    provider.isCheckingBatch ? 'Checking' : 'Check All',
                  ),
                ),
              ],
            ),
          ),

          if (provider.isCheckingBatch)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinearProgressIndicator(
                    value: provider.totalCheckCount > 0
                        ? provider.completedCount / provider.totalCheckCount
                        : null,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Checked ${provider.completedCount} of ${provider.totalCheckCount} URL(s)...',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),

          if (provider.lastBannerError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: abid.statusWarning.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: abid.statusWarning.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.wifi_off_rounded,
                      size: 18,
                      color: abid.statusWarning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        provider.lastBannerError!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: provider.clearBannerError,
                      icon: const Icon(Icons.close, size: 16),
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 8),
          Expanded(
            child: provider.allRecords.isEmpty
                ? const EmptyStateView(
                    icon: Icons.link_off_rounded,
                    title: 'No Download Links Tracked',
                    message:
                        'Add applications with Primary or Mirror download URLs in the Catalog tab to monitor them here.',
                  )
                : records.isEmpty
                    ? EmptyStateView(
                        icon: Icons.filter_alt_off_outlined,
                        title: 'No Matching Links',
                        message:
                            'No download links match the active status or search filter.',
                        actionLabel: 'Show All Links',
                        onAction: () {
                          _searchCtrl.clear();
                          provider.setSearchQuery('');
                          provider.setStatusFilter(null);
                        },
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: records.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final record = records[idx];
                          final app = provider.appForRecord(record);
                          return LinkRecordTile(
                            record: record,
                            app: app,
                            isChecking: provider.isCheckingRecord(record.id),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      LinkDetailScreen(recordId: record.id),
                                ),
                              );
                            },
                            onCheckAgain: () => _checkSingle(provider, record),
                            onEditUrl: () => _editUrlDialog(provider, record),
                            onCopyUrl: () => AppFeedback.copyToClipboard(
                              context,
                              record.url,
                              label: '${record.urlType.label} URL',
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

