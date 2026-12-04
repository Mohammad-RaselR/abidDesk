import 'package:hive_ce/hive.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/validators.dart';

enum LinkType {
  primary,
  mirror;

  String get label => switch (this) {
    LinkType.primary => 'Primary',
    LinkType.mirror => 'Mirror',
  };

  static LinkType fromKey(String? raw) {
    if (raw?.trim().toLowerCase() == 'mirror') return LinkType.mirror;
    return LinkType.primary;
  }
}

enum LinkStatus {
  alive,
  broken,
  unchecked,
  restrictedOrUnknown;

  String get label => switch (this) {
    LinkStatus.alive => 'Alive',
    LinkStatus.broken => 'Broken',
    LinkStatus.unchecked => 'Unchecked',
    LinkStatus.restrictedOrUnknown => 'Unknown/Restricted',
  };

  static LinkStatus fromKey(String? raw) {
    final v = raw?.trim().toLowerCase();
    for (final s in LinkStatus.values) {
      if (s.name.toLowerCase() == v || s.label.toLowerCase() == v) {
        return s;
      }
    }
    return LinkStatus.unchecked;
  }
}

/// Persisted health record for an individual app download URL.
class LinkRecord {
  const LinkRecord({
    required this.id,
    required this.appId,
    required this.urlType,
    required this.url,
    required this.status,
    this.httpStatusCode,
    this.finalUrl,
    this.lastCheckedAt,
    this.errorMessage,
  });

  final String id;
  final String appId;
  final LinkType urlType;
  final String url;
  final LinkStatus status;
  final int? httpStatusCode;
  final String? finalUrl;
  final DateTime? lastCheckedAt;
  final String? errorMessage;

  static String buildId(String appId, LinkType type) => '${appId}_${type.name}';

  LinkRecord copyWith({
    String? id,
    String? appId,
    LinkType? urlType,
    String? url,
    LinkStatus? status,
    int? httpStatusCode,
    bool clearHttpStatusCode = false,
    String? finalUrl,
    bool clearFinalUrl = false,
    DateTime? lastCheckedAt,
    bool clearLastCheckedAt = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return LinkRecord(
      id: id ?? this.id,
      appId: appId ?? this.appId,
      urlType: urlType ?? this.urlType,
      url: url ?? this.url,
      status: status ?? this.status,
      httpStatusCode:
          clearHttpStatusCode ? null : (httpStatusCode ?? this.httpStatusCode),
      finalUrl: clearFinalUrl ? null : (finalUrl ?? this.finalUrl),
      lastCheckedAt:
          clearLastCheckedAt ? null : (lastCheckedAt ?? this.lastCheckedAt),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'appId': appId,
      'urlType': urlType.name,
      'url': url,
      'status': status.name,
      'httpStatusCode': httpStatusCode,
      'finalUrl': finalUrl,
      'lastCheckedAt': lastCheckedAt?.toUtc().toIso8601String(),
      'errorMessage': errorMessage,
    };
  }

  factory LinkRecord.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final appId = (json['appId'] as String? ?? '').trim();
    final url = (json['url'] as String? ?? '').trim();
    if (id.isEmpty || appId.isEmpty || !Validators.isValidHttpUrl(url)) {
      throw FormatException('Invalid LinkRecord payload: "$url"');
    }
    final rawChecked = json['lastCheckedAt'] as String?;
    final lastCheckedAt =
        rawChecked != null ? DateTime.tryParse(rawChecked) : null;
    if (rawChecked != null && lastCheckedAt == null) {
      throw const FormatException('Invalid lastCheckedAt in LinkRecord');
    }

    return LinkRecord(
      id: id,
      appId: appId,
      urlType: LinkType.fromKey(json['urlType'] as String?),
      url: url,
      status: LinkStatus.fromKey(json['status'] as String?),
      httpStatusCode: json['httpStatusCode'] as int?,
      finalUrl: json['finalUrl'] as String?,
      lastCheckedAt: lastCheckedAt,
      errorMessage: json['errorMessage'] as String?,
    );
  }
}

class LinkTypeAdapter extends TypeAdapter<LinkType> {
  @override
  final int typeId = AppConstants.linkTypeTypeId;

  @override
  LinkType read(BinaryReader reader) {
    final idx = reader.readByte();
    return idx >= 0 && idx < LinkType.values.length
        ? LinkType.values[idx]
        : LinkType.primary;
  }

  @override
  void write(BinaryWriter writer, LinkType obj) => writer.writeByte(obj.index);
}

class LinkStatusAdapter extends TypeAdapter<LinkStatus> {
  @override
  final int typeId = AppConstants.linkStatusTypeId;

  @override
  LinkStatus read(BinaryReader reader) {
    final idx = reader.readByte();
    return idx >= 0 && idx < LinkStatus.values.length
        ? LinkStatus.values[idx]
        : LinkStatus.unchecked;
  }

  @override
  void write(BinaryWriter writer, LinkStatus obj) =>
      writer.writeByte(obj.index);
}

class LinkRecordAdapter extends TypeAdapter<LinkRecord> {
  @override
  final int typeId = AppConstants.linkRecordTypeId;

  @override
  LinkRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    final checkedMs = fields[7] as int?;
    return LinkRecord(
      id: fields[0] as String,
      appId: fields[1] as String,
      urlType: fields[2] as LinkType,
      url: fields[3] as String,
      status: fields[4] as LinkStatus,
      httpStatusCode: fields[5] as int?,
      finalUrl: fields[6] as String?,
      lastCheckedAt: checkedMs != null
          ? DateTime.fromMillisecondsSinceEpoch(checkedMs, isUtc: true)
          : null,
      errorMessage: fields[8] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, LinkRecord obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.appId)
      ..writeByte(2)
      ..write(obj.urlType)
      ..writeByte(3)
      ..write(obj.url)
      ..writeByte(4)
      ..write(obj.status)
      ..writeByte(5)
      ..write(obj.httpStatusCode)
      ..writeByte(6)
      ..write(obj.finalUrl)
      ..writeByte(7)
      ..write(obj.lastCheckedAt?.toUtc().millisecondsSinceEpoch)
      ..writeByte(8)
      ..write(obj.errorMessage);
  }
}

