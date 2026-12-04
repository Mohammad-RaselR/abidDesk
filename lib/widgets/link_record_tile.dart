import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../core/widgets/status_badge.dart';
import '../models/app_entry.dart';
import '../models/link_record.dart';

/// Displays an individual Primary or Mirror URL record with status & quick actions.
class LinkRecordTile extends StatelessWidget {
  const LinkRecordTile({
    super.key,
    required this.record,
    required this.app,
    required this.isChecking,
    required this.onTap,
    required this.onCheckAgain,
    required this.onEditUrl,
    required this.onCopyUrl,
  });

  final LinkRecord record;
  final AppEntry? app;
  final bool isChecking;
  final VoidCallback onTap;
  final VoidCallback onCheckAgain;
  final VoidCallback onEditUrl;
  final VoidCallback onCopyUrl;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final abid = context.abidColors;
    final textTheme = Theme.of(context).textTheme;

    final statusColor = switch (record.status) {
      LinkStatus.alive => abid.statusAlive,
      LinkStatus.broken => abid.statusBroken,
      LinkStatus.unchecked => abid.statusNeutral,
      LinkStatus.restrictedOrUnknown => abid.statusWarning,
    };

    final statusIcon = switch (record.status) {
      LinkStatus.alive => Icons.check_circle_outline,
      LinkStatus.broken => Icons.broken_image_outlined,
      LinkStatus.unchecked => Icons.help_outline,
      LinkStatus.restrictedOrUnknown => Icons.warning_amber_rounded,
    };

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          app?.appName ?? 'Unknown Application',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${record.urlType.label} URL'
                          '${record.httpStatusCode != null ? ' • HTTP ${record.httpStatusCode}' : ''}'
                          '${record.lastCheckedAt != null ? ' • ${Formatters.formatRelativeTime(record.lastCheckedAt!)}' : ''}',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(
                    label: record.status.label,
                    color: statusColor,
                    icon: statusIcon,
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Text(
                  record.url,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: cs.onSurface,
                  ),
                ),
              ),
              if (record.errorMessage != null &&
                  record.errorMessage!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  record.errorMessage!,
                  style: textTheme.bodySmall?.copyWith(color: statusColor),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: onCopyUrl,
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text('Copy'),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: onEditUrl,
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: const Text('Edit URL'),
                  ),
                  const SizedBox(width: 4),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: isChecking ? null : onCheckAgain,
                    icon: isChecking
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(isChecking ? 'Checking...' : 'Check'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

