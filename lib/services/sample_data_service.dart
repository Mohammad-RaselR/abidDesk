import '../models/app_category.dart';
import '../models/app_entry.dart';
import '../models/changelog_entry.dart';
import '../models/link_record.dart';
import 'storage_service.dart';

/// Seeds clearly marked realistic demo data on first launch only.
abstract final class SampleDataService {
  static Future<void> seedIfFirstLaunch(StorageService storage) async {
    final settings = storage.getSettings();
    if (settings.hasSeededDemoData || storage.getAllApps().isNotEmpty) {
      return;
    }

    final now = DateTime.now().toUtc();

    final apps = <AppEntry>[
      AppEntry(
        id: 'demo-app-1',
        appName: 'NetPulse Inspector',
        packageName: 'site.abidstore.netpulse',
        currentVersionName: '2.4.1',
        versionCode: 241,
        fileSizeMb: 14.8,
        category: AppCategory.tool,
        primaryDownloadUrl: 'https://abidstore.site/downloads/netpulse-v2.4.1.apk',
        backupMirrorUrl: 'https://mirror.abidstore.site/files/netpulse-v2.4.1.apk',
        shortDescription:
            'Lightweight local packet & DNS latency diagnostics tool for Android devices.',
        isPublished: true,
        needsUpdate: false,
        releaseNotes:
            '• Added Wi-Fi 7 channel signal analyzer\n• Reduced memory usage during background ping checks\n• Fixed dark theme contrast in traceroute view',
        createdAt: now.subtract(const Duration(days: 45)),
        updatedAt: now.subtract(const Duration(days: 2)),
        isSample: true,
      ),
      AppEntry(
        id: 'demo-app-2',
        appName: 'DroidClean Pro Mod',
        packageName: 'site.abidstore.droidclean.mod',
        currentVersionName: '5.1.0',
        versionCode: 510,
        fileSizeMb: 22.4,
        category: AppCategory.mod,
        primaryDownloadUrl: 'https://abidstore.site/downloads/droidclean-5.1.0.apk',
        backupMirrorUrl: '',
        shortDescription:
            'Storage cache cleaner and APK leftover scanner with unlocked automation rules.',
        isPublished: true,
        needsUpdate: true,
        releaseNotes:
            '• Updated Android 15 scoped storage cache rules\n• Removed telemetry trackers\n• Added one-tap empty folder sweep',
        createdAt: now.subtract(const Duration(days: 80)),
        updatedAt: now.subtract(const Duration(days: 14)),
        isSample: true,
      ),
      AppEntry(
        id: 'demo-app-3',
        appName: 'TaskMate Bot Runner',
        packageName: 'site.abidstore.taskmate.bot',
        currentVersionName: '1.9.3',
        versionCode: 193,
        fileSizeMb: 9.2,
        category: AppCategory.bot,
        primaryDownloadUrl: 'https://abidstore.site/downloads/taskmate-1.9.3.apk',
        backupMirrorUrl: 'https://cdn.abidstore.site/taskmate-1.9.3.apk',
        shortDescription:
            'Automated local webhook & notification reply helper for personal workflows.',
        isPublished: false,
        needsUpdate: false,
        releaseNotes:
            '• Added regex filter presets\n• Fixed battery optimization prompt on Android 14',
        createdAt: now.subtract(const Duration(days: 30)),
        updatedAt: now.subtract(const Duration(days: 5)),
        isSample: true,
      ),
      AppEntry(
        id: 'demo-app-4',
        appName: 'FileVault Hasher',
        packageName: 'site.abidstore.filevault',
        currentVersionName: '3.0.2',
        versionCode: 302,
        fileSizeMb: 6.5,
        category: AppCategory.utility,
        primaryDownloadUrl: 'https://abidstore.site/downloads/filevault-3.0.2.apk',
        backupMirrorUrl: 'https://backup.abidstore.site/filevault-3.0.2.apk',
        shortDescription:
            'Offline SHA-256, MD5, and APK signature verifier for Android packages.',
        isPublished: true,
        needsUpdate: false,
        releaseNotes:
            '• Added APK v3 signature block detection\n• Improved batch hash comparison speed',
        createdAt: now.subtract(const Duration(days: 60)),
        updatedAt: now.subtract(const Duration(days: 7)),
        isSample: true,
      ),
    ];

    final changelogs = <ChangelogEntry>[
      ChangelogEntry(
        id: 'demo-cl-1b',
        appId: 'demo-app-1',
        previousVersionName: '2.3.0',
        previousVersionCode: 230,
        versionName: '2.4.1',
        versionCode: 241,
        releaseNotes:
            '• Added Wi-Fi 7 channel signal analyzer\n• Reduced memory usage during background ping checks\n• Fixed dark theme contrast in traceroute view',
        releaseDate: now.subtract(const Duration(days: 2)),
        fileSizeMb: 14.8,
        createdAt: now.subtract(const Duration(days: 2)),
        updatedAt: now.subtract(const Duration(days: 2)),
      ),
      ChangelogEntry(
        id: 'demo-cl-1a',
        appId: 'demo-app-1',
        previousVersionName: '2.2.0',
        previousVersionCode: 220,
        versionName: '2.3.0',
        versionCode: 230,
        releaseNotes:
            '• Added DoH (DNS-over-HTTPS) latency benchmark\n• Exported CSV report improvements',
        releaseDate: now.subtract(const Duration(days: 25)),
        fileSizeMb: 14.1,
        createdAt: now.subtract(const Duration(days: 25)),
        updatedAt: now.subtract(const Duration(days: 25)),
      ),
      ChangelogEntry(
        id: 'demo-cl-2a',
        appId: 'demo-app-2',
        previousVersionName: '5.0.0',
        previousVersionCode: 500,
        versionName: '5.1.0',
        versionCode: 510,
        releaseNotes:
            '• Updated Android 15 scoped storage cache rules\n• Removed telemetry trackers\n• Added one-tap empty folder sweep',
        releaseDate: now.subtract(const Duration(days: 14)),
        fileSizeMb: 22.4,
        createdAt: now.subtract(const Duration(days: 14)),
        updatedAt: now.subtract(const Duration(days: 14)),
      ),
      ChangelogEntry(
        id: 'demo-cl-3a',
        appId: 'demo-app-3',
        versionName: '1.9.3',
        versionCode: 193,
        releaseNotes:
            '• Added regex filter presets\n• Fixed battery optimization prompt on Android 14',
        releaseDate: now.subtract(const Duration(days: 5)),
        fileSizeMb: 9.2,
        createdAt: now.subtract(const Duration(days: 5)),
        updatedAt: now.subtract(const Duration(days: 5)),
      ),
      ChangelogEntry(
        id: 'demo-cl-4a',
        appId: 'demo-app-4',
        previousVersionName: '2.9.0',
        previousVersionCode: 290,
        versionName: '3.0.2',
        versionCode: 302,
        releaseNotes:
            '• Added APK v3 signature block detection\n• Improved batch hash comparison speed',
        releaseDate: now.subtract(const Duration(days: 7)),
        fileSizeMb: 6.5,
        createdAt: now.subtract(const Duration(days: 7)),
        updatedAt: now.subtract(const Duration(days: 7)),
      ),
    ];

    for (final app in apps) {
      await storage.saveAppAndSyncLinks(app);
    }
    for (final cl in changelogs) {
      await storage.saveChangelogEntry(cl);
    }
    // Keep all demo links Unchecked initially so Link Checker shows realistic
    // unchecked items ready to test without guessing fake network state.
    for (final app in apps) {
      await storage.saveLinkRecord(
        LinkRecord(
          id: LinkRecord.buildId(app.id, LinkType.primary),
          appId: app.id,
          urlType: LinkType.primary,
          url: app.primaryDownloadUrl,
          status: LinkStatus.unchecked,
        ),
      );
      if (app.hasMirrorUrl) {
        await storage.saveLinkRecord(
          LinkRecord(
            id: LinkRecord.buildId(app.id, LinkType.mirror),
            appId: app.id,
            urlType: LinkType.mirror,
            url: app.backupMirrorUrl,
            status: LinkStatus.unchecked,
          ),
        );
      }
    }

    await storage.saveSettings(
      settings.copyWith(hasSeededDemoData: true),
    );
  }
}

