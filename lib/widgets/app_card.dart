import 'dart:io';

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../core/widgets/status_badge.dart';
import '../models/app_entry.dart';

/// Card representing an Android application entry in the Catalog list.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.app,
    required this.onTap,
  });

  final AppEntry app;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final abid = context.abidColors;
    final textTheme = Theme.of(context).textTheme;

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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _AppIconAvatar(app: app),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                app.appName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium,
                              ),
                            ),
                            if (app.isSample) ...[
                              const SizedBox(width: 6),
                              StatusBadge(
                                label: 'Demo',
                                color: abid.electricBlue,
                                compact: true,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          app.packageName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            _MetaItem(
                              icon: Icons.tag,
                              label: app.versionCode != null
                                  ? 'v${app.currentVersionName} (${app.versionCode})'
                                  : 'v${app.currentVersionName}',
                            ),
                            _MetaItem(
                              icon: Icons.sd_storage_outlined,
                              label: Formatters.formatSizeMb(app.fileSizeMb),
                            ),
                            _MetaItem(
                              icon: app.category.icon,
                              label: app.category.label,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  StatusBadge(
                    label: app.isPublished ? 'Published' : 'Hidden',
                    color: app.isPublished
                        ? abid.statusAlive
                        : abid.statusNeutral,
                    icon: app.isPublished
                        ? Icons.public_outlined
                        : Icons.visibility_off_outlined,
                    compact: true,
                  ),
                  if (app.needsUpdate)
                    StatusBadge(
                      label: 'Needs Update',
                      color: abid.statusWarning,
                      icon: Icons.update_outlined,
                      compact: true,
                    ),
                  if (app.hasMirrorUrl)
                    StatusBadge(
                      label: 'Mirror Ready',
                      color: abid.tealAccent,
                      icon: Icons.link_outlined,
                      compact: true,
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

class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: cs.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _AppIconAvatar extends StatelessWidget {
  const _AppIconAvatar({required this.app});

  final AppEntry app;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final path = app.appIconPath;
    if (path != null && path.isNotEmpty) {
      final file = File(path);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.file(
            file,
            width: 44,
            height: 44,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _fallback(cs),
          ),
        );
      }
    }
    return _fallback(cs);
  }

  Widget _fallback(ColorScheme cs) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Icon(
        app.category.icon,
        color: cs.onPrimaryContainer,
        size: 22,
      ),
    );
  }
}

