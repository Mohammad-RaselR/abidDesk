import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/validators.dart';
import 'app_category.dart';
import 'post_template.dart';

enum AppThemePreference {
  system,
  light,
  dark;

  String get label => switch (this) {
    AppThemePreference.system => 'System default',
    AppThemePreference.light => 'Light',
    AppThemePreference.dark => 'Dark',
  };

  ThemeMode get themeMode => switch (this) {
    AppThemePreference.system => ThemeMode.system,
    AppThemePreference.light => ThemeMode.light,
    AppThemePreference.dark => ThemeMode.dark,
  };

  static AppThemePreference fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final v in AppThemePreference.values) {
      if (v.name == normalized) return v;
    }
    return AppThemePreference.system;
  }
}

/// Locally persisted configuration and preferences for AbidDesk.
class AppSettings {
  const AppSettings({
    this.themePreference = AppThemePreference.system,
    this.websiteUrl = AppConstants.defaultWebsite,
    this.defaultPostPlatform = PostPlatform.telegram,
    this.defaultAppCategory = AppCategory.tool,
    this.linkCheckTimeoutSeconds = 10,
    this.linkCheckConcurrency = 4,
    this.languageCode = 'en',
    this.developerName = 'Abid',
    this.developerNote = 'Maintainer of abidstore.site',
    this.schemaVersion = AppConstants.storageSchemaVersion,
    this.hasSeededDemoData = false,
  });

  final AppThemePreference themePreference;
  final String websiteUrl;
  final PostPlatform defaultPostPlatform;
  final AppCategory defaultAppCategory;
  final int linkCheckTimeoutSeconds;
  final int linkCheckConcurrency;
  final String languageCode;
  final String developerName;
  final String developerNote;
  final int schemaVersion;
  final bool hasSeededDemoData;

  AppSettings copyWith({
    AppThemePreference? themePreference,
    String? websiteUrl,
    PostPlatform? defaultPostPlatform,
    AppCategory? defaultAppCategory,
    int? linkCheckTimeoutSeconds,
    int? linkCheckConcurrency,
    String? languageCode,
    String? developerName,
    String? developerNote,
    int? schemaVersion,
    bool? hasSeededDemoData,
  }) {
    return AppSettings(
      themePreference: themePreference ?? this.themePreference,
      websiteUrl: websiteUrl ?? this.websiteUrl,
      defaultPostPlatform: defaultPostPlatform ?? this.defaultPostPlatform,
      defaultAppCategory: defaultAppCategory ?? this.defaultAppCategory,
      linkCheckTimeoutSeconds:
          linkCheckTimeoutSeconds ?? this.linkCheckTimeoutSeconds,
      linkCheckConcurrency: linkCheckConcurrency ?? this.linkCheckConcurrency,
      languageCode: languageCode ?? this.languageCode,
      developerName: developerName ?? this.developerName,
      developerNote: developerNote ?? this.developerNote,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      hasSeededDemoData: hasSeededDemoData ?? this.hasSeededDemoData,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'themePreference': themePreference.name,
      'websiteUrl': websiteUrl,
      'defaultPostPlatform': defaultPostPlatform.name,
      'defaultAppCategory': defaultAppCategory.name,
      'linkCheckTimeoutSeconds': linkCheckTimeoutSeconds,
      'linkCheckConcurrency': linkCheckConcurrency,
      'languageCode': languageCode,
      'developerName': developerName,
      'developerNote': developerNote,
      'schemaVersion': schemaVersion,
      'hasSeededDemoData': hasSeededDemoData,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawWebsite = (json['websiteUrl'] as String? ?? AppConstants.defaultWebsite).trim();
    final website = Validators.normalizeWebsiteUrl(rawWebsite);

    final rawTimeout = json['linkCheckTimeoutSeconds'];
    final timeout = rawTimeout is int
        ? rawTimeout.clamp(
            AppConstants.minLinkTimeoutSeconds,
            AppConstants.maxLinkTimeoutSeconds,
          )
        : 10;

    final rawConcurrency = json['linkCheckConcurrency'];
    final concurrency = rawConcurrency is int
        ? rawConcurrency.clamp(
            AppConstants.minLinkConcurrency,
            AppConstants.maxLinkConcurrency,
          )
        : 4;

    return AppSettings(
      themePreference:
          AppThemePreference.fromKey(json['themePreference'] as String?),
      websiteUrl: website,
      defaultPostPlatform:
          PostPlatform.fromKey(json['defaultPostPlatform'] as String?),
      defaultAppCategory:
          AppCategory.fromKey(json['defaultAppCategory'] as String?),
      linkCheckTimeoutSeconds: timeout,
      linkCheckConcurrency: concurrency,
      languageCode: (json['languageCode'] as String? ?? 'en').trim().isEmpty
          ? 'en'
          : (json['languageCode'] as String).trim(),
      developerName: (json['developerName'] as String? ?? 'Abid').trim(),
      developerNote:
          (json['developerNote'] as String? ?? 'Maintainer of abidstore.site')
              .trim(),
      schemaVersion: json['schemaVersion'] is int
          ? json['schemaVersion'] as int
          : AppConstants.storageSchemaVersion,
      hasSeededDemoData: json['hasSeededDemoData'] is bool
          ? json['hasSeededDemoData'] as bool
          : true,
    );
  }
}

class AppThemePreferenceAdapter extends TypeAdapter<AppThemePreference> {
  @override
  final int typeId = AppConstants.themePreferenceTypeId;

