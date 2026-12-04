import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/apk_metadata.dart';
import '../../providers/apk_inspector_provider.dart';
import 'apk_result_screen.dart';

/// Local APK and AAB inspection tab.
class ApkInspectorScreen extends StatelessWidget {
  const ApkInspectorScreen({super.key, required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  Future<void> _selectAndInspect(BuildContext context) async {
    final provider = context.read<ApkInspectorProvider>();
    final result = await provider.pickAndInspectFile();
    if (!context.mounted) return;
    if (result != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ApkResultScreen(metadata: result),
        ),
      );
    } else if (provider.errorMessage != null) {
      AppFeedback.showError(context, provider.errorMessage!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inspector = context.watch<ApkInspectorProvider>();
    final cs = Theme.of(context).colorScheme;
    final abid = context.abidColors;
    final textTheme = Theme.of(context).textTheme;
    final last = inspector.lastResult;

    return Scaffold(
      appBar: AppBar(
        title: const Text('APK / AAB Inspector'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: onOpenSettings,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Picker Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.manage_search_rounded,
                          color: cs.onPrimaryContainer,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Local Package Analyzer',
                              style: textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '100% offline inspection — zero uploads',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Select a local .apk or .aab file from device storage to decode its AndroidManifest.xml, SDK levels, permissions, and version details.',
                    style: textTheme.bodyMedium?.copyWith(height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: inspector.isInspecting
                          ? null
                          : () => _selectAndInspect(context),
                      icon: inspector.isInspecting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.file_open_outlined),
                      label: Text(
                        inspector.isInspecting
                            ? 'Parsing Package...'
                            : 'Select APK or AAB File',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      StatusBadge(
                        label: '.APK (Binary AXML + ARSC)',
                        color: abid.electricBlue,
                        compact: true,
                      ),
                      StatusBadge(
                        label: '.AAB (Proto Manifest + Resources)',
                        color: abid.tealAccent,
                        compact: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          if (inspector.errorMessage != null) ...[
            const SizedBox(height: 14),
            Card(
              color: cs.errorContainer.withValues(alpha: 0.4),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.error_outline, color: cs.error, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Inspection Error',
                            style: textTheme.titleSmall?.copyWith(
                              color: cs.error,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            inspector.errorMessage!,
                            style: textTheme.bodySmall?.copyWith(
                              color: cs.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          if (last != null) ...[
            const SizedBox(height: 16),
            _LastInspectedSummaryCard(
              metadata: last,
              onOpenDetails: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ApkResultScreen(metadata: last),
                  ),
                );
              },
              onClear: inspector.clearResult,
            ),
          ],

          const SizedBox(height: 16),
          Card(
            color: cs.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Extraction Capabilities', style: textTheme.titleSmall),
                  const SizedBox(height: 8),
                  const _CapabilityLine(
                    text: 'Decodes compiled binary AndroidManifest.xml (AXML) and resources.arsc string resources in APK builds.',
                  ),
                  const SizedBox(height: 6),
                  const _CapabilityLine(
                    text: 'Parses AAPT2 protobuf bundle manifests and resources.pb inside Android App Bundles (.aab).',
                  ),
                  const SizedBox(height: 6),
                  const _CapabilityLine(
                    text: 'Detects matching package names before saving to Catalog to prevent overwriting existing version histories.',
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

class _LastInspectedSummaryCard extends StatelessWidget {
  const _LastInspectedSummaryCard({
    required this.metadata,
    required this.onOpenDetails,
    required this.onClear,
  });

  final ApkMetadata metadata;
  final VoidCallback onOpenDetails;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final abid = context.abidColors;

    return Card(
      child: InkWell(
        onTap: onOpenDetails,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusBadge(
                    label: 'Last Inspected',
                    color: abid.statusAlive,
                    icon: Icons.check_circle_outline,
                    compact: true,
                  ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Clear',
                    onPressed: onClear,
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                metadata.appName.isExtracted
                    ? metadata.appName.value!
                    : metadata.fileName,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 2),
              Text(
                metadata.packageName.displayText(),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontFamily: metadata.packageName.isExtracted
                      ? 'monospace'
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    'Version: ${metadata.versionName.displayText()}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    'Size: ${Formatters.formatBytes(metadata.fileSizeBytes)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    'Permissions: ${metadata.permissions.length}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onOpenDetails,
                  icon: Icon(Icons.open_in_new, size: 16, color: cs.primary),
                  label: const Text('View Full Report & Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CapabilityLine extends StatelessWidget {
  const _CapabilityLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.check_rounded, size: 18, color: cs.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }
}
