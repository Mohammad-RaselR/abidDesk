import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/abid_brand_logo.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../models/app_category.dart';
import '../../models/app_settings.dart';
import '../../models/backup_model.dart';
import '../../models/post_template.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/link_checker_provider.dart';
import '../../providers/post_studio_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/backup_service.dart';

/// Application settings, preferences, JSON backup, and local data management.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.backupService});

  final BackupService backupService;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isBusy = false;

  void _reloadAllProviders() {
    context.read<SettingsProvider>().reloadFromStorage();
    context.read<CatalogProvider>().reload();
    context.read<LinkCheckerProvider>().reload();
    context.read<PostStudioProvider>().reload();
  }

  Future<void> _editWebsiteUrl(SettingsProvider provider) async {
    final ctrl = TextEditingController(text: provider.settings.websiteUrl);
    final formKey = GlobalKey<FormState>();

    final newUrl = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Website Address'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            decoration: const InputDecoration(
              labelText: 'Store Website URL',
              hintText: 'https://abidstore.site',
            ),
            keyboardType: TextInputType.url,
            validator: Validators.validateWebsiteUrl,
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
    await provider.setWebsiteUrl(newUrl);
    if (mounted) {
      AppFeedback.showSuccess(
        context,
        'Updated website address to ${provider.settings.websiteUrl}.',
      );
    }
  }

  Future<void> _editDeveloperInfo(SettingsProvider provider) async {
    final nameCtrl = TextEditingController(
      text: provider.settings.developerName,
    );
    final noteCtrl = TextEditingController(
      text: provider.settings.developerNote,
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Developer Information'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Developer / Owner'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Store Note'),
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
            child: const Text('Save'),
          ),
        ],
      ),
    );

    final name = nameCtrl.text;
    final note = noteCtrl.text;
    nameCtrl.dispose();
    noteCtrl.dispose();

    if (confirmed != true || !mounted) return;
    await provider.updateDeveloperInfo(name: name, note: note);
    if (mounted) {
      AppFeedback.showSuccess(context, 'Developer information saved.');
    }
  }

  Future<void> _exportBackup() async {
    setState(() => _isBusy = true);
    try {
      final file = await widget.backupService.exportToLocalFile();
      if (!mounted) return;
      final shouldShare = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.backup_outlined, size: 28),
          title: const Text('Backup Created'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Full JSON backup saved locally on this device:'),
              const SizedBox(height: 8),
              SelectableText(
                file.path,
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Done'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop(true),
              icon: const Icon(Icons.share_outlined, size: 17),
              label: const Text('Share Backup'),
            ),
          ],
        ),
      );
      if (shouldShare == true && mounted) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path)],
            subject: 'AbidDesk JSON Backup',
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(context, 'Backup export failed: $e');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _importBackup() async {
    setState(() => _isBusy = true);
    try {
      final useCustom = !Platform.isAndroid;
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Select AbidDesk JSON Backup',
        type: useCustom ? FileType.custom : FileType.any,
        allowedExtensions: useCustom ? const ['json'] : null,
      );
      if (picked == null || !mounted) return;

      String jsonContent;
      if (picked.path != null && picked.path!.isNotEmpty) {
        jsonContent = await File(picked.path!).readAsString();
      } else {
        jsonContent = utf8.decode(await picked.readAsBytes());
      }

      final preview = widget.backupService.parseAndPreviewBackup(jsonContent);
      if (!mounted) return;

      final choice = await _showImportPreviewDialog(preview);
      if (choice == null || !mounted) return;

      final result = await widget.backupService.applyImport(
        preview: preview,
        mode: choice.mode,
        conflictResolution: choice.conflictResolution,
      );

      _reloadAllProviders();
      if (mounted) {
        AppFeedback.showSuccess(
          context,
          choice.mode == BackupImportMode.replace
              ? 'Replaced local data with ${result.importedApps} app(s) from backup.'
              : 'Merged backup: ${result.importedApps} imported, ${result.skippedApps} skipped.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(
          context,
          'Backup import failed: ${e.toString().replaceFirst('FormatException: ', '')}',
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<_ImportDialogChoice?> _showImportPreviewDialog(
    BackupImportPreview preview,
  ) {
    var mode = BackupImportMode.merge;
    var conflictRes = MergeConflictResolution.skipExisting;

    return showDialog<_ImportDialogChoice>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final b = preview.backup;
          return AlertDialog(
            title: const Text('Import Backup Preview'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Exported: ${Formatters.formatDateTime(b.exportedAt)}\n'
                    'Format v${b.backupFormatVersion} • ${b.apps.length} apps • '
                    '${b.changelogEntries.length} changelog entries • '
                    '${b.linkRecords.length} link records • '
                    '${b.postTemplates.length} templates',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Import Mode',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  RadioGroup<BackupImportMode>(
                    groupValue: mode,
                    onChanged: (v) {
                      if (v != null) setDialogState(() => mode = v);
                    },
                    child: const Column(
                      children: [
                        RadioListTile<BackupImportMode>(
                          contentPadding: EdgeInsets.zero,
                          value: BackupImportMode.merge,
                          title: Text('Merge with existing data'),
                          subtitle: Text('Keep current records and add backup entries'),
                        ),
                        RadioListTile<BackupImportMode>(
                          contentPadding: EdgeInsets.zero,
                          value: BackupImportMode.replace,
                          title: Text('Replace existing local data'),
                          subtitle: Text('Overwrites all local records with backup'),
                        ),
                      ],
                    ),
                  ),
                  if (mode == BackupImportMode.merge && preview.hasConflicts) ...[
                    const Divider(),
                    const SizedBox(height: 6),
                    Text(
                      'Conflicts Detected (${preview.conflictingApps.length})',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Theme.of(ctx).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Matching apps: ${preview.conflictingApps.map((a) => a.packageName).join(', ')}',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                    RadioGroup<MergeConflictResolution>(
                      groupValue: conflictRes,
                      onChanged: (v) {
                        if (v != null) setDialogState(() => conflictRes = v);
                      },
                      child: const Column(
                        children: [
                          RadioListTile<MergeConflictResolution>(
                            contentPadding: EdgeInsets.zero,
                            value: MergeConflictResolution.skipExisting,
                            title: Text('Skip existing apps'),
                          ),
                          RadioListTile<MergeConflictResolution>(
                            contentPadding: EdgeInsets.zero,
                            value: MergeConflictResolution.overwriteExisting,
                            title: Text('Overwrite existing apps with backup'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(
                  _ImportDialogChoice(
                    mode: mode,
                    conflictResolution: conflictRes,
                  ),
                ),
                child: const Text('Confirm Import'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmClearAllData() async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Clear All Local Data?',
      message:
          'This will permanently delete ALL applications, changelog histories, '
          'link records, custom post templates, and settings stored on this device. '
          'This action cannot be undone unless you have a JSON backup.',
      confirmLabel: 'Delete Everything',
      isDestructive: true,
      icon: Icons.warning_amber_rounded,
    );
    if (!confirmed || !mounted) return;

    await widget.backupService.clearAllLocalData();
    _reloadAllProviders();
    if (mounted) {
      AppFeedback.showSuccess(context, 'All local AbidDesk data cleared.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsProv = context.watch<SettingsProvider>();
    final settings = settingsProv.settings;
    final catalog = context.watch<CatalogProvider>();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Appearance
              _SettingsSectionTitle('Appearance'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Theme Mode',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<AppThemePreference>(
                          segments: AppThemePreference.values
                              .map(
                                (pref) => ButtonSegment(
                                  value: pref,
                                  label: Text(
                                    pref == AppThemePreference.system
                                        ? 'System'
                                        : pref.label,
                                  ),
                                  icon: Icon(switch (pref) {
                                    AppThemePreference.system =>
                                      Icons.brightness_auto_outlined,
                                    AppThemePreference.light =>
                                      Icons.light_mode_outlined,
                                    AppThemePreference.dark =>
                                      Icons.dark_mode_outlined,
                                  }, size: 17),
                                ),
                              )
                              .toList(),
                          selected: {settings.themePreference},
                          onSelectionChanged: (set) =>
                              settingsProv.setThemePreference(set.first),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // General
              _SettingsSectionTitle('General'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.language_outlined),
                      title: const Text('Website Address'),
                      subtitle: Text(settings.websiteUrl),
                      trailing: const Icon(Icons.edit_outlined, size: 18),
                      onTap: () => _editWebsiteUrl(settingsProv),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.campaign_outlined),
                      title: const Text('Default Post Platform'),
                      trailing: DropdownButton<PostPlatform>(
                        value: settings.defaultPostPlatform,
                        underline: const SizedBox.shrink(),
                        items: PostPlatform.values
                            .map(
                              (p) => DropdownMenuItem(
                                value: p,
                                child: Text(p.label),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            settingsProv.setDefaultPostPlatform(v);
                          }
                        },
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.category_outlined),
                      title: const Text('Default App Category'),
                      trailing: DropdownButton<AppCategory>(
                        value: settings.defaultAppCategory,
                        underline: const SizedBox.shrink(),
                        items: AppCategory.values
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(c.label),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            settingsProv.setDefaultAppCategory(v);
                          }
                        },
                      ),
                    ),
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.timer_outlined, size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Link-Check Timeout: ${settings.linkCheckTimeoutSeconds}s',
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            min: AppConstants.minLinkTimeoutSeconds.toDouble(),
                            max: AppConstants.maxLinkTimeoutSeconds.toDouble(),
                            divisions: AppConstants.maxLinkTimeoutSeconds -
                                AppConstants.minLinkTimeoutSeconds,
                            value: settings.linkCheckTimeoutSeconds.toDouble(),
                            label: '${settings.linkCheckTimeoutSeconds}s',
                            onChanged: (v) =>
                                settingsProv.setLinkCheckTimeout(v.round()),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.tune_outlined, size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Link-Check Concurrency: ${settings.linkCheckConcurrency} parallel',
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            min: AppConstants.minLinkConcurrency.toDouble(),
                            max: AppConstants.maxLinkConcurrency.toDouble(),
                            divisions: AppConstants.maxLinkConcurrency -
                                AppConstants.minLinkConcurrency,
                            value: settings.linkCheckConcurrency.toDouble(),
                            label: '${settings.linkCheckConcurrency}',
                            onChanged: (v) =>
                                settingsProv.setLinkCheckConcurrency(v.round()),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Data Management
              _SettingsSectionTitle('Data Management & Backup'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.file_upload_outlined),
                      title: const Text('Export JSON Backup'),
                      subtitle: const Text(
                        'Export apps, changelogs, link checks, templates & settings',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _isBusy ? null : _exportBackup,
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.file_download_outlined),
                      title: const Text('Import JSON Backup'),
                      subtitle: const Text(
                        'Validate & restore using Merge or Replace mode',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _isBusy ? null : _importBackup,
                    ),
                    if (catalog.hasSampleData) ...[
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.cleaning_services_outlined),
                        title: const Text('Remove Demo Applications'),
                        subtitle: const Text(
                          'Delete sample records while keeping your own entries',
                        ),
                        onTap: () async {
                          final removed = await catalog.removeSampleData();
                          if (context.mounted) {
                            AppFeedback.showSuccess(
                              context,
                              'Removed $removed demo application(s).',
                            );
                          }
                        },
                      ),
                    ],
                    const Divider(),
                    ListTile(
                      leading: Icon(
                        Icons.delete_forever_outlined,
                        color: cs.error,
                      ),
                      title: Text(
                        'Clear All Local Data',
                        style: TextStyle(
                          color: cs.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Erase all local apps, histories, links, and custom templates',
                      ),
                      onTap: _isBusy ? null : _confirmClearAllData,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // About
              _SettingsSectionTitle('About AbidDesk'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const AbidBrandLogo(size: 36),
                      title: const Text(AppConstants.appName),
                      subtitle: Text(
                        'Version ${AppConstants.appVersion} • ${AppConstants.websiteHost}',
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.person_outline),
                      title: Text('Developer: ${settings.developerName}'),
                      subtitle: Text(settings.developerNote),
                      trailing: const Icon(Icons.edit_outlined, size: 18),
                      onTap: () => _editDeveloperInfo(settingsProv),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.offline_pin_outlined),
                      title: const Text('Offline-First Storage'),
                      subtitle: Text(
                        'All store records remain locally on your device. Schema v${settings.schemaVersion}.',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
            ],
          ),
          if (_isBusy)
            Container(
              color: cs.scrim.withValues(alpha: 0.3),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

class _SettingsSectionTitle extends StatelessWidget {
  const _SettingsSectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _ImportDialogChoice {
  const _ImportDialogChoice({
    required this.mode,
    required this.conflictResolution,
  });

  final BackupImportMode mode;
  final MergeConflictResolution conflictResolution;
}
