import 'dart:convert';
import 'dart:io';

import 'package:abid_desk/models/app_category.dart';
import 'package:abid_desk/models/app_entry.dart';
import 'package:abid_desk/models/app_settings.dart';
import 'package:abid_desk/models/backup_model.dart';
import 'package:abid_desk/models/post_template.dart';
import 'package:abid_desk/providers/catalog_provider.dart';
import 'package:abid_desk/providers/settings_provider.dart';
import 'package:abid_desk/services/backup_service.dart';
import 'package:abid_desk/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;
  late StorageService storage;
  late BackupService backupService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('abiddesk_backup_test_');
    storage = StorageService();
    await storage.init(overrideDirectoryPath: tempDir.path);
    backupService = BackupService(storage);
  });

  tearDown(() async {
    await storage.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('exports full JSON backup, rejects malformed JSON, merges and replaces safely', () async {
    final catalog = CatalogProvider(storage);
    final settingsProv = SettingsProvider(storage);

    await settingsProv.setThemePreference(AppThemePreference.dark);
    await settingsProv.setWebsiteUrl('https://abidstore.site');

    await catalog.addApp(
      appName: 'App One',
      packageName: 'site.abidstore.one',
      versionName: '1.0.0',
      versionCode: 1,
      fileSizeMb: 10.0,
      category: AppCategory.tool,
      primaryDownloadUrl: 'https://abidstore.site/one.apk',
      isPublished: true,
      releaseNotes: '• Initial build',
    );

    final exportedFile = await backupService.exportToLocalFile(
      overrideDir: tempDir,
    );
    expect(await exportedFile.exists(), isTrue);
    final jsonText = await exportedFile.readAsString();
    final decoded = jsonDecode(jsonText) as Map<String, dynamic>;
    expect(decoded['appName'], 'AbidDesk');
    expect(decoded['backupFormatVersion'], 1);
    expect((decoded['apps'] as List).length, 1);

    // Reject malformed JSON & bad schema without touching local storage
    expect(
      () => backupService.parseAndPreviewBackup('{not-valid-json'),
      throwsFormatException,
    );
    expect(
      () => backupService.parseAndPreviewBackup(
        jsonEncode({...decoded, 'appName': 'WrongApp'}),
      ),
      throwsFormatException,
    );
    expect(
      () => backupService.parseAndPreviewBackup(
        jsonEncode({...decoded, 'backupFormatVersion': 999}),
      ),
      throwsFormatException,
    );

    // Add a second local app before testing merge + conflict detection
    await catalog.addApp(
      appName: 'App Two Local',
      packageName: 'site.abidstore.two',
      versionName: '2.0.0',
      fileSizeMb: 5.0,
      category: AppCategory.bot,
      primaryDownloadUrl: 'https://abidstore.site/two.apk',
      isPublished: true,
    );

    // Modify App One in incoming JSON backup and add App Three
    final modifiedBackupMap = Map<String, dynamic>.from(decoded);
    final oneJson = Map<String, dynamic>.from(
      (decoded['apps'] as List).first as Map<String, dynamic>,
    );
    oneJson['appName'] = 'App One Updated From Backup';
    final threeApp = AppEntry(
      id: 'app-three-id',
      appName: 'App Three',
      packageName: 'site.abidstore.three',
      currentVersionName: '3.0.0',
      fileSizeMb: 7.0,
      category: AppCategory.game,
      primaryDownloadUrl: 'https://abidstore.site/three.apk',
      isPublished: true,
      needsUpdate: false,
      createdAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
    );
    modifiedBackupMap['apps'] = [oneJson, threeApp.toJson()];

    final preview = backupService.parseAndPreviewBackup(
      jsonEncode(modifiedBackupMap),
    );
    expect(preview.hasConflicts, isTrue);
    expect(preview.conflictingApps.length, 1);

    // Merge skipping existing conflict
    final skipRes = await backupService.applyImport(
      preview: preview,
      mode: BackupImportMode.merge,
      conflictResolution: MergeConflictResolution.skipExisting,
    );
    expect(skipRes.importedApps, 1);
    expect(skipRes.skippedApps, 1);
    expect(storage.getAllApps().length, 3);
    expect(
      storage.findAppByPackageName('site.abidstore.one')?.appName,
      'App One',
    );

    // Merge overwriting conflict
    final overwriteRes = await backupService.applyImport(
      preview: preview,
      mode: BackupImportMode.merge,
      conflictResolution: MergeConflictResolution.overwriteExisting,
    );
    expect(overwriteRes.importedApps, 2);
    expect(
      storage.findAppByPackageName('site.abidstore.one')?.appName,
      'App One Updated From Backup',
    );

    // Replace mode restores exact exported snapshot (1 app)
    final replacePreview = backupService.parseAndPreviewBackup(jsonText);
    await backupService.applyImport(
      preview: replacePreview,
      mode: BackupImportMode.replace,
    );
    expect(storage.getAllApps().length, 1);
    expect(storage.findAppByPackageName('site.abidstore.one')?.appName, 'App One');

    // Simulate app restart and verify theme & settings persisted
    await storage.close();
    final restartedStorage = StorageService();
    await restartedStorage.init(overrideDirectoryPath: tempDir.path);
    expect(
      restartedStorage.getSettings().themePreference,
      AppThemePreference.dark,
    );
    expect(
      restartedStorage.getPostTemplate(PostPlatform.telegram).platform,
      PostPlatform.telegram,
    );
    await restartedStorage.close();
  });
}

