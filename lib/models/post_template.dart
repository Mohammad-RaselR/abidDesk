import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';

import '../core/constants/app_constants.dart';

enum PostPlatform {
  telegram,
  whatsapp,
  facebook;

  String get label => switch (this) {
    PostPlatform.telegram => 'Telegram',
    PostPlatform.whatsapp => 'WhatsApp',
    PostPlatform.facebook => 'Facebook',
  };

  IconData get icon => switch (this) {
    PostPlatform.telegram => Icons.send_outlined,
    PostPlatform.whatsapp => Icons.chat_outlined,
    PostPlatform.facebook => Icons.public_outlined,
  };

  static PostPlatform fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final p in PostPlatform.values) {
      if (p.name == normalized || p.label.toLowerCase() == normalized) {
        return p;
      }
    }
    return PostPlatform.telegram;
  }
}

/// Customizable release announcement template stored per social platform.
class PostTemplate {
  const PostTemplate({
    required this.id,
    required this.platform,
    required this.templateText,
    required this.isCustom,
    required this.updatedAt,
  });

  final String id;
  final PostPlatform platform;
  final String templateText;
  final bool isCustom;
  final DateTime updatedAt;

  static PostTemplate defaultFor(PostPlatform platform) {
    final now = DateTime.now().toUtc();
    return PostTemplate(
      id: platform.name,
      platform: platform,
      templateText: defaultTemplateText(platform),
      isCustom: false,
      updatedAt: now,
    );
  }

  static String defaultTemplateText(PostPlatform platform) {
    return switch (platform) {
      PostPlatform.telegram =>
        '🚀 **{app_name} — New Update Available!**\n\n'
            '📦 Version: {version} (Build {version_code})\n'
            '📁 Size: {file_size}\n'
            '📱 Package: `{package_name}`\n'
            '🏷️ Category: {category}\n\n'
            '✨ What\'s New:\n'
            '{changelog}\n\n'
            '⬇️ Download Now:\n'
            '{download_url}\n\n'
            '🔁 Mirror Link:\n'
            '{mirror_url}\n\n'
            '🌐 Visit: {website}',
      PostPlatform.whatsapp =>
        '🚀 *{app_name}* v{version} is now live!\n\n'
            '📦 *Version:* {version}\n'
            '📁 *Size:* {file_size}\n'
            '🏷️ *Category:* {category}\n\n'
            '📝 *About:* {description}\n\n'
            '✨ *Changelog:*\n'
            '{changelog}\n\n'
            '⬇️ *Download:* {download_url}\n'
            '🔁 *Mirror:* {mirror_url}\n'
            '🌐 *More apps:* {website}',
      PostPlatform.facebook =>
        '📢 New Android Release on AbidStore: {app_name} (v{version})!\n\n'
            '📦 Version: {version} ({version_code})\n'
            '📁 File Size: {file_size}\n'
            '📱 Package ID: {package_name}\n'
            '🏷️ Category: {category}\n\n'
            '💡 Highlights:\n'
            '{description}\n\n'
            '✨ What\'s New in This Release:\n'
            '{changelog}\n\n'
            '⬇️ Direct Download:\n'
            '{download_url}\n\n'
            '🔁 Backup Mirror:\n'
            '{mirror_url}\n\n'
            '🌐 Explore more verified builds at {website}',
    };
  }

  PostTemplate copyWith({
    String? id,
    PostPlatform? platform,
    String? templateText,
    bool? isCustom,
    DateTime? updatedAt,
  }) {
    return PostTemplate(
      id: id ?? this.id,
      platform: platform ?? this.platform,
      templateText: templateText ?? this.templateText,
      isCustom: isCustom ?? this.isCustom,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'platform': platform.name,
      'templateText': templateText,
      'isCustom': isCustom,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory PostTemplate.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final templateText = json['templateText'];
    if (id.isEmpty || templateText is! String || templateText.trim().isEmpty) {
      throw const FormatException('Invalid PostTemplate entry in backup');
    }
    final rawUpdated = json['updatedAt'] as String?;
    final updatedAt =
        rawUpdated != null ? DateTime.tryParse(rawUpdated) : DateTime.now().toUtc();
    return PostTemplate(
      id: id,
      platform: PostPlatform.fromKey(json['platform'] as String?),
      templateText: templateText,
      isCustom: json['isCustom'] is bool ? json['isCustom'] as bool : true,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
    );
  }
}

class PostPlatformAdapter extends TypeAdapter<PostPlatform> {
  @override
  final int typeId = AppConstants.postPlatformTypeId;

  @override
  PostPlatform read(BinaryReader reader) {
    final idx = reader.readByte();
    return idx >= 0 && idx < PostPlatform.values.length
        ? PostPlatform.values[idx]
        : PostPlatform.telegram;
  }

  @override
  void write(BinaryWriter writer, PostPlatform obj) =>
      writer.writeByte(obj.index);
}

class PostTemplateAdapter extends TypeAdapter<PostTemplate> {
  @override
  final int typeId = AppConstants.postTemplateTypeId;

  @override
  PostTemplate read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return PostTemplate(
      id: fields[0] as String,
      platform: fields[1] as PostPlatform,
      templateText: fields[2] as String,
      isCustom: (fields[3] as bool?) ?? false,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(fields[4] as int, isUtc: true),
    );
  }

  @override
  void write(BinaryWriter writer, PostTemplate obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.platform)
      ..writeByte(2)
      ..write(obj.templateText)
      ..writeByte(3)
      ..write(obj.isCustom)
      ..writeByte(4)
      ..write(obj.updatedAt.toUtc().millisecondsSinceEpoch);
  }
}

