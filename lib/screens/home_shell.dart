import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_entry.dart';
import '../providers/post_studio_provider.dart';
import '../services/backup_service.dart';
import 'apk_inspector/apk_inspector_screen.dart';
import 'catalog/catalog_screen.dart';
import 'link_checker/link_checker_screen.dart';
import 'post_studio/post_studio_screen.dart';
import 'settings/settings_screen.dart';

/// Four-tab Material 3 navigation shell preserving screen state across tabs.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.backupService});

  final BackupService backupService;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(backupService: widget.backupService),
      ),
    );
  }

  void _openPostStudioForApp(AppEntry app) {
    context.read<PostStudioProvider>().selectApp(app);
    setState(() => _currentIndex = 3);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          CatalogScreen(
            onOpenSettings: _openSettings,
            onGeneratePost: _openPostStudioForApp,
          ),
          ApkInspectorScreen(onOpenSettings: _openSettings),
          LinkCheckerScreen(onOpenSettings: _openSettings),
          PostStudioScreen(onOpenSettings: _openSettings),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: cs.outlineVariant, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.apps_outlined),
              selectedIcon: Icon(Icons.apps_rounded),
              label: 'Catalog',
            ),
            NavigationDestination(
              icon: Icon(Icons.manage_search_outlined),
              selectedIcon: Icon(Icons.manage_search_rounded),
              label: 'APK Inspector',
            ),
            NavigationDestination(
              icon: Icon(Icons.link_outlined),
              selectedIcon: Icon(Icons.link_rounded),
              label: 'Link Checker',
            ),
            NavigationDestination(
              icon: Icon(Icons.campaign_outlined),
              selectedIcon: Icon(Icons.campaign_rounded),
              label: 'Post Studio',
            ),
          ],
        ),
      ),
    );
  }
}

