import '../core/constants/app_constants.dart';
import 'app_entry.dart';
import 'app_settings.dart';
import 'changelog_entry.dart';
import 'link_record.dart';
import 'post_template.dart';

/// Full JSON backup schema for AbidDesk offline export and import.
class BackupModel {
  const BackupModel({
    required this.backupFormatVersion,
    required this.appName,
    required this.exportedAt,
    required this.apps,
    required this.changelogEntries,
    required this.linkRecords,
    required this.postTemplates,
    required this.settings,
  });

  final int backupFormatVersion;
  final String appName;
  final DateTime exportedAt;
  final List<AppEntry> apps;
  final List<ChangelogEntry> changelogEntries;
  final List<LinkRecord> linkRecords;
  final List<PostTemplate> postTemplates;
  final AppSettings settings;

  Map<String, dynamic> toJson() {
    return {
      'backupFormatVersion': backupFormatVersion,
      'appName': appName,
      'exportedAt': exportedAt.toUtc().toIso8601String(),
      'settings': settings.toJson(),
      'preferences': {
        'themePreference': settings.themePreference.name,
        'languageCode': settings.languageCode,
      },
      'apps': apps.map((e) => e.toJson()).toList(),
      'changelogEntries': changelogEntries.map((e) => e.toJson()).toList(),
      'linkRecords': linkRecords.map((e) => e.toJson()).toList(),
      'postTemplates': postTemplates.map((e) => e.toJson()).toList(),
    };
  }

  factory BackupModel.fromJson(Map<String, dynamic> json) {
    final formatVersion = json['backupFormatVersion'];
    if (formatVersion is! int || formatVersion <= 0) {
      throw const FormatException(
        'Missing or invalid "backupFormatVersion" in backup file.',
      );
    }
    if (formatVersion > AppConstants.backupFormatVersion) {
      throw FormatException(
        'Unsupported backup format version $formatVersion (max supported: ${AppConstants.backupFormatVersion}).',
      );
    }

    final appName = json['appName'];
    if (appName is! String || appName.trim() != AppConstants.appName) {
      throw FormatException(
        'Unrecognized backup source appName "$appName". Expected "${AppConstants.appName}".',
      );
    }

    final rawExported = json['exportedAt'];
    if (rawExported is! String) {
      throw const FormatException('Missing "exportedAt" timestamp in backup.');
    }
    final exportedAt = DateTime.tryParse(rawExported);
    if (exportedAt == null) {
      throw const FormatException('Invalid "exportedAt" timestamp in backup.');
    }

    final rawApps = json['apps'];
    final rawChangelog = json['changelogEntries'];
    final rawLinks = json['linkRecords'];
    final rawTemplates = json['postTemplates'];
    final rawSettings = json['settings'];

    if (rawApps is! List ||
        rawChangelog is! List ||
        rawLinks is! List ||
        rawTemplates is! List ||
        rawSettings is! Map<String, dynamic>) {
      throw const FormatException(
        'Backup file is missing required collections (apps, changelogEntries, linkRecords, postTemplates, settings).',
      );
    }

    final apps = <AppEntry>[];
    final seenIds = <String>{};
    final seenPackages = <String>{};
    for (final item in rawApps) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid app entry object in backup.');
      }
      final app = AppEntry.fromJson(item);
      if (!seenIds.add(app.id)) {
        throw FormatException('Backup contains duplicate app ID "${app.id}".');
      }
      if (!seenPackages.add(app.packageName.toLowerCase())) {
        throw FormatException(
          'Backup contains duplicate package name "${app.packageName}".',
        );
      }
      apps.add(app);
    }

    final changelogs = <ChangelogEntry>[];
    for (final item in rawChangelog) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid changelog entry in backup.');
      }
      changelogs.add(ChangelogEntry.fromJson(item));
    }

    final links = <LinkRecord>[];
    for (final item in rawLinks) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid link record in backup.');
      }
      links.add(LinkRecord.fromJson(item));
    }

    final templates = <PostTemplate>[];
    for (final item in rawTemplates) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid post template in backup.');
      }
      templates.add(PostTemplate.fromJson(item));
    }

    final settings = AppSettings.fromJson(rawSettings);

    return BackupModel(
      backupFormatVersion: formatVersion,
      appName: appName,
      exportedAt: exportedAt,
      apps: apps,
      changelogEntries: changelogs,
      linkRecords: links,
      postTemplates: templates,
      settings: settings,
    );
  }
}

enum BackupImportMode { replace, merge }

enum MergeConflictResolution { skipExisting, overwriteExisting }

/// Summary and conflict inspection produced before applying a backup import.
class BackupImportPreview {
  const BackupImportPreview({
    required this.backup,
    required this.duplicateIds,
    required this.duplicatePackages,
    required this.conflictingApps,
  });

  final BackupModel backup;
  final List<String> duplicateIds;
  final List<String> duplicatePackages;
  final List<AppEntry> conflictingApps;

  bool get hasConflicts => conflictingApps.isNotEmpty;
}

