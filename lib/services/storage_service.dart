import 'dart:typed_data';

import 'package:hive_ce_flutter/hive_flutter.dart';

import '../core/constants/app_constants.dart';
import '../models/app_category.dart';
import '../models/app_entry.dart';
import '../models/app_settings.dart';
import '../models/changelog_entry.dart';
import '../models/link_record.dart';
import '../models/post_template.dart';

/// Offline-first local persistence layer backed by Hive CE boxes.
class StorageService {
  static const String _settingsKey = 'current';

  late Box<AppEntry> _appsBox;
  late Box<ChangelogEntry> _changelogBox;
  late Box<LinkRecord> _linkRecordsBox;
  late Box<PostTemplate> _postTemplatesBox;
  late Box<AppSettings> _settingsBox;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  /// Initializes Hive storage. Pass [overrideDirectoryPath] or [inMemory] in tests.
  Future<void> init({
    String? overrideDirectoryPath,
    bool inMemory = false,
  }) async {
    if (_initialized) return;

    if (inMemory) {
      Hive.init(overrideDirectoryPath ?? '.');
    } else if (overrideDirectoryPath != null) {
      Hive.init(overrideDirectoryPath);
    } else {
      await Hive.initFlutter('abiddesk_data');
    }

    _registerAdapters();

    final memBytes = inMemory ? Uint8List(0) : null;
    _appsBox = await Hive.openBox<AppEntry>(
      AppConstants.appsBox,
      bytes: memBytes,
    );
    _changelogBox = await Hive.openBox<ChangelogEntry>(
      AppConstants.changelogBox,
      bytes: memBytes,
    );
    _linkRecordsBox = await Hive.openBox<LinkRecord>(
      AppConstants.linkRecordsBox,
      bytes: memBytes,
    );
    _postTemplatesBox = await Hive.openBox<PostTemplate>(
      AppConstants.postTemplatesBox,
      bytes: memBytes,
    );
    _settingsBox = await Hive.openBox<AppSettings>(
      AppConstants.settingsBox,
      bytes: memBytes,
    );

    await _ensureDefaultsAndMigrate();
    _initialized = true;
  }

  void _registerAdapters() {
    _registerIfAbsent(AppCategoryAdapter());
    _registerIfAbsent(AppEntryAdapter());
    _registerIfAbsent(ChangelogEntryAdapter());
    _registerIfAbsent(LinkTypeAdapter());
    _registerIfAbsent(LinkStatusAdapter());
    _registerIfAbsent(LinkRecordAdapter());
    _registerIfAbsent(PostPlatformAdapter());
    _registerIfAbsent(PostTemplateAdapter());
    _registerIfAbsent(AppThemePreferenceAdapter());
    _registerIfAbsent(AppSettingsAdapter());
  }

  void _registerIfAbsent<T>(TypeAdapter<T> adapter) {
    if (!Hive.isAdapterRegistered(adapter.typeId)) {
      Hive.registerAdapter<T>(adapter);
    }
  }

