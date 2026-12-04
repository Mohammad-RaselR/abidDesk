import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/app_entry.dart';
import '../../models/changelog_entry.dart';
import '../../providers/catalog_provider.dart';
import 'add_edit_app_screen.dart';
import 'version_update_screen.dart';

/// Detailed inspection and management screen for a single Catalog application.
class AppDetailScreen extends StatelessWidget {
  const AppDetailScreen({
    super.key,
    required this.appId,
    required this.onGeneratePost,
  });

  final String appId;
  final void Function(AppEntry app) onGeneratePost;

  Future<void> _openExternalUrl(BuildContext context, String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) {
      AppFeedback.showError(context, 'Invalid URL format.');
      return;
    }
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        AppFeedback.showError(
          context,
          'Could not open URL in external browser.',
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.showError(context, 'Failed to launch URL: $e');
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context, AppEntry app) async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Delete Application?',
      message:
          'This will permanently remove "${app.appName}" (${app.packageName}), '
          'along with its changelog history and link health records.',
      confirmLabel: 'Delete App',
      isDestructive: true,
      icon: Icons.delete_forever_outlined,
    );
    if (!confirmed || !context.mounted) return;
    await context.read<CatalogProvider>().deleteApp(app.id);
    if (context.mounted) {
      AppFeedback.showSuccess(context, 'Deleted "${app.appName}".');
      Navigator.of(context).pop();
    }
  }

  Future<void> _editHistoryNotes(
    BuildContext context,
    ChangelogEntry entry,
  ) async {
    final ctrl = TextEditingController(text: entry.releaseNotes);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit v${entry.versionName} Release Notes'),
        content: TextField(
          controller: ctrl,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Release Notes',
            alignLabelWithHint: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final text = ctrl.text.trim();
              if (text.isEmpty) return;
              Navigator.of(ctx).pop(text);
            },
            child: const Text('Save Notes'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (updated == null || !context.mounted) return;
    await context.read<CatalogProvider>().editChangelogNotes(
      entry: entry,
      updatedNotes: updated,
    );
    if (context.mounted) {
      AppFeedback.showSuccess(
        context,
        'Updated release notes for v${entry.versionName}.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final app = catalog.getById(appId);

    if (app == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('App Details')),
        body: const Center(child: Text('Application record no longer exists.')),
      );
    }

    final changelogs = catalog.getChangelogsForApp(app.id);
    final cs = Theme.of(context).colorScheme;
    final abid = context.abidColors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(app.appName),
        actions: [
          IconButton(
            tooltip: 'Edit App',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AddEditAppScreen(existingApp: app),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Delete App',
            icon: Icon(Icons.delete_outline, color: cs.error),
            onPressed: () => _confirmDelete(context, app),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _DetailIcon(app: app),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(app.appName, style: textTheme.titleLarge),
                            const SizedBox(height: 3),
                            SelectableText(
                              app.packageName,
                              style: textTheme.bodySmall?.copyWith(
                                fontFamily: 'monospace',
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                StatusBadge(
                                  label: app.category.label,
                                  color: abid.electricBlue,
                                  icon: app.category.icon,
                                ),
                                StatusBadge(
                                  label: app.isPublished
                                      ? 'Published'
                                      : 'Hidden',
                                  color: app.isPublished
                                      ? abid.statusAlive
                                      : abid.statusNeutral,
                                  icon: app.isPublished
                                      ? Icons.public_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                if (app.needsUpdate)
                                  StatusBadge(
                                    label: 'Needs Update',
                                    color: abid.statusWarning,
                                    icon: Icons.update_outlined,
                                  ),
                                if (app.isSample)
                                  StatusBadge(
                                    label: 'Demo Record',
                                    color: abid.tealAccent,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _KeyValueCell(
                          label: 'Current Version',
                          value: app.versionCode != null
                              ? 'v${app.currentVersionName} (${app.versionCode})'
                              : 'v${app.currentVersionName}',
                        ),
                      ),
                      Expanded(
                        child: _KeyValueCell(
                          label: 'File Size',
                          value: Formatters.formatSizeMb(app.fileSizeMb),
                        ),
                      ),
                      Expanded(
                        child: _KeyValueCell(
                          label: 'Last Updated',
                          value: Formatters.formatDate(app.updatedAt),
                        ),
                      ),
                    ],
                  ),
                  if (app.shortDescription.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      app.shortDescription,
                      style: textTheme.bodyMedium?.copyWith(height: 1.4),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Quick Actions Grid
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Management Actions', style: textTheme.titleSmall),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => VersionUpdateScreen(app: app),
                            ),
                          );
                        },
                        icon: const Icon(Icons.system_update_alt, size: 18),
                        label: const Text('Update Version'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          onGeneratePost(app);
                        },
                        icon: const Icon(Icons.campaign_outlined, size: 18),
                        label: const Text('Generate Release Post'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await catalog.togglePublished(app);
                          if (context.mounted) {
                            AppFeedback.showSuccess(
                              context,
                              app.isPublished
                                  ? 'Marked "${app.appName}" as Hidden.'
                                  : 'Published "${app.appName}".',
                            );
                          }
                        },
                        icon: Icon(
                          app.isPublished
                              ? Icons.visibility_off_outlined
                              : Icons.public_outlined,
                          size: 18,
                        ),
                        label: Text(
                          app.isPublished ? 'Hide App' : 'Publish App',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await catalog.toggleNeedsUpdate(app);
                          if (context.mounted) {
                            AppFeedback.showSuccess(
                              context,
                              app.needsUpdate
                                  ? 'Cleared Needs Update flag.'
                                  : 'Flagged as Needs Update.',
                            );
                          }
                        },
                        icon: const Icon(Icons.flag_outlined, size: 18),
                        label: Text(
                          app.needsUpdate
                              ? 'Clear Update Flag'
                              : 'Mark Needs Update',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Download Links Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Download URLs', style: textTheme.titleSmall),
                  const SizedBox(height: 10),
                  _UrlActionTile(
                    label: 'Primary Download URL',
                    url: app.primaryDownloadUrl,
                    onCopy: () => AppFeedback.copyToClipboard(
                      context,
                      app.primaryDownloadUrl,
                      label: 'Primary URL',
                    ),
                    onOpen: () =>
                        _openExternalUrl(context, app.primaryDownloadUrl),
                  ),
                  const SizedBox(height: 10),
                  if (app.hasMirrorUrl)
                    _UrlActionTile(
                      label: 'Backup Mirror URL',
                      url: app.backupMirrorUrl,
                      onCopy: () => AppFeedback.copyToClipboard(
                        context,
                        app.backupMirrorUrl,
                        label: 'Mirror URL',
                      ),
                      onOpen: () =>
                          _openExternalUrl(context, app.backupMirrorUrl),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 16,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'No backup mirror URL configured.',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Current Release Notes
          if (app.releaseNotes.trim().isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Latest Release Notes', style: textTheme.titleSmall),
                    const SizedBox(height: 8),
                    SelectableText(
                      app.releaseNotes,
                      style: textTheme.bodyMedium?.copyWith(height: 1.45),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Changelog Timeline (Newest First)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Changelog History (${changelogs.length})',
                          style: textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        'Newest first',
                        style: textTheme.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (changelogs.isEmpty)
                    Text(
                      'No archived version history yet. Use "Update Version" when shipping the next build.',
                      style: textTheme.bodySmall,
                    )
                  else
                    ...List.generate(changelogs.length, (idx) {
                      final item = changelogs[idx];
                      final isLast = idx == changelogs.length - 1;
                      return _ChangelogTimelineItem(
                        entry: item,
                        isLatest: idx == 0,
                        isLast: isLast,
                        onEditNotes: () => _editHistoryNotes(context, item),
                      );
                    }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _DetailIcon extends StatelessWidget {
  const _DetailIcon({required this.app});

  final AppEntry app;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final path = app.appIconPath;
    if (path != null && path.isNotEmpty && File(path).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(
          File(path),
          width: 56,
          height: 56,
          fit: BoxFit.cover,
        ),
      );
    }
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Icon(app.category.icon, size: 28, color: cs.onPrimaryContainer),
    );
  }
}

class _KeyValueCell extends StatelessWidget {
  const _KeyValueCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _UrlActionTile extends StatelessWidget {
  const _UrlActionTile({
    required this.label,
    required this.url,
    required this.onCopy,
    required this.onOpen,
  });

  final String label;
  final String url;
  final VoidCallback onCopy;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Copy URL',
                onPressed: onCopy,
                icon: const Icon(Icons.copy_rounded, size: 18),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Open URL',
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
              ),
            ],
          ),
          SelectableText(
            url,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: cs.primary,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangelogTimelineItem extends StatelessWidget {
  const _ChangelogTimelineItem({
    required this.entry,
    required this.isLatest,
    required this.isLast,
    required this.onEditNotes,
  });

  final ChangelogEntry entry;
  final bool isLatest;
  final bool isLast;
  final VoidCallback onEditNotes;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: isLatest ? cs.primary : cs.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isLatest ? cs.primary : cs.outline,
                      width: 2,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: cs.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              entry.versionCode != null
                                  ? 'v${entry.versionName} (code ${entry.versionCode})'
                                  : 'v${entry.versionName}',
                              style: textTheme.titleSmall,
                            ),
                            if (entry.previousVersionName != null)
                              Text(
                                'from v${entry.previousVersionName}',
                                style: textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Edit release notes',
                        onPressed: onEditNotes,
                        icon: const Icon(Icons.edit_note_outlined, size: 18),
                      ),
                    ],
                  ),
                  Text(
                    '${Formatters.formatDate(entry.releaseDate)}'
                    '${entry.fileSizeMb != null ? ' • ${Formatters.formatSizeMb(entry.fileSizeMb!)}' : ''}',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    entry.releaseNotes,
                    style: textTheme.bodyMedium?.copyWith(height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

