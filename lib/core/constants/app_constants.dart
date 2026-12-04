/// Application-wide constants for AbidDesk.
abstract final class AppConstants {
  static const String appName = 'AbidDesk';
  static const String appTagline = 'Offline Store Console';
  static const String appVersion = '1.0.0';
  static const int appBuildNumber = 1;
  static const String defaultWebsite = 'https://abidstore.site';
  static const String websiteHost = 'abidstore.site';

  static const int storageSchemaVersion = 1;
  static const int backupFormatVersion = 1;

  // Hive box names
  static const String appsBox = 'apps';
  static const String changelogBox = 'changelog_entries';
  static const String linkRecordsBox = 'link_records';
  static const String postTemplatesBox = 'post_templates';
  static const String settingsBox = 'app_settings';

  // Hive type IDs (stable across releases)
  static const int appCategoryTypeId = 1;
  static const int appEntryTypeId = 2;
  static const int changelogEntryTypeId = 3;
  static const int linkTypeTypeId = 4;
  static const int linkStatusTypeId = 5;
  static const int linkRecordTypeId = 6;
  static const int postPlatformTypeId = 7;
  static const int postTemplateTypeId = 8;
  static const int themePreferenceTypeId = 9;
  static const int appSettingsTypeId = 10;

  // Settings constraints
  static const int minLinkTimeoutSeconds = 3;
  static const int maxLinkTimeoutSeconds = 45;
  static const int minLinkConcurrency = 1;
  static const int maxLinkConcurrency = 10;

  // Default templates placeholders
  static const List<String> supportedPlaceholders = <String>[
    '{app_name}',
    '{version}',
    '{version_code}',
    '{file_size}',
    '{package_name}',
    '{category}',
    '{description}',
    '{changelog}',
    '{download_url}',
    '{mirror_url}',
    '{website}',
  ];
}

