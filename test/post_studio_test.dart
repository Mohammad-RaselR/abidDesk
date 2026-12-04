import 'dart:io';

import 'package:abid_desk/models/app_category.dart';
import 'package:abid_desk/models/app_entry.dart';
import 'package:abid_desk/models/changelog_entry.dart';
import 'package:abid_desk/models/post_template.dart';
import 'package:abid_desk/providers/post_studio_provider.dart';
import 'package:abid_desk/services/post_generator_service.dart';
import 'package:abid_desk/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;
  late StorageService storage;
  late PostGeneratorService generator;
  late PostStudioProvider studio;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('abiddesk_post_test_');
    storage = StorageService();
    await storage.init(overrideDirectoryPath: tempDir.path);
    generator = PostGeneratorService();
    studio = PostStudioProvider(storage, generator);
  });

  tearDown(() async {
    await storage.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('generates Telegram, WhatsApp, and Facebook posts and handles missing mirror gracefully', () async {
    final now = DateTime.now().toUtc();
    final app = AppEntry(
      id: 'app-1',
      appName: 'QuickScan',
      packageName: 'site.abidstore.quickscan',
      currentVersionName: '3.2.0',
      versionCode: 320,
      fileSizeMb: 18.5,
      category: AppCategory.tool,
      primaryDownloadUrl: 'https://abidstore.site/quickscan-3.2.0.apk',
      backupMirrorUrl: '',
      shortDescription: 'Fast document scanner.',
      isPublished: true,
      needsUpdate: false,
      releaseNotes: '• Improved edge detection',
      createdAt: now,
      updatedAt: now,
    );
    await storage.saveAppAndSyncLinks(
      app,
      changelogEntry: ChangelogEntry(
        id: 'cl-1',
        appId: 'app-1',
        versionName: '3.2.0',
        versionCode: 320,
        releaseNotes: '• Improved edge detection',
        releaseDate: now,
        createdAt: now,
        updatedAt: now,
      ),
    );

    studio.reload();
    studio.selectApp(app);

    for (final platform in PostPlatform.values) {
      studio.selectPlatform(platform);
      final post = studio.generatedPost;
      expect(post, contains('QuickScan'));
      expect(post, contains('3.2.0'));
      expect(post, contains('https://abidstore.site/quickscan-3.2.0.apk'));
      expect(post, contains('https://abidstore.site'));
      expect(post, contains('• Improved edge detection'));
      expect(post, isNot(contains('{mirror_url}')));
      expect(post, isNot(contains('Mirror')));
    }
  });

  test('validates placeholders, persists custom templates, and restores defaults', () async {
    expect(
      generator.validateTemplate('Release {app_name} v{version}').isValid,
      isTrue,
    );
    expect(
      generator.validateTemplate('Bad {unknown_tag}').isValid,
      isFalse,
    );
    expect(
      generator.validateTemplate('Broken {app_name').isValid,
      isFalse,
    );

    await studio.saveTemplate(
      platform: PostPlatform.telegram,
      templateText: 'Custom {app_name} -> {download_url}',
    );
    expect(
      studio.templateFor(PostPlatform.telegram).isCustom,
      isTrue,
    );
    expect(
      storage.getPostTemplate(PostPlatform.telegram).templateText,
      'Custom {app_name} -> {download_url}',
    );

    await studio.restoreDefaultTemplate(PostPlatform.telegram);
    expect(studio.templateFor(PostPlatform.telegram).isCustom, isFalse);
    expect(
      studio.templateFor(PostPlatform.telegram).templateText,
      PostTemplate.defaultTemplateText(PostPlatform.telegram),
    );
  });
}

