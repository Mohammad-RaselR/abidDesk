import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/formatters.dart';
import '../models/app_entry.dart';
import '../models/backup_model.dart';
import '../models/changelog_entry.dart';
import '../models/link_record.dart';
import '../models/post_template.dart';
import 'storage_service.dart';

/// Offline JSON backup export, validation, conflict inspection, and restore.
class BackupService {
  BackupService(this._storage);

  final StorageService _storage;

  BackupModel buildBackupSnapshot() {
    return BackupModel(
      backupFormatVersion: AppConstants.backupFormatVersion,
      appName: AppConstants.appName,
      exportedAt: DateTime.now().toUtc(),
      apps: _storage.getAllApps(),
      changelogEntries: _storage.getAllChangelogEntries(),
      linkRecords: _storage.getAllLinkRecords(),
      postTemplates: _storage.getAllPostTemplates(),
      settings: _storage.getSettings(),
    );
  }

  String encodeBackupJson(BackupModel backup) {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(backup.toJson());
  }

  /// Writes a complete JSON backup into the app's local backups directory.
  Future<File> exportToLocalFile({Directory? overrideDir}) async {
    final backup = buildBackupSnapshot();
    final jsonString = encodeBackupJson(backup);

    final baseDir = overrideDir ?? await getApplicationDocumentsDirectory();
    final backupDir = Directory('${baseDir.path}/backups');
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }

    final stamp = Formatters.formatFileTimestamp(DateTime.now());
    final file = File('${backupDir.path}/abiddesk_backup_$stamp.json');
    await file.writeAsString(jsonString, flush: true);
    return file;
  }

  /// Parses and validates a JSON backup string without mutating local storage.
  BackupImportPreview parseAndPreviewBackup(String jsonContent) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonContent);
    } on FormatException catch (e) {
      throw FormatException('Malformed JSON syntax: ${e.message}');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Backup root must be a valid JSON object.',
      );
    }

    final backup = BackupModel.fromJson(decoded);
    final existingApps = _storage.getAllApps();
    final existingIds = {for (final a in existingApps) a.id};
    final existingPackages = {
      for (final a in existingApps) a.packageName.trim().toLowerCase(),
    };

    final duplicateIds = <String>[];
    final duplicatePackages = <String>[];
    final conflictingApps = <AppEntry>[];

    for (final incoming in backup.apps) {
      final hasIdConflict = existingIds.contains(incoming.id);
      final hasPkgConflict = existingPackages.contains(
        incoming.packageName.trim().toLowerCase(),
      );
      if (hasIdConflict) duplicateIds.add(incoming.id);
      if (hasPkgConflict) duplicatePackages.add(incoming.packageName);
      if (hasIdConflict || hasPkgConflict) {
        conflictingApps.add(incoming);
      }
    }

    return BackupImportPreview(
      backup: backup,
      duplicateIds: duplicateIds,
      duplicatePackages: duplicatePackages,
      conflictingApps: conflictingApps,
    );
  }

  /// Applies a validated [BackupImportPreview] using [mode] and conflict policy.
  Future<BackupApplyResult> applyImport({
    required BackupImportPreview preview,
    required BackupImportMode mode,
    MergeConflictResolution conflictResolution =
        MergeConflictResolution.skipExisting,
  }) async {
    final backup = preview.backup;

    if (mode == BackupImportMode.replace) {
      await _storage.replaceAllData(
        apps: backup.apps,
        changelogEntries: backup.changelogEntries,
        linkRecords: backup.linkRecords,
        postTemplates: backup.postTemplates,
        settings: backup.settings,
      );
      return BackupApplyResult(
        importedApps: backup.apps.length,
        skippedApps: 0,
      );
    }

    // Merge mode: prepare merged state in memory first so failures never
    // leave partially modified boxes.
    final existingApps = _storage.getAllApps();
    final existingChangelogs = _storage.getAllChangelogEntries();
    final existingLinks = _storage.getAllLinkRecords();
    final existingTemplates = _storage.getAllPostTemplates();
    final existingSettings = _storage.getSettings();

    final appsById = <String, AppEntry>{
      for (final a in existingApps) a.id: a,
    };
    final pkgToId = <String, String>{
      for (final a in existingApps) a.packageName.trim().toLowerCase(): a.id,
    };
    final changelogsById = <String, ChangelogEntry>{
      for (final c in existingChangelogs) c.id: c,
    };
    final linksById = <String, LinkRecord>{
      for (final l in existingLinks) l.id: l,
    };
    final templatesById = <String, PostTemplate>{
      for (final t in existingTemplates) t.id: t,
    };

    var importedCount = 0;
    var skippedCount = 0;

    // Maps incoming app IDs -> final stored app IDs (matters if package conflict overwrites).
    final appIdRemap = <String, String>{};
    final acceptedIncomingIds = <String>{};

    for (final incoming in backup.apps) {
      final pkgKey = incoming.packageName.trim().toLowerCase();
      final existingIdByPkg = pkgToId[pkgKey];
      final existingById = appsById[incoming.id];

      final hasConflict = existingById != null || existingIdByPkg != null;
      if (hasConflict &&
          conflictResolution == MergeConflictResolution.skipExisting) {
        skippedCount++;
        continue;
      }

      if (hasConflict &&
          conflictResolution == MergeConflictResolution.overwriteExisting) {
        final targetId = existingById?.id ?? existingIdByPkg!;
        appIdRemap[incoming.id] = targetId;
        acceptedIncomingIds.add(incoming.id);

        // Remove stale links belonging to replaced app before importing new ones.
        linksById.removeWhere((_, l) => l.appId == targetId);
        appsById[targetId] = incoming.copyWith(id: targetId);
        pkgToId[pkgKey] = targetId;
        importedCount++;
      } else {
        appIdRemap[incoming.id] = incoming.id;
        acceptedIncomingIds.add(incoming.id);
        appsById[incoming.id] = incoming;
        pkgToId[pkgKey] = incoming.id;
        importedCount++;
      }
    }

    for (final cl in backup.changelogEntries) {
      if (!acceptedIncomingIds.contains(cl.appId)) continue;
      final targetAppId = appIdRemap[cl.appId] ?? cl.appId;
      changelogsById[cl.id] = cl.copyWith(appId: targetAppId);
    }

    for (final link in backup.linkRecords) {
      if (!acceptedIncomingIds.contains(link.appId)) continue;
      final targetAppId = appIdRemap[link.appId] ?? link.appId;
      final newLinkId = LinkRecord.buildId(targetAppId, link.urlType);
      linksById[newLinkId] = link.copyWith(
        id: newLinkId,
        appId: targetAppId,
      );
    }

    for (final tpl in backup.postTemplates) {
      if (tpl.isCustom || !templatesById.containsKey(tpl.id)) {
        templatesById[tpl.id] = tpl;
      }
    }

    await _storage.replaceAllData(
      apps: appsById.values.toList(),
      changelogEntries: changelogsById.values.toList(),
      linkRecords: linksById.values.toList(),
      postTemplates: templatesById.values.toList(),
      settings: existingSettings,
    );

    return BackupApplyResult(
      importedApps: importedCount,
      skippedApps: skippedCount,
    );
  }

  Future<void> clearAllLocalData() => _storage.clearAllLocalData();
}

class BackupApplyResult {
  const BackupApplyResult({
    required this.importedApps,
    required this.skippedApps,
  });

  final int importedApps;
  final int skippedApps;
}
