import 'package:abid_desk/app.dart';
import 'package:abid_desk/core/constants/app_constants.dart';
import 'package:abid_desk/models/apk_metadata.dart';
import 'package:abid_desk/models/app_settings.dart';
import 'package:abid_desk/providers/catalog_provider.dart';
import 'package:abid_desk/screens/apk_inspector/apk_result_screen.dart';
import 'package:abid_desk/services/sample_data_service.dart';
import 'package:abid_desk/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  late StorageService storage;

  setUp(() async {
    storage = StorageService();
    await storage.init(inMemory: true);
    await SampleDataService.seedIfFirstLaunch(storage);
  });

  tearDown(() async {
    await storage.close();
  });

  testWidgets(
    'AbidDesk boots on Catalog, searches, navigates 4 tabs, and persists dark theme',
    (tester) async {
      await tester.pumpWidget(AbidDeskApp(storageService: storage));
      await tester.pumpAndSettle();

      // Opens on Catalog tab with demo records
      expect(find.text(AppConstants.appName), findsOneWidget);
      expect(find.text('NetPulse Inspector'), findsOneWidget);
      expect(find.text('Total Apps'), findsOneWidget);

      // Search immediately filters by package name
      await tester.enterText(
        find.byType(TextField).first,
        'site.abidstore.filevault',
      );
      await tester.pumpAndSettle();
      expect(find.text('FileVault Hasher'), findsOneWidget);
      expect(find.text('NetPulse Inspector'), findsNothing);

      // Reset filters
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(find.text('NetPulse Inspector'), findsOneWidget);

      // Navigate to APK Inspector tab
      await tester.tap(find.text('APK Inspector'));
      await tester.pumpAndSettle();
      expect(find.text('Local Package Analyzer'), findsOneWidget);

      // Navigate to Link Checker tab
      await tester.tap(find.text('Link Checker'));
      await tester.pumpAndSettle();
      expect(find.text('Total URLs'), findsOneWidget);

      // Navigate to Post Studio tab
      await tester.tap(find.text('Post Studio'));
      await tester.pumpAndSettle();
      expect(find.text('Telegram'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('Facebook'), findsOneWidget);

      // Open Settings and switch to Dark theme
      await tester.tap(find.byTooltip('Settings').last);
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(storage.getSettings().themePreference, AppThemePreference.dark);
    },
  );

  testWidgets(
    'Catalog detail opens version update and APK Save to Catalog detects duplicate packages',
    (tester) async {
      await tester.pumpWidget(AbidDeskApp(storageService: storage));
      await tester.pumpAndSettle();

      // Open an app detail screen
      await tester.tap(find.text('NetPulse Inspector'));
      await tester.pumpAndSettle();
      expect(find.text('Management Actions'), findsOneWidget);

      // Scroll down to Changelog History on AppDetailScreen
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Changelog History (2)'), findsOneWidget);

      // Scroll back to top and tap Update Version
      await tester.drag(find.byType(ListView).last, const Offset(0, 600));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Update Version'));
      await tester.pumpAndSettle();

      // Open Version Update screen and verify old version banner
      await tester.tap(find.text('Update Version'));
      await tester.pumpAndSettle();
      expect(find.text('Release Version Update'), findsOneWidget);
      expect(
        find.textContaining('Archiving current version: v2.4.1'),
        findsOneWidget,
      );

      // Return to root and verify ApkResultScreen duplicate detection vs new app
      Navigator.of(tester.element(find.text('Release Version Update'))).pop();
      await tester.pumpAndSettle();

      final duplicateMeta = ApkMetadata(
        fileName: 'netpulse_2.5.0.apk',
        fileExtension: 'apk',
        filePath: null,
        fileSizeBytes: 16 * 1024 * 1024,
        appName: const MetadataField.extracted('NetPulse Inspector'),
        packageName: const MetadataField.extracted('site.abidstore.netpulse'),
        versionName: const MetadataField.extracted('2.5.0'),
        versionCode: const MetadataField.extracted(250),
        minSdk: const MetadataField.extracted(24),
        targetSdk: const MetadataField.extracted(35),
        permissions: const ['android.permission.INTERNET'],
        permissionsStatus: MetadataFieldStatus.extracted,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<CatalogProvider>(
          create: (_) => CatalogProvider(storage),
          child: MaterialApp(
            home: ApkResultScreen(metadata: duplicateMeta),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Application Information'), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(find.text('INTERNET'), findsOneWidget);

      await tester.tap(find.text('Save to Catalog'));
      await tester.pumpAndSettle();
      expect(find.text('Existing Package Detected'), findsOneWidget);
      expect(find.text('Current Version: v2.4.1 (241)'), findsOneWidget);
      expect(find.text('Extracted Version: v2.5.0 (250)'), findsOneWidget);

      // Canceling must preserve existing records untouched
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(
        storage.findAppByPackageName('site.abidstore.netpulse')?.currentVersionName,
        '2.4.1',
      );
    },
  );
}
