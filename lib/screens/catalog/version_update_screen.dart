import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../models/apk_metadata.dart';
import '../../models/app_entry.dart';
import '../../providers/catalog_provider.dart';

/// Dedicated screen for releasing a new app version while archiving history.
class VersionUpdateScreen extends StatefulWidget {
  const VersionUpdateScreen({
    super.key,
    required this.app,
    this.extractedMetadata,
  });

  final AppEntry app;
  final ApkMetadata? extractedMetadata;

  @override
  State<VersionUpdateScreen> createState() => _VersionUpdateScreenState();
}

class _VersionUpdateScreenState extends State<VersionUpdateScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _versionNameCtrl;
  late final TextEditingController _versionCodeCtrl;
  late final TextEditingController _fileSizeCtrl;
  late final TextEditingController _primaryUrlCtrl;
  late final TextEditingController _mirrorUrlCtrl;
  late final TextEditingController _releaseNotesCtrl;

  DateTime _releaseDate = DateTime.now();
  bool _clearNeedsUpdate = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final meta = widget.extractedMetadata;
    final app = widget.app;

    _versionNameCtrl = TextEditingController(
      text: meta != null && meta.versionName.isExtracted
          ? meta.versionName.value!
          : '',
    );
    _versionCodeCtrl = TextEditingController(
      text: meta != null && meta.versionCode.isExtracted
          ? meta.versionCode.value!.toString()
          : '',
    );
    _fileSizeCtrl = TextEditingController(
      text: meta != null
          ? meta.fileSizeMb.toStringAsFixed(2)
          : (app.fileSizeMb > 0 ? app.fileSizeMb.toString() : ''),
    );
    _primaryUrlCtrl = TextEditingController(text: app.primaryDownloadUrl);
    _mirrorUrlCtrl = TextEditingController(text: app.backupMirrorUrl);
    _releaseNotesCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _versionNameCtrl.dispose();
    _versionCodeCtrl.dispose();
    _fileSizeCtrl.dispose();
    _primaryUrlCtrl.dispose();
    _mirrorUrlCtrl.dispose();
    _releaseNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickReleaseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _releaseDate,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() {
        _releaseDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _releaseDate.hour,
          _releaseDate.minute,
        );
      });
    }
  }

  Future<void> _saveVersionUpdate() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    try {
      final parsedCode = _versionCodeCtrl.text.trim().isEmpty
          ? null
          : int.parse(_versionCodeCtrl.text.trim());
      final parsedSize = _fileSizeCtrl.text.trim().isEmpty
          ? null
          : double.parse(_fileSizeCtrl.text.trim());

      final updated = await context.read<CatalogProvider>().applyVersionUpdate(
        app: widget.app,
        newVersionName: _versionNameCtrl.text.trim(),
        newVersionCode: parsedCode,
        releaseNotes: _releaseNotesCtrl.text.trim(),
        newFileSizeMb: parsedSize,
        newPrimaryUrl: _primaryUrlCtrl.text.trim(),
        newMirrorUrl: _mirrorUrlCtrl.text.trim(),
        releaseDate: _releaseDate,
        clearNeedsUpdateFlag: _clearNeedsUpdate,
      );

      if (mounted) {
        AppFeedback.showSuccess(
          context,
          'Updated ${updated.appName} to v${updated.currentVersionName}. Previous version archived.',
        );
        Navigator.of(context).pop(updated);
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(context, 'Failed to apply version update: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final app = widget.app;

    return Scaffold(
      appBar: AppBar(title: const Text('Release Version Update')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: cs.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.appName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      app.packageName,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.history, size: 16, color: cs.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Archiving current version: v${app.currentVersionName}'
                            '${app.versionCode != null ? ' (code ${app.versionCode})' : ''}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: cs.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _versionNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'New Version Name *',
                      hintText: 'e.g., 2.5.0',
                    ),
                    validator: Validators.validateVersionName,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _versionCodeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Version Code',
                      hintText: 'e.g., 250',
                    ),
                    keyboardType: TextInputType.number,
                    validator: Validators.validateOptionalVersionCode,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _fileSizeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Updated File Size (MB)',
                      hintText: 'Preserves previous if empty',
                      suffixText: 'MB',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) =>
                        Validators.validateFileSizeMb(v, required: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: _pickReleaseDate,
                    borderRadius: BorderRadius.circular(10),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Release Date',
                        suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                      child: Text(Formatters.formatDate(_releaseDate)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _releaseNotesCtrl,
              decoration: const InputDecoration(
                labelText: 'Release Notes / Changelog *',
                hintText: '• Describe new features, fixes, and improvements...',
                alignLabelWithHint: true,
              ),
              maxLines: 4,
              validator: (v) =>
                  Validators.validateRequired(v, 'Changelog release notes'),
            ),
            const SizedBox(height: 16),
            Text(
              'Download URLs (existing URLs preserved unless edited)',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _primaryUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Primary Download URL *',
                prefixIcon: Icon(Icons.link_rounded),
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
              validator: (v) => Validators.validateHttpUrl(v, required: true),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _mirrorUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Backup Mirror URL (Optional)',
                prefixIcon: Icon(Icons.swap_horiz_rounded),
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
              validator: (v) => Validators.validateHttpUrl(v, required: false),
            ),
            const SizedBox(height: 12),
            Card(
              child: CheckboxListTile(
                title: const Text('Clear "Needs Update" status'),
                subtitle: const Text(
                  'Automatically mark this app as up to date once released',
                ),
                value: _clearNeedsUpdate,
                onChanged: (v) => setState(() => _clearNeedsUpdate = v ?? true),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveVersionUpdate,
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.publish_outlined),
              label: const Text('Archive Old Version & Release Update'),
            ),
          ],
        ),
      ),
    );
  }
}

