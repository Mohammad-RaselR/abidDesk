import 'package:hive_ce/hive.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/validators.dart';
import 'app_category.dart';

/// Represents an Android application entry managed for abidstore.site.
class AppEntry {
  const AppEntry({
    required this.id,
    required this.appName,
    required this.packageName,
    required this.currentVersionName,
    this.versionCode,
    required this.fileSizeMb,
    required this.category,
    required this.primaryDownloadUrl,
    this.backupMirrorUrl = '',
    this.shortDescription = '',
    this.appIconPath,
    required this.isPublished,
    required this.needsUpdate,
    this.releaseNotes = '',
    required this.createdAt,
    required this.updatedAt,
    this.isSample = false,
  });

  final String id;
  final String appName;
  final String packageName;
  final String currentVersionName;
  final int? versionCode;
  final double fileSizeMb;
  final AppCategory category;
  final String primaryDownloadUrl;
  final String backupMirrorUrl;
  final String shortDescription;
  final String? appIconPath;
  final bool isPublished;
  final bool needsUpdate;
  final String releaseNotes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isSample;

  bool get hasMirrorUrl => backupMirrorUrl.trim().isNotEmpty;

  AppEntry copyWith({
    String? id,
    String? appName,
    String? packageName,
    String? currentVersionName,
    int? versionCode,
    bool clearVersionCode = false,
    double? fileSizeMb,
    AppCategory? category,
    String? primaryDownloadUrl,
    String? backupMirrorUrl,
    String? shortDescription,
    String? appIconPath,
    bool clearAppIconPath = false,
    bool? isPublished,
    bool? needsUpdate,
    String? releaseNotes,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isSample,
  }) {
    return AppEntry(
      id: id ?? this.id,
      appName: appName ?? this.appName,
      packageName: packageName ?? this.packageName,
      currentVersionName: currentVersionName ?? this.currentVersionName,
      versionCode: clearVersionCode ? null : (versionCode ?? this.versionCode),
      fileSizeMb: fileSizeMb ?? this.fileSizeMb,
      category: category ?? this.category,
      primaryDownloadUrl: primaryDownloadUrl ?? this.primaryDownloadUrl,
      backupMirrorUrl: backupMirrorUrl ?? this.backupMirrorUrl,
      shortDescription: shortDescription ?? this.shortDescription,
      appIconPath: clearAppIconPath ? null : (appIconPath ?? this.appIconPath),
      isPublished: isPublished ?? this.isPublished,
      needsUpdate: needsUpdate ?? this.needsUpdate,
      releaseNotes: releaseNotes ?? this.releaseNotes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSample: isSample ?? this.isSample,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'appName': appName,
      'packageName': packageName,
      'currentVersionName': currentVersionName,
      'versionCode': versionCode,
      'fileSizeMb': fileSizeMb,
      'category': category.name,
      'primaryDownloadUrl': primaryDownloadUrl,
      'backupMirrorUrl': backupMirrorUrl,
      'shortDescription': shortDescription,
      'appIconPath': appIconPath,
      'isPublished': isPublished,
      'needsUpdate': needsUpdate,
      'releaseNotes': releaseNotes,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'isSample': isSample,
    };
  }

