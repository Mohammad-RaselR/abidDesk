import 'dart:io';

import 'package:abid_desk/core/utils/validators.dart';
import 'package:abid_desk/models/app_category.dart';
import 'package:abid_desk/providers/catalog_provider.dart';
import 'package:abid_desk/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;
  late StorageService storage;
  late CatalogProvider catalog;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('abiddesk_catalog_test_');
    storage = StorageService();
    await storage.init(overrideDirectoryPath: tempDir.path);
    catalog = CatalogProvider(storage);
  });

  tearDown(() async {
    await storage.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('validates package names, URLs, and non-negative sizes', () {
    expect(Validators.validatePackageName('com.example.app'), isNull);
    expect(Validators.validatePackageName('site.abidstore.tool_1'), isNull);
    expect(Validators.validatePackageName('invalidpackage'), isNotNull);
    expect(Validators.validatePackageName('123.bad.pkg'), isNotNull);

    expect(
      Validators.validateHttpUrl('https://abidstore.site/app.apk', required: true),
      isNull,
    );
    expect(
      Validators.validateHttpUrl('ftp://abidstore.site/app.apk', required: true),
      isNotNull,
    );
    expect(Validators.validateFileSizeMb('-1'), isNotNull);
    expect(Validators.validateFileSizeMb('12.5'), isNull);
  });

  test('adds, edits, searches, filters, hides/publishes, updates versions, and deletes cleanly', () async {
    final added = await catalog.addApp(
      appName: 'Wave Player',
      packageName: 'site.abidstore.wave',
      versionName: '1.0.0',
      versionCode: 10,
      fileSizeMb: 12.5,
      category: AppCategory.utility,
      primaryDownloadUrl: 'https://abidstore.site/wave-1.0.0.apk',
      backupMirrorUrl: 'https://mirror.abidstore.site/wave-1.0.0.apk',
      shortDescription: 'Audio utility',
      isPublished: true,
      releaseNotes: '• Initial release',
    );

    final second = await catalog.addApp(
      appName: 'ModBox',
      packageName: 'site.abidstore.modbox',
      versionName: '2.0.0',
      versionCode: 20,
      fileSizeMb: 18.0,
      category: AppCategory.mod,
      primaryDownloadUrl: 'https://abidstore.site/modbox-2.0.0.apk',
      isPublished: false,
    );

    expect(catalog.totalAppsCount, 2);
    expect(catalog.publishedAppsCount, 1);
    expect(catalog.hiddenAppsCount, 1);
    expect(catalog.totalCategoriesCount, 2);

    // Search by package name
    catalog.setSearchQuery('abidstore.wave');
    expect(catalog.filteredApps.length, 1);
    expect(catalog.filteredApps.first.id, added.id);
    catalog.resetFilters();

    // Filter by category
    catalog.toggleCategoryFilter(AppCategory.mod);
    expect(catalog.filteredApps.length, 1);
    expect(catalog.filteredApps.first.id, second.id);
    catalog.resetFilters();

    // Publish / hide toggle
    await catalog.togglePublished(second);
    expect(catalog.publishedAppsCount, 2);
    await catalog.togglePublished(second);
    expect(catalog.hiddenAppsCount, 1);

    // Edit app metadata
    final edited = await catalog.updateApp(
      added.copyWith(appName: 'Wave Player Pro'),
    );
    expect(catalog.getById(added.id)?.appName, 'Wave Player Pro');

    // Update version -> archives previous version without overwriting history
    await catalog.applyVersionUpdate(
      app: edited,
      newVersionName: '1.1.0',
      newVersionCode: 11,
      releaseNotes: '• Added equalizer presets',
      newFileSizeMb: 13.2,
      releaseDate: DateTime.now().toUtc().add(const Duration(seconds: 5)),
    );

    final updated = catalog.getById(added.id)!;
    expect(updated.currentVersionName, '1.1.0');
    expect(updated.versionCode, 11);
    expect(updated.fileSizeMb, 13.2);
    expect(updated.primaryDownloadUrl, 'https://abidstore.site/wave-1.0.0.apk');

    final history = catalog.getChangelogsForApp(added.id);
    expect(history.length, 2);
    expect(history.first.versionName, '1.1.0');
    expect(history.first.previousVersionName, '1.0.0');
    expect(history.first.previousVersionCode, 10);
    expect(history.last.versionName, '1.0.0');

    // Edit historical release notes without destroying version data
    await catalog.editChangelogNotes(
      entry: history.last,
      updatedNotes: '• Initial release (verified)',
    );
    final updatedHistory = catalog.getChangelogsForApp(added.id);
    expect(updatedHistory.last.versionName, '1.0.0');
    expect(updatedHistory.last.releaseNotes, '• Initial release (verified)');

    // Delete app -> cleans up changelog entries and link records
    await catalog.deleteApp(added.id);
    expect(catalog.getById(added.id), isNull);
    expect(storage.getChangelogsForApp(added.id), isEmpty);
    expect(storage.getLinksForApp(added.id), isEmpty);
  });
}

