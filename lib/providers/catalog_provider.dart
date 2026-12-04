import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/app_category.dart';
import '../models/app_entry.dart';
import '../models/changelog_entry.dart';
import '../services/storage_service.dart';

enum AppStatusFilter {
  published,
  hidden,
  needsUpdate;

  String get label => switch (this) {
    AppStatusFilter.published => 'Published',
    AppStatusFilter.hidden => 'Hidden',
    AppStatusFilter.needsUpdate => 'Needs Update',
  };
}

/// Manages local app catalog state, search, filtering, and version history.
class CatalogProvider extends ChangeNotifier {
  CatalogProvider(this._storage) {
    reload();
  }

  final StorageService _storage;
  final Uuid _uuid = const Uuid();

  List<AppEntry> _apps = [];
  String _searchQuery = '';
  final Set<AppCategory> _selectedCategories = {};
  final Set<AppStatusFilter> _selectedStatusFilters = {};

  /// Optional callback invoked when catalog data changes so LinkChecker /
  /// PostStudio can keep derived views in sync.
  VoidCallback? onCatalogChanged;

  List<AppEntry> get allApps => List.unmodifiable(_apps);
  String get searchQuery => _searchQuery;
  Set<AppCategory> get selectedCategories =>
      Set.unmodifiable(_selectedCategories);
  Set<AppStatusFilter> get selectedStatusFilters =>
      Set.unmodifiable(_selectedStatusFilters);

  bool get hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _selectedCategories.isNotEmpty ||
      _selectedStatusFilters.isNotEmpty;

  bool get hasSampleData => _apps.any((a) => a.isSample);

  // Dashboard metrics calculated strictly from actual local records.
  int get totalAppsCount => _apps.length;
  int get publishedAppsCount => _apps.where((a) => a.isPublished).length;
  int get hiddenAppsCount => _apps.where((a) => !a.isPublished).length;
  int get needsUpdateCount => _apps.where((a) => a.needsUpdate).length;
  int get totalCategoriesCount => _apps.map((a) => a.category).toSet().length;

  List<AppEntry> get filteredApps {
    final query = _searchQuery.trim().toLowerCase();
    return _apps.where((app) {
      if (_selectedCategories.isNotEmpty &&
          !_selectedCategories.contains(app.category)) {
        return false;
      }

      if (_selectedStatusFilters.isNotEmpty) {
        final matchesStatus = _selectedStatusFilters.any((filter) {
          return switch (filter) {
            AppStatusFilter.published => app.isPublished,
            AppStatusFilter.hidden => !app.isPublished,
            AppStatusFilter.needsUpdate => app.needsUpdate,
          };
        });
        if (!matchesStatus) return false;
      }

      if (query.isNotEmpty) {
        final haystack = [
          app.appName,
          app.packageName,
          app.currentVersionName,
          app.category.label,
        ].join(' ').toLowerCase();
        if (!haystack.contains(query)) return false;
      }

      return true;
    }).toList();
  }