  @override
  AppThemePreference read(BinaryReader reader) {
    final idx = reader.readByte();
    return idx >= 0 && idx < AppThemePreference.values.length
        ? AppThemePreference.values[idx]
        : AppThemePreference.system;
  }

  @override
  void write(BinaryWriter writer, AppThemePreference obj) =>
      writer.writeByte(obj.index);
}

class AppSettingsAdapter extends TypeAdapter<AppSettings> {
  @override
  final int typeId = AppConstants.appSettingsTypeId;

  @override
  AppSettings read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return AppSettings(
      themePreference:
          (fields[0] as AppThemePreference?) ?? AppThemePreference.system,
      websiteUrl: (fields[1] as String?) ?? AppConstants.defaultWebsite,
      defaultPostPlatform:
          (fields[2] as PostPlatform?) ?? PostPlatform.telegram,
      defaultAppCategory: (fields[3] as AppCategory?) ?? AppCategory.tool,
      linkCheckTimeoutSeconds: (fields[4] as int?) ?? 10,
      linkCheckConcurrency: (fields[5] as int?) ?? 4,
      languageCode: (fields[6] as String?) ?? 'en',
      developerName: (fields[7] as String?) ?? 'Abid',
      developerNote:
          (fields[8] as String?) ?? 'Maintainer of abidstore.site',
      schemaVersion:
          (fields[9] as int?) ?? AppConstants.storageSchemaVersion,
      hasSeededDemoData: (fields[10] as bool?) ?? false,
    );
  }

  @override
  void write(BinaryWriter writer, AppSettings obj) {
    writer
      ..writeByte(11)
      ..writeByte(0)
      ..write(obj.themePreference)
      ..writeByte(1)
      ..write(obj.websiteUrl)
      ..writeByte(2)
      ..write(obj.defaultPostPlatform)
      ..writeByte(3)
      ..write(obj.defaultAppCategory)
      ..writeByte(4)
      ..write(obj.linkCheckTimeoutSeconds)
      ..writeByte(5)
      ..write(obj.linkCheckConcurrency)
      ..writeByte(6)
      ..write(obj.languageCode)
      ..writeByte(7)
      ..write(obj.developerName)
      ..writeByte(8)
      ..write(obj.developerNote)
      ..writeByte(9)
      ..write(obj.schemaVersion)
      ..writeByte(10)
      ..write(obj.hasSeededDemoData);
  }
}

