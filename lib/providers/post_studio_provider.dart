import 'package:flutter/foundation.dart';

import '../models/app_entry.dart';
import '../models/changelog_entry.dart';
import '../models/post_template.dart';
import '../services/post_generator_service.dart';
import '../services/storage_service.dart';

/// State manager for Post Studio app selection, template editing, and generation.
class PostStudioProvider extends ChangeNotifier {
  PostStudioProvider(this._storage, this._generator) {
    _selectedPlatform = _storage.getSettings().defaultPostPlatform;
    reload();
  }

  final StorageService _storage;
  final PostGeneratorService _generator;

  List<AppEntry> _apps = [];
  Map<PostPlatform, PostTemplate> _templates = {};
  String? _selectedAppId;
  late PostPlatform _selectedPlatform;

  List<AppEntry> get apps => List.unmodifiable(_apps);
  PostPlatform get selectedPlatform => _selectedPlatform;
  String? get selectedAppId => _selectedAppId;

  AppEntry? get selectedApp {
    if (_apps.isEmpty) return null;
    if (_selectedAppId != null) {
      for (final a in _apps) {
        if (a.id == _selectedAppId) return a;
      }
    }
    return _apps.first;
  }

  PostTemplate templateFor(PostPlatform platform) =>
      _templates[platform] ?? PostTemplate.defaultFor(platform);

  PostTemplate get currentTemplate => templateFor(_selectedPlatform);

  ChangelogEntry? get latestChangelogForSelected {
    final app = selectedApp;
    if (app == null) return null;
    final list = _storage.getChangelogsForApp(app.id);
    return list.isNotEmpty ? list.first : null;
  }

  String get generatedPost {
    final app = selectedApp;
    if (app == null) return '';
    final website = _storage.getSettings().websiteUrl;
    return _generator.generatePost(
      app: app,
      templateText: currentTemplate.templateText,
      websiteUrl: website,
      latestChangelog: latestChangelogForSelected,
    );
  }

  TemplateValidationResult validateTemplate(String text) =>
      _generator.validateTemplate(text);

  void reload() {
    _apps = _storage.getAllApps();
    _templates = {
      for (final t in _storage.getAllPostTemplates()) t.platform: t,
    };
    if (_selectedAppId != null &&
        !_apps.any((a) => a.id == _selectedAppId)) {
      _selectedAppId = _apps.isNotEmpty ? _apps.first.id : null;
    } else if (_selectedAppId == null && _apps.isNotEmpty) {
      _selectedAppId = _apps.first.id;
    }
    notifyListeners();
  }

  void selectApp(AppEntry app) {
    _selectedAppId = app.id;
    notifyListeners();
  }

  void selectPlatform(PostPlatform platform) {
    _selectedPlatform = platform;
    notifyListeners();
  }

  Future<void> saveTemplate({
    required PostPlatform platform,
    required String templateText,
  }) async {
    final template = PostTemplate(
      id: platform.name,
      platform: platform,
      templateText: templateText,
      isCustom: templateText != PostTemplate.defaultTemplateText(platform),
      updatedAt: DateTime.now().toUtc(),
    );
    await _storage.savePostTemplate(template);
    reload();
  }

  Future<void> restoreDefaultTemplate(PostPlatform platform) async {
    await _storage.resetPostTemplate(platform);
    reload();
  }
}

