import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../models/post_template.dart';
import '../../providers/post_studio_provider.dart';

/// Template editor allowing placeholder insertion, validation, and default reset.
class TemplateEditorScreen extends StatefulWidget {
  const TemplateEditorScreen({super.key, required this.platform});

  final PostPlatform platform;

  @override
  State<TemplateEditorScreen> createState() => _TemplateEditorScreenState();
}

class _TemplateEditorScreenState extends State<TemplateEditorScreen> {
  late final TextEditingController _ctrl;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final template = context.read<PostStudioProvider>().templateFor(
      widget.platform,
    );
    _ctrl = TextEditingController(text: template.templateText);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _insertPlaceholder(String token) {
    final sel = _ctrl.selection;
    final text = _ctrl.text;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final next = text.replaceRange(start, end, token);
    _ctrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    _validateLive(next);
  }

  void _validateLive(String text) {
    final result = context.read<PostStudioProvider>().validateTemplate(text);
    setState(() {
      _validationError = result.isValid ? null : result.errorMessage;
    });
  }

  Future<void> _save() async {
    final provider = context.read<PostStudioProvider>();
    final result = provider.validateTemplate(_ctrl.text);
    if (!result.isValid) {
      setState(() => _validationError = result.errorMessage);
      return;
    }
    await provider.saveTemplate(
      platform: widget.platform,
      templateText: _ctrl.text,
    );
    if (mounted) {
      AppFeedback.showSuccess(
        context,
        'Saved ${widget.platform.label} announcement template.',
      );
      Navigator.of(context).pop();
    }
  }

  Future<void> _restoreDefault() async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Restore Default Template?',
      message:
          'Reset the ${widget.platform.label} template back to its built-in layout?',
      confirmLabel: 'Restore Default',
      icon: Icons.restart_alt,
    );
    if (!confirmed || !mounted) return;

    await context.read<PostStudioProvider>().restoreDefaultTemplate(
      widget.platform,
    );
    final def = PostTemplate.defaultTemplateText(widget.platform);
    _ctrl.text = def;
    setState(() => _validationError = null);
    if (mounted) {
      AppFeedback.showSuccess(
        context,
        'Restored default ${widget.platform.label} template.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.platform.label} Template'),
        actions: [
          IconButton(
            tooltip: 'Restore Default',
            onPressed: _restoreDefault,
            icon: const Icon(Icons.restart_alt),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _validationError == null ? _save : null,
              child: const Text('Save'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Tap a placeholder chip to insert it at the cursor:',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: AppConstants.supportedPlaceholders.map((token) {
              return ActionChip(
                label: Text(
                  token,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
                onPressed: () => _insertPlaceholder(token),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _ctrl,
            maxLines: 14,
            onChanged: _validateLive,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            decoration: InputDecoration(
              labelText: 'Announcement Template',
              alignLabelWithHint: true,
              errorText: _validationError,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Text(
              'Missing optional values (such as an empty Mirror URL or missing Version Code) are handled cleanly when generating posts.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

