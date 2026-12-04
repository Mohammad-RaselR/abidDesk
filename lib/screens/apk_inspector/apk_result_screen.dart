import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/apk_metadata.dart';
import '../../models/app_entry.dart';
import '../../providers/catalog_provider.dart';
import '../catalog/add_edit_app_screen.dart';
import '../catalog/version_update_screen.dart';

/// Displays parsed APK/AAB metadata grouped into structured developer sections.
class ApkResultScreen extends StatelessWidget {
  const ApkResultScreen({super.key, required this.metadata});

  final ApkMetadata metadata;

  Future<void> _handleSaveToCatalog(BuildContext context) async {
    final catalog = context.read<CatalogProvider>();
    final extractedPkg = metadata.packageName.isExtracted
        ? metadata.packageName.value!.trim()
        : '';

    if (extractedPkg.isNotEmpty) {
      final existing = catalog.findByPackageName(extractedPkg);
      if (existing != null) {
        final shouldUpdate = await _showDuplicatePackageDialog(
          context,
          existing: existing,
          extracted: metadata,
        );
        if (!shouldUpdate || !context.mounted) return;
        await Navigator.of(context).push<AppEntry?>(
          MaterialPageRoute(
            builder: (_) => VersionUpdateScreen(
              app: existing,
              extractedMetadata: metadata,
            ),
          ),
        );
        return;
      }
    }

    if (!context.mounted) return;
    await Navigator.of(context).push<AppEntry?>(
      MaterialPageRoute(
        builder: (_) => AddEditAppScreen(prefillMetadata: metadata),
      ),
    );
  }

