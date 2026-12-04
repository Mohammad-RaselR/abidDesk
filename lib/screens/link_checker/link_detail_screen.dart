import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/link_record.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/link_checker_provider.dart';

/// Detailed diagnostics and URL editor screen for a single [LinkRecord].
class LinkDetailScreen extends StatelessWidget {
  const LinkDetailScreen({super.key, required this.recordId});

  final String recordId;

  Future<void> _showEditDialog(
    BuildContext context,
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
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
              const SizedBox(height: 8),
              Text(
                'Saving a new URL updates the Catalog app and marks the link Unchecked until verified again.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ],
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
            child: const Text('Save URL'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (newUrl == null || !context.mounted) return;
    await provider.editRecordUrl(record: record, newUrl: newUrl);
    if (context.mounted) {
      context.read<CatalogProvider>().reload();
      AppFeedback.showSuccess(
        context,
        'URL updated and marked Unchecked. Tap Check Again to verify.',
      );
    }
  }

  Future<void> _openInBrowser(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        AppFeedback.showError(context, 'Could not open external browser.');
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.showError(context, 'Error launching URL: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LinkCheckerProvider>();
    final record = provider.getById(recordId);

    if (record == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Link Details')),
        body: const Center(child: Text('Link record no longer exists.')),
      );
    }

    final app = provider.appForRecord(record);
    final abid = context.abidColors;
    final cs = Theme.of(context).colorScheme;
    final isChecking = provider.isCheckingRecord(record.id);

    final statusColor = switch (record.status) {
      LinkStatus.alive => abid.statusAlive,
      LinkStatus.broken => abid.statusBroken,
      LinkStatus.unchecked => abid.statusNeutral,
      LinkStatus.restrictedOrUnknown => abid.statusWarning,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text('${record.urlType.label} Link Diagnostics'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          app?.appName ?? 'Associated App',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      StatusBadge(
                        label: record.status.label,
                        color: statusColor,
                      ),
                    ],
                  ),
                  if (app != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${app.packageName} • v${app.currentVersionName}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 12),
                  _InfoItem(label: 'URL Type', value: record.urlType.label),
                  const SizedBox(height: 10),
                  _InfoItem(
                    label: 'Configured URL',
                    value: record.url,
                    monospace: true,
                  ),
                  if (record.finalUrl != null &&
                      record.finalUrl!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _InfoItem(
                      label: 'Final Redirected URL',
                      value: record.finalUrl!,
                      monospace: true,
                    ),
                  ],
                  const SizedBox(height: 10),
                  _InfoItem(
                    label: 'HTTP Status Code',
                    value: record.httpStatusCode != null
                        ? '${record.httpStatusCode}'
                        : 'Not recorded',
                  ),
                  const SizedBox(height: 10),
                  _InfoItem(
                    label: 'Last Checked',
                    value: record.lastCheckedAt != null
                        ? Formatters.formatDateTime(record.lastCheckedAt!)
                        : 'Never checked',
                  ),
                  if (record.errorMessage != null &&
                      record.errorMessage!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        record.errorMessage!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: isChecking
                    ? null
                    : () async {
                        final res = await provider.checkSingleRecord(record);
                        if (!context.mounted) return;
                        if (res == null && provider.lastBannerError != null) {
                          AppFeedback.showError(
                            context,
                            provider.lastBannerError!,
                          );
                        } else if (res != null) {
                          AppFeedback.showSuccess(
                            context,
                            'Status: ${res.status.label}'
                            '${res.httpStatusCode != null ? ' (HTTP ${res.httpStatusCode})' : ''}',
                          );
                        }
                      },
                icon: isChecking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
                label: Text(isChecking ? 'Checking...' : 'Check Again'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showEditDialog(context, provider, record),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit URL'),
              ),
              OutlinedButton.icon(
                onPressed: () => AppFeedback.copyToClipboard(
                  context,
                  record.url,
                  label: 'Download URL',
                ),
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copy URL'),
              ),
              OutlinedButton.icon(
                onPressed: () => _openInBrowser(context, record.url),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Open in Browser'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  const _InfoItem({
    required this.label,
    required this.value,
    this.monospace = false,
  });

  final String label;
  final String value;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        SelectableText(
          value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontFamily: monospace ? 'monospace' : null,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

