import 'package:hive_ce/hive.dart';

import '../core/constants/app_constants.dart';

/// Represents a historical or current release entry for an [AppEntry].
class ChangelogEntry {
  const ChangelogEntry({
    required this.id,
    required this.appId,
    this.previousVersionName,
    this.previousVersionCode,
    required this.versionName,
    this.versionCode,
    required this.releaseNotes,
    required this.releaseDate,
    this.fileSizeMb,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String appId;
  final String? previousVersionName;
  final int? previousVersionCode;
  final String versionName;
  final int? versionCode;
  final String releaseNotes;
  final DateTime releaseDate;
  final double? fileSizeMb;
  final DateTime createdAt;
  final DateTime updatedAt;

  ChangelogEntry copyWith({
    String? id,
    String? appId,
    String? previousVersionName,
    int? previousVersionCode,
    String? versionName,
    int? versionCode,
    String? releaseNotes,
    DateTime? releaseDate,
    double? fileSizeMb,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChangelogEntry(
      id: id ?? this.id,
      appId: appId ?? this.appId,
      previousVersionName: previousVersionName ?? this.previousVersionName,
      previousVersionCode: previousVersionCode ?? this.previousVersionCode,
      versionName: versionName ?? this.versionName,
      versionCode: versionCode ?? this.versionCode,
      releaseNotes: releaseNotes ?? this.releaseNotes,
      releaseDate: releaseDate ?? this.releaseDate,
      fileSizeMb: fileSizeMb ?? this.fileSizeMb,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'appId': appId,
      'previousVersionName': previousVersionName,
      'previousVersionCode': previousVersionCode,
      'versionName': versionName,
      'versionCode': versionCode,
      'releaseNotes': releaseNotes,
      'releaseDate': releaseDate.toUtc().toIso8601String(),
      'fileSizeMb': fileSizeMb,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory ChangelogEntry.fromJson(Map<String, dynamic> json) {
    final id = _requireString(json, 'id');
    final appId = _requireString(json, 'appId');
    final versionName = _requireString(json, 'versionName');
    final notes = json['releaseNotes'];
    if (notes is! String) {
      throw const FormatException('Missing "releaseNotes" in ChangelogEntry');
    }
    final releaseDate = _requireDate(json, 'releaseDate');
    final createdAt = _requireDate(json, 'createdAt');
    final updatedAt = _requireDate(json, 'updatedAt');

    final rawSize = json['fileSizeMb'];
    double? fileSizeMb;
    if (rawSize != null) {
      if (rawSize is! num || rawSize < 0) {
        throw const FormatException('Invalid fileSizeMb in ChangelogEntry');
      }
      fileSizeMb = rawSize.toDouble();
    }

    return ChangelogEntry(
      id: id,
      appId: appId,
      previousVersionName: json['previousVersionName'] as String?,
      previousVersionCode: json['previousVersionCode'] as int?,
      versionName: versionName,
      versionCode: json['versionCode'] as int?,
      releaseNotes: notes,
      releaseDate: releaseDate,
      fileSizeMb: fileSizeMb,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  static String _requireString(Map<String, dynamic> json, String key) {
    final val = json[key];
    if (val is! String || val.trim().isEmpty) {
      throw FormatException('Missing or empty "$key" in ChangelogEntry');
    }
    return val.trim();
  }

  static DateTime _requireDate(Map<String, dynamic> json, String key) {
    final val = json[key];
    if (val is! String) {
      throw FormatException('Missing "$key" in ChangelogEntry');
    }
    final parsed = DateTime.tryParse(val);
    if (parsed == null) {
      throw FormatException('Invalid ISO-8601 "$key" in ChangelogEntry');
    }
    return parsed;
  }
}

class ChangelogEntryAdapter extends TypeAdapter<ChangelogEntry> {
  @override
  final int typeId = AppConstants.changelogEntryTypeId;

  @override
  ChangelogEntry read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ChangelogEntry(
      id: fields[0] as String,
      appId: fields[1] as String,
      previousVersionName: fields[2] as String?,
      previousVersionCode: fields[3] as int?,
      versionName: fields[4] as String,
      versionCode: fields[5] as int?,
      releaseNotes: (fields[6] as String?) ?? '',
      releaseDate: DateTime.fromMillisecondsSinceEpoch(fields[7] as int, isUtc: true),
      fileSizeMb: (fields[8] as num?)?.toDouble(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(fields[9] as int, isUtc: true),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(fields[10] as int, isUtc: true),
    );
  }

  @override
  void write(BinaryWriter writer, ChangelogEntry obj) {
    writer
      ..writeByte(11)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.appId)
      ..writeByte(2)
      ..write(obj.previousVersionName)
      ..writeByte(3)
      ..write(obj.previousVersionCode)
      ..writeByte(4)
      ..write(obj.versionName)
      ..writeByte(5)
      ..write(obj.versionCode)
      ..writeByte(6)
      ..write(obj.releaseNotes)
      ..writeByte(7)
      ..write(obj.releaseDate.toUtc().millisecondsSinceEpoch)
      ..writeByte(8)
      ..write(obj.fileSizeMb)
      ..writeByte(9)
      ..write(obj.createdAt.toUtc().millisecondsSinceEpoch)
      ..writeByte(10)
      ..write(obj.updatedAt.toUtc().millisecondsSinceEpoch);
  }
}