  void reload() {
    _apps = _storage.getAllApps();
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void toggleCategoryFilter(AppCategory category) {
    if (_selectedCategories.contains(category)) {
      _selectedCategories.remove(category);
    } else {
      _selectedCategories.add(category);
    }
    notifyListeners();
  }

  void toggleStatusFilter(AppStatusFilter filter) {
    if (_selectedStatusFilters.contains(filter)) {
      _selectedStatusFilters.remove(filter);
    } else {
      _selectedStatusFilters.add(filter);
    }
    notifyListeners();
  }

  void resetFilters() {
    _searchQuery = '';
    _selectedCategories.clear();
    _selectedStatusFilters.clear();
    notifyListeners();
  }

  AppEntry? getById(String id) {
    for (final app in _apps) {
      if (app.id == id) return app;
    }
    return _storage.getAppById(id);
  }

  AppEntry? findByPackageName(String packageName, {String? excludeAppId}) {
    final target = packageName.trim().toLowerCase();
    for (final app in _apps) {
      if (app.id != excludeAppId &&
          app.packageName.trim().toLowerCase() == target) {
        return app;
      }
    }
    return null;
  }

  List<ChangelogEntry> getChangelogsForApp(String appId) =>
      _storage.getChangelogsForApp(appId);

  Future<AppEntry> addApp({
    required String appName,
    required String packageName,
    required String versionName,
    int? versionCode,
    required double fileSizeMb,
    required AppCategory category,
    required String primaryDownloadUrl,
    String backupMirrorUrl = '',
    String shortDescription = '',
    String? appIconPath,
    required bool isPublished,
    bool needsUpdate = false,
    String releaseNotes = '',
  }) async {
    final now = DateTime.now().toUtc();
    final appId = _uuid.v4();
    final cleanedNotes = releaseNotes.trim();
    final app = AppEntry(
      id: appId,
      appName: appName.trim(),
      packageName: packageName.trim(),
      currentVersionName: versionName.trim(),
      versionCode: versionCode,
      fileSizeMb: fileSizeMb,
      category: category,
      primaryDownloadUrl: primaryDownloadUrl.trim(),
      backupMirrorUrl: backupMirrorUrl.trim(),
      shortDescription: shortDescription.trim(),
      appIconPath: appIconPath,
      isPublished: isPublished,
      needsUpdate: needsUpdate,
      releaseNotes: cleanedNotes,
      createdAt: now,
      updatedAt: now,
      isSample: false,
    );

    ChangelogEntry? initialChangelog;
    if (cleanedNotes.isNotEmpty) {
      initialChangelog = ChangelogEntry(
        id: _uuid.v4(),
        appId: appId,
        versionName: app.currentVersionName,
        versionCode: app.versionCode,
        releaseNotes: cleanedNotes,
        releaseDate: now,
        fileSizeMb: app.fileSizeMb > 0 ? app.fileSizeMb : null,
        createdAt: now,
        updatedAt: now,
      );
    }

    await _storage.saveAppAndSyncLinks(app, changelogEntry: initialChangelog);
    reload();
    onCatalogChanged?.call();
    return app;
  }

  Future<AppEntry> updateApp(AppEntry updated) async {
    final stamped = updated.copyWith(
      updatedAt: DateTime.now().toUtc(),
      isSample: false,
    );
    await _storage.saveAppAndSyncLinks(stamped);
    reload();
    onCatalogChanged?.call();
    return stamped;
  }

  Future<void> togglePublished(AppEntry app) async {
    final current = getById(app.id) ?? app;
    await updateApp(current.copyWith(isPublished: !current.isPublished));
  }

  Future<void> toggleNeedsUpdate(AppEntry app) async {
    final current = getById(app.id) ?? app;
    await updateApp(current.copyWith(needsUpdate: !current.needsUpdate));
  }

  /// Archives previous version into changelog history and updates current version.
  Future<AppEntry> applyVersionUpdate({
    required AppEntry app,
    required String newVersionName,
    int? newVersionCode,
    required String releaseNotes,
    double? newFileSizeMb,
    String? newPrimaryUrl,
    String? newMirrorUrl,
    DateTime? releaseDate,
    bool clearNeedsUpdateFlag = true,
  }) async {
    final now = DateTime.now().toUtc();
    final effectiveReleaseDate = (releaseDate ?? now).toUtc();
    final cleanedNotes = releaseNotes.trim();
    final existingHistory = _storage.getChangelogsForApp(app.id);

    // If the app had no archived entry for its prior version yet, archive a
    // baseline record for the previous version so nothing is ever lost.
    if (existingHistory.isEmpty) {
      final baseline = ChangelogEntry(
        id: _uuid.v4(),
        appId: app.id,
        versionName: app.currentVersionName,
        versionCode: app.versionCode,
        releaseNotes: app.releaseNotes.trim().isNotEmpty
            ? app.releaseNotes.trim()
            : 'Initial archived release prior to v${newVersionName.trim()}.',
        releaseDate: app.updatedAt,
        fileSizeMb: app.fileSizeMb > 0 ? app.fileSizeMb : null,
        createdAt: app.createdAt,
        updatedAt: app.updatedAt,
      );
      await _storage.saveChangelogEntry(baseline);
    }

    final newEntry = ChangelogEntry(
      id: _uuid.v4(),
      appId: app.id,
      previousVersionName: app.currentVersionName,
      previousVersionCode: app.versionCode,
      versionName: newVersionName.trim(),
      versionCode: newVersionCode,
      releaseNotes: cleanedNotes,
      releaseDate: effectiveReleaseDate,
      fileSizeMb: newFileSizeMb ?? (app.fileSizeMb > 0 ? app.fileSizeMb : null),
      createdAt: now,
      updatedAt: now,
    );

    final updatedApp = app.copyWith(
      currentVersionName: newVersionName.trim(),
      versionCode: newVersionCode,
      clearVersionCode: newVersionCode == null,
      fileSizeMb: newFileSizeMb ?? app.fileSizeMb,
      primaryDownloadUrl: newPrimaryUrl != null && newPrimaryUrl.trim().isNotEmpty
          ? newPrimaryUrl.trim()
          : app.primaryDownloadUrl,
      backupMirrorUrl:
          newMirrorUrl != null ? newMirrorUrl.trim() : app.backupMirrorUrl,
      releaseNotes: cleanedNotes,
      needsUpdate: clearNeedsUpdateFlag ? false : app.needsUpdate,
      updatedAt: now,
      isSample: false,
    );

    await _storage.applyVersionUpdate(
      updatedApp: updatedApp,
      newChangelogEntry: newEntry,
    );
    reload();
    onCatalogChanged?.call();
    return updatedApp;
  }

  /// Updates release notes on an existing changelog entry without destroying
  /// version numbers, dates, or sibling history entries.
  Future<void> editChangelogNotes({
    required ChangelogEntry entry,
    required String updatedNotes,
  }) async {
    final cleaned = updatedNotes.trim();
    final now = DateTime.now().toUtc();
    final updatedEntry = entry.copyWith(
      releaseNotes: cleaned,
      updatedAt: now,
    );
    await _storage.saveChangelogEntry(updatedEntry);

    final history = _storage.getChangelogsForApp(entry.appId);
    if (history.isNotEmpty && history.first.id == entry.id) {
      final app = _storage.getAppById(entry.appId);
      if (app != null) {
        await _storage.saveAppAndSyncLinks(
          app.copyWith(releaseNotes: cleaned, updatedAt: now),
        );
      }
    }

    reload();
    onCatalogChanged?.call();
  }

  Future<void> deleteApp(String appId) async {
    await _storage.deleteAppAndRelated(appId);
    reload();
    onCatalogChanged?.call();
  }

  Future<int> removeSampleData() async {
    final count = await _storage.removeSampleData();
    reload();
    onCatalogChanged?.call();
    return count;
  }
}