  Future<bool> _showDuplicatePackageDialog(
    BuildContext context, {
    required AppEntry existing,
    required ApkMetadata extracted,
  }) async {
    final cs = Theme.of(context).colorScheme;
    final extractedVer = extracted.versionName.isExtracted
        ? 'v${extracted.versionName.value}'
        : 'Not available';
    final extractedCode = extracted.versionCode.isExtracted
        ? ' (${extracted.versionCode.value})'
        : '';
    final existingCode =
        existing.versionCode != null ? ' (${existing.versionCode})' : '';

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.layers_outlined, color: cs.primary, size: 28),
        title: const Text('Existing Package Detected'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'A Catalog entry already exists for package "${existing.packageName}".',
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Catalog App: ${existing.appName}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Current Version: v${existing.currentVersionName}$existingCode',
                  ),
                  Text('Extracted Version: $extractedVer$extractedCode'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Choose "Update Existing App" to release a new version while preserving the current version in changelog history.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Update Existing App'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final abid = context.abidColors;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          metadata.appName.isExtracted
              ? metadata.appName.value!
              : metadata.fileName,
        ),
        actions: [
          if (metadata.permissions.isNotEmpty)
            IconButton(
              tooltip: 'Copy All Permissions',
              icon: const Icon(Icons.copy_all_outlined),
              onPressed: () => AppFeedback.copyToClipboard(
                context,
                metadata.permissions.join('\n'),
                label: 'Permissions list',
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: () => _handleSaveToCatalog(context),
            icon: const Icon(Icons.bookmark_add_outlined),
            label: const Text('Save to Catalog'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (metadata.warnings.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: abid.statusWarning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: abid.statusWarning.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: abid.statusWarning,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Extraction Notes',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final w in metadata.warnings)
                    Text('• $w', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],

          _MetadataSectionCard(
            title: 'Application Information',
            icon: Icons.android_outlined,
            rows: [
              _MetadataFieldRow(
                label: 'App Name',
                field: metadata.appName,
              ),
              _MetadataFieldRow(
                label: 'Package Name',
                field: metadata.packageName,
                monospace: true,
              ),
              _MetadataFieldRow(
                label: 'Version Name',
                field: metadata.versionName,
              ),
              _MetadataFieldRow(
                label: 'Version Code',
                field: metadata.versionCode,
              ),
            ],
          ),
          const SizedBox(height: 12),

          _MetadataSectionCard(
            title: 'Android Compatibility',
            icon: Icons.layers_outlined,
            rows: [
              _MetadataFieldRow(
                label: 'Minimum SDK',
                field: metadata.minSdk,
                formatter: (v) => Formatters.formatSdkLevel(v),
              ),
              _MetadataFieldRow(
                label: 'Target SDK',
                field: metadata.targetSdk,
                formatter: (v) => Formatters.formatSdkLevel(v),
              ),
            ],
          ),
          const SizedBox(height: 12),

          _MetadataSectionCard(
            title: 'File Information',
            icon: Icons.folder_zip_outlined,
            rows: [
              _StaticInfoRow(label: 'File Name', value: metadata.fileName),
              _StaticInfoRow(
                label: 'Extension',
                value: '.${metadata.fileExtension.toUpperCase()}',
              ),
              _StaticInfoRow(
                label: 'File Size',
                value:
                    '${Formatters.formatBytes(metadata.fileSizeBytes)} (${metadata.fileSizeMb.toStringAsFixed(2)} MB)',
              ),
              if (metadata.filePath != null && metadata.filePath!.isNotEmpty)
                _StaticInfoRow(
                  label: 'File Path',
                  value: metadata.filePath!,
                  monospace: true,
                ),
            ],
          ),
          const SizedBox(height: 12),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.security_outlined, size: 18, color: cs.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Permissions (${metadata.permissions.length})',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      StatusBadge(
                        label: metadata.permissionsStatus ==
                                MetadataFieldStatus.extracted
                            ? 'Extracted'
                            : metadata.permissionsStatus.fallbackLabel,
                        color: metadata.permissionsStatus ==
                                MetadataFieldStatus.extracted
                            ? abid.statusAlive
                            : abid.statusWarning,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (metadata.permissionsStatus !=
                      MetadataFieldStatus.extracted)
                    Text(
                      metadata.permissionsNote ??
                          metadata.permissionsStatus.fallbackLabel,
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else if (metadata.permissions.isEmpty)
                    Text(
                      'No <uses-permission> declarations found in manifest.',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: metadata.permissions.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (context, idx) {
                        final full = metadata.permissions[idx];
                        final short = Formatters.shortPermissionName(full);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              Icon(
                                Icons.verified_user_outlined,
                                size: 15,
                                color: cs.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      short,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    if (short != full)
                                      Text(
                                        full,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              fontFamily: 'monospace',
                                              fontSize: 11,
                                            ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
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

class _MetadataSectionCard extends StatelessWidget {
  const _MetadataSectionCard({
    required this.title,
    required this.icon,
    required this.rows,
  });

  final String title;
  final IconData icon;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: cs.primary),
                const SizedBox(width: 8),
                Text(title, style: Theme.of(context).textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: rows[i],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetadataFieldRow<T> extends StatelessWidget {
  const _MetadataFieldRow({
    required this.label,
    required this.field,
    this.formatter,
    this.monospace = false,
  });

  final String label;
  final MetadataField<T> field;
  final String Function(T value)? formatter;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final abid = context.abidColors;
    final cs = Theme.of(context).colorScheme;
    final extracted = field.isExtracted;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 115,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SelectableText(
                  field.displayText(formatter),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontFamily: monospace && extracted ? 'monospace' : null,
                    fontWeight: extracted ? FontWeight.w600 : FontWeight.w500,
                    color: extracted ? cs.onSurface : abid.statusWarning,
                  ),
                ),
              ),
              if (!extracted) ...[
                const SizedBox(width: 6),
                StatusBadge(
                  label: field.status.fallbackLabel,
                  color: abid.statusWarning,
                  compact: true,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StaticInfoRow extends StatelessWidget {
  const _StaticInfoRow({
    required this.label,
    required this.value,
    this.monospace = false,
  });

  final String label;
  final String value;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 115,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SelectableText(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontFamily: monospace ? 'monospace' : null,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

