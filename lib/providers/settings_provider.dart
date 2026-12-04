import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/validators.dart';
import '../models/app_category.dart';
import '../models/app_settings.dart';
import '../models/post_template.dart';
import '../services/storage_service.dart';

/// Manages locally persisted AbidDesk settings and theme state.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._storage) : _settings = _storage.getSettings();

  final StorageService _storage;
  AppSettings _settings;

  AppSettings get settings => _settings;

  void reloadFromStorage() {
    _settings = _storage.getSettings();
    notifyListeners();
  }

  Future<void> setThemePreference(AppThemePreference preference) async {
    _settings = _settings.copyWith(themePreference: preference);
    await _storage.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> setWebsiteUrl(String rawUrl) async {
    final normalized = Validators.normalizeWebsiteUrl(rawUrl);
    _settings = _settings.copyWith(websiteUrl: normalized);
    await _storage.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> setDefaultPostPlatform(PostPlatform platform) async {
    _settings = _settings.copyWith(defaultPostPlatform: platform);
    await _storage.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> setDefaultAppCategory(AppCategory category) async {
    _settings = _settings.copyWith(defaultAppCategory: category);
    await _storage.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> setLinkCheckTimeout(int seconds) async {
    final clamped = seconds.clamp(
      AppConstants.minLinkTimeoutSeconds,
      AppConstants.maxLinkTimeoutSeconds,
    );
    _settings = _settings.copyWith(linkCheckTimeoutSeconds: clamped);
    await _storage.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> setLinkCheckConcurrency(int concurrency) async {
    final clamped = concurrency.clamp(
      AppConstants.minLinkConcurrency,
      AppConstants.maxLinkConcurrency,
    );
    _settings = _settings.copyWith(linkCheckConcurrency: clamped);
    await _storage.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> updateDeveloperInfo({
    required String name,
    required String note,
  }) async {
    _settings = _settings.copyWith(
      developerName: name.trim().isEmpty ? 'Abid' : name.trim(),
      developerNote: note.trim().isEmpty
          ? 'Maintainer of abidstore.site'
          : note.trim(),
    );
    await _storage.saveSettings(_settings);
    notifyListeners();
  }
}