  Future<void> _ensureDefaultsAndMigrate() async {
    var settings = _settingsBox.get(_settingsKey);
    if (settings == null) {
      settings = const AppSettings();
      await _settingsBox.put(_settingsKey, settings);
    } else if (settings.schemaVersion < AppConstants.storageSchemaVersion) {
      // Future schema migration hook.
      settings = settings.copyWith(
        schemaVersion: AppConstants.storageSchemaVersion,
      );
      await _settingsBox.put(_settingsKey, settings);
    }

    for (final platform in PostPlatform.values) {
      if (!_postTemplatesBox.containsKey(platform.name)) {
        await _postTemplatesBox.put(
          platform.name,
          PostTemplate.defaultFor(platform),
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------

  AppSettings getSettings() {
    return _settingsBox.get(_settingsKey) ?? const AppSettings();
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _settingsBox.put(_settingsKey, settings);
  }

  // ---------------------------------------------------------------------------
  // Apps & Relationships
  // ---------------------------------------------------------------------------

  List<AppEntry> getAllApps() {
    final list = _appsBox.values.toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  AppEntry? getAppById(String id) => _appsBox.get(id);

  AppEntry? findAppByPackageName(String packageName) {
    final target = packageName.trim().toLowerCase();
    for (final app in _appsBox.values) {
      if (app.packageName.trim().toLowerCase() == target) {
        return app;
      }
    }
    return null;
  }

  /// Saves an [AppEntry], synchronizes its Primary/Mirror [LinkRecord]s,
  /// and optionally creates an initial [ChangelogEntry].
  Future<void> saveAppAndSyncLinks(
    AppEntry app, {
    ChangelogEntry? changelogEntry,
  }) async {
    await _appsBox.put(app.id, app);

    if (changelogEntry != null) {
      await _changelogBox.put(changelogEntry.id, changelogEntry);
    }

    await _syncLinkRecordsForApp(app);
  }

  /// Archives a version update without overwriting existing changelog history.
  Future<void> applyVersionUpdate({
    required AppEntry updatedApp,
    required ChangelogEntry newChangelogEntry,
  }) async {
    await _appsBox.put(updatedApp.id, updatedApp);
    await _changelogBox.put(newChangelogEntry.id, newChangelogEntry);
    await _syncLinkRecordsForApp(updatedApp);
  }

  Future<void> _syncLinkRecordsForApp(AppEntry app) async {
    final primaryId = LinkRecord.buildId(app.id, LinkType.primary);
    final existingPrimary = _linkRecordsBox.get(primaryId);
    if (existingPrimary == null ||
        existingPrimary.url.trim() != app.primaryDownloadUrl.trim()) {
      await _linkRecordsBox.put(
        primaryId,
        LinkRecord(
          id: primaryId,
          appId: app.id,
          urlType: LinkType.primary,
          url: app.primaryDownloadUrl.trim(),
          status: LinkStatus.unchecked,
        ),
      );
    }

    final mirrorId = LinkRecord.buildId(app.id, LinkType.mirror);
    final mirrorUrl = app.backupMirrorUrl.trim();
    if (mirrorUrl.isEmpty) {
      await _linkRecordsBox.delete(mirrorId);
    } else {
      final existingMirror = _linkRecordsBox.get(mirrorId);
      if (existingMirror == null || existingMirror.url.trim() != mirrorUrl) {
        await _linkRecordsBox.put(
          mirrorId,
          LinkRecord(
            id: mirrorId,
            appId: app.id,
            urlType: LinkType.mirror,
            url: mirrorUrl,
            status: LinkStatus.unchecked,
          ),
        );
      }
    }
  }

  /// Safely deletes an app along with its changelog history and link records.
  Future<void> deleteAppAndRelated(String appId) async {
    await _appsBox.delete(appId);

    final changelogKeys = _changelogBox.values
        .where((c) => c.appId == appId)
        .map((c) => c.id)
        .toList();
    if (changelogKeys.isNotEmpty) {
      await _changelogBox.deleteAll(changelogKeys);
    }

    final linkKeys = _linkRecordsBox.values
        .where((l) => l.appId == appId)
        .map((l) => l.id)
        .toList();
    if (linkKeys.isNotEmpty) {
      await _linkRecordsBox.deleteAll(linkKeys);
    }
  }

  /// Removes only records marked as `isSample == true` along with related data.
  Future<int> removeSampleData() async {
    final sampleIds = _appsBox.values
        .where((a) => a.isSample)
        .map((a) => a.id)
        .toList();
    for (final id in sampleIds) {
      await deleteAppAndRelated(id);
    }
    final settings = getSettings();
    if (!settings.hasSeededDemoData) {
      await saveSettings(settings.copyWith(hasSeededDemoData: true));
    }
    return sampleIds.length;
  }

  // ---------------------------------------------------------------------------
  // Changelog Entries
  // ---------------------------------------------------------------------------

  List<ChangelogEntry> getAllChangelogEntries() {
    final list = _changelogBox.values.toList();
    list.sort((a, b) => b.releaseDate.compareTo(a.releaseDate));
    return list;
  }

  List<ChangelogEntry> getChangelogsForApp(String appId) {
    final list = _changelogBox.values
        .where((entry) => entry.appId == appId)
        .toList();
    list.sort((a, b) {
      final byRelease = b.releaseDate.compareTo(a.releaseDate);
      if (byRelease != 0) return byRelease;
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  Future<void> saveChangelogEntry(ChangelogEntry entry) async {
    await _changelogBox.put(entry.id, entry);
  }

  // ---------------------------------------------------------------------------
  // Link Records
  // ---------------------------------------------------------------------------

  List<LinkRecord> getAllLinkRecords() {
    return _linkRecordsBox.values.toList();
  }

  List<LinkRecord> getLinksForApp(String appId) {
    return _linkRecordsBox.values
        .where((record) => record.appId == appId)
        .toList();
  }

  Future<void> saveLinkRecord(LinkRecord record) async {
    await _linkRecordsBox.put(record.id, record);
  }

  Future<void> saveLinkRecords(Iterable<LinkRecord> records) async {
    final map = <String, LinkRecord>{
      for (final record in records) record.id: record,
    };
    await _linkRecordsBox.putAll(map);
  }

  /// Updates a link URL from the Link Checker and resets status to Unchecked.
  Future<void> updateLinkUrlAndSyncApp({
    required LinkRecord record,
    required String newUrl,
  }) async {
    final cleanedUrl = newUrl.trim();
    final updatedRecord = LinkRecord(
      id: record.id,
      appId: record.appId,
      urlType: record.urlType,
      url: cleanedUrl,
      status: LinkStatus.unchecked,
    );
    await _linkRecordsBox.put(updatedRecord.id, updatedRecord);

    final app = _appsBox.get(record.appId);
    if (app != null) {
      final now = DateTime.now().toUtc();
      final updatedApp = record.urlType == LinkType.primary
          ? app.copyWith(primaryDownloadUrl: cleanedUrl, updatedAt: now)
          : app.copyWith(backupMirrorUrl: cleanedUrl, updatedAt: now);
      await _appsBox.put(updatedApp.id, updatedApp);
    }
  }

  // ---------------------------------------------------------------------------
  // Post Templates
  // ---------------------------------------------------------------------------

  List<PostTemplate> getAllPostTemplates() {
    final list = _postTemplatesBox.values.toList();
    list.sort((a, b) => a.platform.index.compareTo(b.platform.index));
    return list;
  }

  PostTemplate getPostTemplate(PostPlatform platform) {
    return _postTemplatesBox.get(platform.name) ??
        PostTemplate.defaultFor(platform);
  }

  Future<void> savePostTemplate(PostTemplate template) async {
    await _postTemplatesBox.put(template.id, template);
  }

  Future<void> resetPostTemplate(PostPlatform platform) async {
    await _postTemplatesBox.put(
      platform.name,
      PostTemplate.defaultFor(platform),
    );
  }

  // ---------------------------------------------------------------------------
  // Bulk Backup Replace / Clear with Rollback Guard
  // ---------------------------------------------------------------------------

  /// Replaces all local records atomically; rolls back on error.
  Future<void> replaceAllData({
    required List<AppEntry> apps,
    required List<ChangelogEntry> changelogEntries,
    required List<LinkRecord> linkRecords,
    required List<PostTemplate> postTemplates,
    required AppSettings settings,
  }) async {
    final prevApps = Map<dynamic, AppEntry>.from(_appsBox.toMap());
    final prevChangelog =
        Map<dynamic, ChangelogEntry>.from(_changelogBox.toMap());
    final prevLinks = Map<dynamic, LinkRecord>.from(_linkRecordsBox.toMap());
    final prevTemplates =
        Map<dynamic, PostTemplate>.from(_postTemplatesBox.toMap());
    final prevSettings = Map<dynamic, AppSettings>.from(_settingsBox.toMap());

    try {
      await _appsBox.clear();
      await _changelogBox.clear();
      await _linkRecordsBox.clear();
      await _postTemplatesBox.clear();
      await _settingsBox.clear();

      await _appsBox.putAll({for (final a in apps) a.id: a});
      await _changelogBox.putAll({for (final c in changelogEntries) c.id: c});
      await _linkRecordsBox.putAll({for (final l in linkRecords) l.id: l});
      await _postTemplatesBox.putAll({for (final t in postTemplates) t.id: t});
      for (final platform in PostPlatform.values) {
        if (!_postTemplatesBox.containsKey(platform.name)) {
          await _postTemplatesBox.put(
            platform.name,
            PostTemplate.defaultFor(platform),
          );
        }
      }
      await _settingsBox.put(
        _settingsKey,
        settings.copyWith(hasSeededDemoData: true),
      );
    } catch (e) {
      // Roll back to pre-import snapshot so failed import never corrupts state.
      await _appsBox.clear();
      await _changelogBox.clear();
      await _linkRecordsBox.clear();
      await _postTemplatesBox.clear();
      await _settingsBox.clear();

      await _appsBox.putAll(prevApps);
      await _changelogBox.putAll(prevChangelog);
      await _linkRecordsBox.putAll(prevLinks);
      await _postTemplatesBox.putAll(prevTemplates);
      await _settingsBox.putAll(prevSettings);
      rethrow;
    }
  }

  /// Clears all user data while preserving default templates and schema state.
  Future<void> clearAllLocalData() async {
    await _appsBox.clear();
    await _changelogBox.clear();
    await _linkRecordsBox.clear();
    await _postTemplatesBox.clear();
    await _settingsBox.clear();

    await _settingsBox.put(
      _settingsKey,
      const AppSettings(hasSeededDemoData: true),
    );
    await _ensureDefaultsAndMigrate();
  }

  /// Closes Hive boxes cleanly (primarily for tests).
  Future<void> close() async {
    if (!_initialized) return;
    await Hive.close();
    _initialized = false;
  }
}