  factory AppEntry.fromJson(Map<String, dynamic> json) {
    final id = _requireNonEmptyString(json, 'id');
    final appName = _requireNonEmptyString(json, 'appName');
    final packageName = _requireNonEmptyString(json, 'packageName');
    if (!Validators.isValidPackageName(packageName)) {
      throw FormatException('Invalid packageName in AppEntry: "$packageName"');
    }
    final currentVersionName = _requireNonEmptyString(json, 'currentVersionName');
    final primaryUrl = _requireNonEmptyString(json, 'primaryDownloadUrl');
    if (!Validators.isValidHttpUrl(primaryUrl)) {
      throw FormatException(
        'Invalid primaryDownloadUrl in AppEntry: "$primaryUrl"',
      );
    }

    final rawMirror = (json['backupMirrorUrl'] as String? ?? '').trim();
    if (rawMirror.isNotEmpty && !Validators.isValidHttpUrl(rawMirror)) {
      throw FormatException(
        'Invalid backupMirrorUrl in AppEntry: "$rawMirror"',
      );
    }

    final rawSize = json['fileSizeMb'];
    if (rawSize is! num || rawSize < 0 || rawSize.isNaN || rawSize.isInfinite) {
      throw FormatException('Invalid fileSizeMb in AppEntry "$appName"');
    }

    final rawVersionCode = json['versionCode'];
    int? versionCode;
    if (rawVersionCode != null) {
      if (rawVersionCode is! int || rawVersionCode <= 0) {
        throw FormatException('Invalid versionCode in AppEntry "$appName"');
      }
      versionCode = rawVersionCode;
    }

    final createdAt = _requireDateTime(json, 'createdAt');
    final updatedAt = _requireDateTime(json, 'updatedAt');

    return AppEntry(
      id: id,
      appName: appName,
      packageName: packageName,
      currentVersionName: currentVersionName,
      versionCode: versionCode,
      fileSizeMb: rawSize.toDouble(),
      category: AppCategory.fromKey(json['category'] as String?),
      primaryDownloadUrl: primaryUrl,
      backupMirrorUrl: rawMirror,
      shortDescription: (json['shortDescription'] as String? ?? '').trim(),
      appIconPath: json['appIconPath'] as String?,
      isPublished: _requireBool(json, 'isPublished'),
      needsUpdate: json['needsUpdate'] is bool ? json['needsUpdate'] as bool : false,
      releaseNotes: (json['releaseNotes'] as String? ?? '').trim(),
      createdAt: createdAt,
      updatedAt: updatedAt,
      isSample: json['isSample'] is bool ? json['isSample'] as bool : false,
    );
  }

  static String _requireNonEmptyString(Map<String, dynamic> json, String key) {
    final val = json[key];
    if (val is! String || val.trim().isEmpty) {
      throw FormatException('Missing or empty "$key" in AppEntry');
    }
    return val.trim();
  }

  static bool _requireBool(Map<String, dynamic> json, String key) {
    final val = json[key];
    if (val is! bool) {
      throw FormatException('Missing or invalid boolean "$key" in AppEntry');
    }
    return val;
  }

  static DateTime _requireDateTime(Map<String, dynamic> json, String key) {
    final val = json[key];
    if (val is! String) {
      throw FormatException('Missing "$key" timestamp in AppEntry');
    }
    final dt = DateTime.tryParse(val);
    if (dt == null) {
      throw FormatException('Invalid ISO-8601 "$key" in AppEntry: "$val"');
    }
    return dt;
  }
}

class AppEntryAdapter extends TypeAdapter<AppEntry> {
  @override
  final int typeId = AppConstants.appEntryTypeId;

  @override
  AppEntry read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return AppEntry(
      id: fields[0] as String,
      appName: fields[1] as String,
      packageName: fields[2] as String,
      currentVersionName: fields[3] as String,
      versionCode: fields[4] as int?,
      fileSizeMb: (fields[5] as num).toDouble(),
      category: fields[6] as AppCategory,
      primaryDownloadUrl: fields[7] as String,
      backupMirrorUrl: (fields[8] as String?) ?? '',
      shortDescription: (fields[9] as String?) ?? '',
      appIconPath: fields[10] as String?,
      isPublished: fields[11] as bool,
      needsUpdate: (fields[12] as bool?) ?? false,
      releaseNotes: (fields[13] as String?) ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(fields[14] as int, isUtc: true),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(fields[15] as int, isUtc: true),
      isSample: (fields[16] as bool?) ?? false,
    );
  }

  @override
  void write(BinaryWriter writer, AppEntry obj) {
    writer
      ..writeByte(17)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.appName)
      ..writeByte(2)
      ..write(obj.packageName)
      ..writeByte(3)
      ..write(obj.currentVersionName)
      ..writeByte(4)
      ..write(obj.versionCode)
      ..writeByte(5)
      ..write(obj.fileSizeMb)
      ..writeByte(6)
      ..write(obj.category)
      ..writeByte(7)
      ..write(obj.primaryDownloadUrl)
      ..writeByte(8)
      ..write(obj.backupMirrorUrl)
      ..writeByte(9)
      ..write(obj.shortDescription)
      ..writeByte(10)
      ..write(obj.appIconPath)
      ..writeByte(11)
      ..write(obj.isPublished)
      ..writeByte(12)
      ..write(obj.needsUpdate)
      ..writeByte(13)
      ..write(obj.releaseNotes)
      ..writeByte(14)
      ..write(obj.createdAt.toUtc().millisecondsSinceEpoch)
      ..writeByte(15)
      ..write(obj.updatedAt.toUtc().millisecondsSinceEpoch)
      ..writeByte(16)
      ..write(obj.isSample);
  }
}

