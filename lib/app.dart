import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'providers/apk_inspector_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/link_checker_provider.dart';
import 'providers/post_studio_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/home_shell.dart';
import 'services/apk_parser_service.dart';
import 'services/backup_service.dart';
import 'services/link_checker_service.dart';
import 'services/post_generator_service.dart';
import 'services/storage_service.dart';

/// Root AbidDesk application widget wiring providers and persistent Material 3 theme.
class AbidDeskApp extends StatefulWidget {
  const AbidDeskApp({
    super.key,
    required this.storageService,
    this.linkCheckerService,
    this.apkParserService,
  });

  final StorageService storageService;
  final LinkCheckerService? linkCheckerService;
  final ApkParserService? apkParserService;

  @override
  State<AbidDeskApp> createState() => _AbidDeskAppState();
}

class _AbidDeskAppState extends State<AbidDeskApp> {
  late final BackupService _backupService;
  late final SettingsProvider _settingsProvider;
  late final CatalogProvider _catalogProvider;
  late final ApkInspectorProvider _apkInspectorProvider;
  late final LinkCheckerProvider _linkCheckerProvider;
  late final PostStudioProvider _postStudioProvider;

  @override
  void initState() {
    super.initState();
    _backupService = BackupService(widget.storageService);
    final linkService = widget.linkCheckerService ?? LinkCheckerService();
    final parserService = widget.apkParserService ?? ApkParserService();
    final postGenerator = PostGeneratorService();

    _settingsProvider = SettingsProvider(widget.storageService);
    _catalogProvider = CatalogProvider(widget.storageService);
    _apkInspectorProvider = ApkInspectorProvider(parserService);
    _linkCheckerProvider = LinkCheckerProvider(
      widget.storageService,
      linkService,
    );
    _postStudioProvider = PostStudioProvider(
      widget.storageService,
      postGenerator,
    );

    _catalogProvider.onCatalogChanged = () {
      _linkCheckerProvider.reload();
      _postStudioProvider.reload();
    };
  }

  @override
  void dispose() {
    _settingsProvider.dispose();
    _catalogProvider.dispose();
    _apkInspectorProvider.dispose();
    _linkCheckerProvider.dispose();
    _postStudioProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(
          value: _settingsProvider,
        ),
        ChangeNotifierProvider<CatalogProvider>.value(
          value: _catalogProvider,
        ),
        ChangeNotifierProvider<ApkInspectorProvider>.value(
          value: _apkInspectorProvider,
        ),
        ChangeNotifierProvider<LinkCheckerProvider>.value(
          value: _linkCheckerProvider,
        ),
        ChangeNotifierProvider<PostStudioProvider>.value(
          value: _postStudioProvider,
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settingsProv, _) {
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: settingsProv.settings.themePreference.themeMode,
            home: HomeShell(backupService: _backupService),
          );
        },
      ),
    );
  }
}

