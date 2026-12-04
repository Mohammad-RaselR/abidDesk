import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../models/apk_metadata.dart';
import '../../models/app_category.dart';
import '../../models/app_entry.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/settings_provider.dart';

/// Form screen for adding a new app or editing an existing Catalog record.
class AddEditAppScreen extends StatefulWidget {
  const AddEditAppScreen({
    super.key,
    this.existingApp,
    this.prefillMetadata,
  });

  final AppEntry? existingApp;
  final ApkMetadata? prefillMetadata;

  bool get isEditing => existingApp != null;

  @override
  State<AddEditAppScreen> createState() => _AddEditAppScreenState();
}

class _AddEditAppScreenState extends State<AddEditAppScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _packageCtrl;
  late final TextEditingController _versionNameCtrl;
  late final TextEditingController _versionCodeCtrl;
  late final TextEditingController _fileSizeCtrl;
  late final TextEditingController _primaryUrlCtrl;
  late final TextEditingController _mirrorUrlCtrl;
  late final TextEditingController _descriptionCtrl;
  late final TextEditingController _releaseNotesCtrl;

  late AppCategory _category;
  late bool _isPublished;
  late bool _needsUpdate;
  String? _appIconPath;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final app = widget.existingApp;
    final meta = widget.prefillMetadata;
    final settings = context.read<SettingsProvider>().settings;

    if (app != null) {
      _nameCtrl = TextEditingController(text: app.appName);
      _packageCtrl = TextEditingController(text: app.packageName);
      _versionNameCtrl = TextEditingController(text: app.currentVersionName);
      _versionCodeCtrl = TextEditingController(
        text: app.versionCode?.toString() ?? '',
      );
      _fileSizeCtrl = TextEditingController(
        text: app.fileSizeMb > 0 ? app.fileSizeMb.toString() : '',
      );
      _primaryUrlCtrl = TextEditingController(text: app.primaryDownloadUrl);
      _mirrorUrlCtrl = TextEditingController(text: app.backupMirrorUrl);
      _descriptionCtrl = TextEditingController(text: app.shortDescription);
      _releaseNotesCtrl = TextEditingController(text: app.releaseNotes);
      _category = app.category;
      _isPublished = app.isPublished;
      _needsUpdate = app.needsUpdate;
      _appIconPath = app.appIconPath;
    } else if (meta != null) {
      _nameCtrl = TextEditingController(
        text: meta.appName.isExtracted ? meta.appName.value! : '',
      );
      _packageCtrl = TextEditingController(
        text: meta.packageName.isExtracted ? meta.packageName.value! : '',
      );
      _versionNameCtrl = TextEditingController(
        text: meta.versionName.isExtracted ? meta.versionName.value! : '',
      );
      _versionCodeCtrl = TextEditingController(
        text: meta.versionCode.isExtracted
            ? meta.versionCode.value!.toString()
            : '',
      );
      _fileSizeCtrl = TextEditingController(
        text: meta.fileSizeMb.toStringAsFixed(2),
      );
      _primaryUrlCtrl = TextEditingController();
      _mirrorUrlCtrl = TextEditingController();
      _descriptionCtrl = TextEditingController();
      _releaseNotesCtrl = TextEditingController();
      _category = settings.defaultAppCategory;
      _isPublished = true;
      _needsUpdate = false;
    } else {
      _nameCtrl = TextEditingController();
      _packageCtrl = TextEditingController();
      _versionNameCtrl = TextEditingController();
      _versionCodeCtrl = TextEditingController();
      _fileSizeCtrl = TextEditingController();
      _primaryUrlCtrl = TextEditingController();
      _mirrorUrlCtrl = TextEditingController();
      _descriptionCtrl = TextEditingController();
      _releaseNotesCtrl = TextEditingController();
      _category = settings.defaultAppCategory;
      _isPublished = true;
      _needsUpdate = false;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _packageCtrl.dispose();
    _versionNameCtrl.dispose();
    _versionCodeCtrl.dispose();
    _fileSizeCtrl.dispose();
    _primaryUrlCtrl.dispose();
    _mirrorUrlCtrl.dispose();
    _descriptionCtrl.dispose();
    _releaseNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAppIcon() async {
    try {
      final result = await FilePicker.pickFile(
        dialogTitle: 'Select App Icon Image',
        type: FileType.image,
      );
      if (result != null && result.path != null) {
        setState(() => _appIconPath = result.path);
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(context, 'Unable to pick icon image: $e');
      }
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final catalog = context.read<CatalogProvider>();
    final pkg = _packageCtrl.text.trim();
    final duplicate = catalog.findByPackageName(
      pkg,
      excludeAppId: widget.existingApp?.id,
    );

    if (duplicate != null) {
      AppFeedback.showError(
        context,
        'Package "$pkg" already exists in Catalog (${duplicate.appName}). Open it to update instead.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final parsedCode = _versionCodeCtrl.text.trim().isEmpty
          ? null
          : int.parse(_versionCodeCtrl.text.trim());
      final parsedSize = _fileSizeCtrl.text.trim().isEmpty
          ? 0.0
          : double.parse(_fileSizeCtrl.text.trim());

      if (widget.isEditing) {
        final updated = widget.existingApp!.copyWith(
          appName: _nameCtrl.text.trim(),
          packageName: pkg,
          currentVersionName: _versionNameCtrl.text.trim(),
          versionCode: parsedCode,
          clearVersionCode: parsedCode == null,
          fileSizeMb: parsedSize,
          category: _category,
          primaryDownloadUrl: _primaryUrlCtrl.text.trim(),
          backupMirrorUrl: _mirrorUrlCtrl.text.trim(),
          shortDescription: _descriptionCtrl.text.trim(),
          appIconPath: _appIconPath,
          clearAppIconPath: _appIconPath == null,
          isPublished: _isPublished,
          needsUpdate: _needsUpdate,
          releaseNotes: _releaseNotesCtrl.text.trim(),
        );
        final saved = await catalog.updateApp(updated);
        if (mounted) {
          AppFeedback.showSuccess(context, 'Updated "${saved.appName}".');
          Navigator.of(context).pop(saved);
        }
      } else {
        final created = await catalog.addApp(
          appName: _nameCtrl.text.trim(),
          packageName: pkg,
          versionName: _versionNameCtrl.text.trim(),
          versionCode: parsedCode,
          fileSizeMb: parsedSize,
          category: _category,
          primaryDownloadUrl: _primaryUrlCtrl.text.trim(),
          backupMirrorUrl: _mirrorUrlCtrl.text.trim(),
          shortDescription: _descriptionCtrl.text.trim(),
          appIconPath: _appIconPath,
          isPublished: _isPublished,
          needsUpdate: _needsUpdate,
          releaseNotes: _releaseNotesCtrl.text.trim(),
        );
        if (mounted) {
          AppFeedback.showSuccess(
            context,
            'Added "${created.appName}" to Catalog.',
          );
          Navigator.of(context).pop(created);
        }
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(context, 'Failed to save application: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Application' : 'Add Application'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined, size: 18),
              label: const Text('Save'),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.prefillMetadata != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.inventory_2_outlined, color: cs.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Pre-filled from ${widget.prefillMetadata!.fileName} '
                        '(${Formatters.formatBytes(widget.prefillMetadata!.fileSizeBytes)}). Review fields and add download URLs below.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            _SectionHeader(title: 'Application Identity'),
            const SizedBox(height: 10),
            Row(
              children: [
                _IconPreviewTile(
                  iconPath: _appIconPath,
                  category: _category,
                  onPick: _pickAppIcon,
                  onClear: _appIconPath != null
                      ? () => setState(() => _appIconPath = null)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'App Name *',
                      hintText: 'e.g., NetPulse Inspector',
                    ),
                    textInputAction: TextInputAction.next,
                    validator: (v) => Validators.validateRequired(v, 'App name'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _packageCtrl,
              decoration: const InputDecoration(
                labelText: 'Package Name *',
                hintText: 'e.g., com.example.myapp',
              ),
              autocorrect: false,
              textInputAction: TextInputAction.next,
              validator: Validators.validatePackageName,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<AppCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category *'),
              items: AppCategory.values
                  .map(
                    (cat) => DropdownMenuItem(
                      value: cat,
                      child: Row(
                        children: [
                          Icon(cat.icon, size: 18),
                          const SizedBox(width: 8),
                          Text(cat.label),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 20),
            _SectionHeader(title: 'Release & Build'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _versionNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Version Name *',
                      hintText: 'e.g., 2.4.1',
                    ),
                    textInputAction: TextInputAction.next,
                    validator: Validators.validateVersionName,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _versionCodeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Version Code',
                      hintText: 'e.g., 241',
                    ),
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    validator: Validators.validateOptionalVersionCode,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _fileSizeCtrl,
              decoration: const InputDecoration(
                labelText: 'File Size (MB)',
                hintText: 'e.g., 25.4 (optional, non-negative)',
                suffixText: 'MB',
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              validator: (v) => Validators.validateFileSizeMb(v, required: false),
            ),
            const SizedBox(height: 20),
            _SectionHeader(title: 'Download Links'),
            const SizedBox(height: 10),
            TextFormField(
              controller: _primaryUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Primary Download URL *',
                hintText: 'https://abidstore.site/downloads/app.apk',
                prefixIcon: Icon(Icons.link_rounded),
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              validator: (v) => Validators.validateHttpUrl(v, required: true),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _mirrorUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Backup Mirror URL (Optional)',
                hintText: 'https://mirror.abidstore.site/app.apk',
                prefixIcon: Icon(Icons.swap_horiz_rounded),
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              validator: (v) => Validators.validateHttpUrl(v, required: false),
            ),
            const SizedBox(height: 20),
            _SectionHeader(title: 'Description & Notes'),
            const SizedBox(height: 10),
            TextFormField(
              controller: _descriptionCtrl,
              decoration: const InputDecoration(
                labelText: 'Short Description',
                hintText: 'Summarize what this Android application does...',
                alignLabelWithHint: true,
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _releaseNotesCtrl,
              decoration: const InputDecoration(
                labelText: 'Release Notes',
                hintText: '• Highlight changes or release details...',
                alignLabelWithHint: true,
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Published on abidstore.site'),
                    subtitle: Text(
                      _isPublished
                          ? 'Visible in published catalog and release views'
                          : 'Hidden from published catalog counts',
                    ),
                    value: _isPublished,
                    onChanged: (v) => setState(() => _isPublished = v),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Needs Update'),
                    subtitle: const Text(
                      'Flag this app as awaiting a newer build or patch',
                    ),
                    value: _needsUpdate,
                    onChanged: (v) => setState(() => _needsUpdate = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(
                widget.isEditing ? 'Save Changes' : 'Save to Catalog',
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}

class _IconPreviewTile extends StatelessWidget {
  const _IconPreviewTile({
    required this.iconPath,
    required this.category,
    required this.onPick,
    this.onClear,
  });

  final String? iconPath;
  final AppCategory category;
  final VoidCallback onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasFile = iconPath != null && File(iconPath!).existsSync();

    return Stack(
      clipBehavior: Clip.none,
      children: [
        InkWell(
          onTap: onPick,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: hasFile
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Image.file(File(iconPath!), fit: BoxFit.cover),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(category.icon, size: 22, color: cs.onPrimaryContainer),
                      const SizedBox(height: 2),
                      Text(
                        'Icon',
                        style: TextStyle(
                          fontSize: 10,
                          color: cs.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        if (onClear != null)
          Positioned(
            top: -6,
            right: -6,
            child: InkWell(
              onTap: onClear,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: cs.error,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.close, size: 12, color: cs.onError),
              ),
            ),
          ),
      ],
    );
  }
}

