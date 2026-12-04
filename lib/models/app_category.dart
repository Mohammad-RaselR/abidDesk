import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';

import '../core/constants/app_constants.dart';

/// Supported application categories for abidstore.site catalog entries.
enum AppCategory {
  mod,
  tool,
  bot,
  game,
  utility,
  other;

  String get label => switch (this) {
    AppCategory.mod => 'Mod',
    AppCategory.tool => 'Tool',
    AppCategory.bot => 'Bot',
    AppCategory.game => 'Game',
    AppCategory.utility => 'Utility',
    AppCategory.other => 'Other',
  };

  IconData get icon => switch (this) {
    AppCategory.mod => Icons.auto_fix_high_outlined,
    AppCategory.tool => Icons.build_outlined,
    AppCategory.bot => Icons.smart_toy_outlined,
    AppCategory.game => Icons.sports_esports_outlined,
    AppCategory.utility => Icons.handyman_outlined,
    AppCategory.other => Icons.apps_outlined,
  };

  static AppCategory fromKey(String? raw) {
    if (raw == null) return AppCategory.other;
    final normalized = raw.trim().toLowerCase();
    for (final value in AppCategory.values) {
      if (value.name == normalized || value.label.toLowerCase() == normalized) {
        return value;
      }
    }
    return AppCategory.other;
  }
}

class AppCategoryAdapter extends TypeAdapter<AppCategory> {
  @override
  final int typeId = AppConstants.appCategoryTypeId;

  @override
  AppCategory read(BinaryReader reader) {
    final index = reader.readByte();
    if (index >= 0 && index < AppCategory.values.length) {
      return AppCategory.values[index];
    }
    return AppCategory.other;
  }

  @override
  void write(BinaryWriter writer, AppCategory obj) {
    writer.writeByte(obj.index);
  }
}

