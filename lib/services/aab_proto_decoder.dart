import 'dart:convert';
import 'dart:typed_data';

import 'binary_xml_decoder.dart';

/// Pure-Dart AAPT2 Protobuf decoder for Android App Bundle (`.aab`) manifests
/// (`base/manifest/AndroidManifest.xml`) and resource tables (`base/resources.pb`).
abstract final class AabProtoDecoder {
  static ParsedManifestData parseProtoManifest(
    Uint8List manifestBytes, {
    Uint8List? resourcesPbBytes,
  }) {
    final resTable = resourcesPbBytes != null
        ? _ProtoResourceTable.tryParse(resourcesPbBytes)
        : null;

    final rootNode = _readProtoFields(manifestBytes);
    final elementBytes = _firstBytes(rootNode, 1);
    if (elementBytes == null) {
      throw const FormatException(
        'Invalid protobuf AndroidManifest.xml: missing root XmlNode.element.',
      );
    }

    String? packageName;
    String? versionName;
    int? versionCode;
    String? appName;
    String? appNameUnresolved;
    int? minSdk;
    int? targetSdk;
    final permissions = <String>[];
    final seenPerms = <String>{};

    void walkElement(Uint8List elemRaw) {
      final elem = _readProtoFields(elemRaw);
      final tagName = _firstString(elem, 3) ?? '';
      final attrs = elem[4] ?? const [];

      for (final attrField in attrs) {
        if (attrField.wireType != 2) continue;
        final attr = _readProtoFields(attrField.bytes!);
        final attrName = _firstString(attr, 2) ?? '';
        final attrValue = _firstString(attr, 3);
        final resourceId = _firstVarint(attr, 5);
        final compiledItemBytes = _firstBytes(attr, 6);

        int? compiledInt;
        int? compiledRefId;
        String? compiledRefName;
        String? compiledString;

        if (compiledItemBytes != null) {
          final item = _readProtoFields(compiledItemBytes);
          final refBytes = _firstBytes(item, 1);
          if (refBytes != null) {
            final ref = _readProtoFields(refBytes);
            compiledRefId = _firstVarint(ref, 2);
            compiledRefName = _firstString(ref, 3);
          }
          final strBytes = _firstBytes(item, 2);
          if (strBytes != null) {
            final str = _readProtoFields(strBytes);
            compiledString = _firstString(str, 1);
          }
          final primBytes = _firstBytes(item, 7);
          if (primBytes != null) {
            final prim = _readProtoFields(primBytes);
            // field 6: int_decimal_value, field 7: int_hexadecimal_value
            compiledInt =
                _firstVarint(prim, 6) ?? _firstVarint(prim, 7);
          }
        }

        String? resolveStr() {
          if (compiledString != null && compiledString.isNotEmpty) {
            return compiledString;
          }
          if (resTable != null) {
            final resolvedById =
                compiledRefId != null ? resTable.resolveById(compiledRefId) : null;
            if (resolvedById != null) return resolvedById;
            final resolvedByName = compiledRefName != null
                ? resTable.resolveByName(compiledRefName)
                : null;
            if (resolvedByName != null) return resolvedByName;
          }
          if (attrValue != null &&
              attrValue.isNotEmpty &&
              !attrValue.startsWith('@')) {
            return attrValue;
          }
          return null;
        }

        int? resolveInt() {
          if (compiledInt != null) return compiledInt.toSigned(32);
          if (attrValue != null) {
            final parsed = int.tryParse(attrValue.trim());
            if (parsed != null) return parsed;
          }
          return null;
        }

        if (tagName == 'manifest') {
          if (attrName == 'package') {
            packageName ??= resolveStr();
          } else if (attrName == 'versionCode' || resourceId == 0x0101021b) {
            versionCode ??= resolveInt();
          } else if (attrName == 'versionName' || resourceId == 0x0101021c) {
            versionName ??= resolveStr();
          }
        } else if (tagName == 'uses-sdk') {
          if (attrName == 'minSdkVersion' || resourceId == 0x0101020c) {
            minSdk ??= resolveInt();
          } else if (attrName == 'targetSdkVersion' ||
              resourceId == 0x01010270) {
            targetSdk ??= resolveInt();
          }
        } else if (tagName == 'uses-permission' ||
            tagName == 'uses-permission-sdk-23') {
          if (attrName == 'name' || resourceId == 0x01010003) {
            final perm = resolveStr()?.trim();
            if (perm != null && perm.isNotEmpty && seenPerms.add(perm)) {
              permissions.add(perm);
            }
          }
        } else if (tagName == 'application') {
          if (attrName == 'label' || resourceId == 0x01010001) {
            final label = resolveStr()?.trim();
            if (label != null && label.isNotEmpty) {
              appName ??= label;
            } else if (attrValue != null && attrValue.startsWith('@')) {
              appNameUnresolved ??= attrValue;
            }
          }
        }
      }

      // Recurse into child XmlNodes (field 5)
      final children = elem[5] ?? const [];
      for (final childField in children) {
        if (childField.wireType != 2) continue;
        final childNode = _readProtoFields(childField.bytes!);
        final childElem = _firstBytes(childNode, 1);
        if (childElem != null) {
          walkElement(childElem);
        }
      }
    }

    walkElement(elementBytes);

    return ParsedManifestData(
      appName: appName,
      appNameUnresolvedRef: appNameUnresolved,
      packageName: packageName,
      versionName: versionName,
      versionCode: versionCode,
      minSdk: minSdk,
      targetSdk: targetSdk,
      permissions: permissions,
    );
  }
}

class _ProtoResourceTable {
  _ProtoResourceTable(this.byId, this.byName);

  final Map<int, String> byId;
  final Map<String, String> byName;

  static _ProtoResourceTable? tryParse(Uint8List bytes) {
    try {
      final byId = <int, String>{};
      final byName = <String, String>{};
      final table = _readProtoFields(bytes);

      for (final pkgField in table[2] ?? const []) {
        if (pkgField.wireType != 2) continue;
        final pkg = _readProtoFields(pkgField.bytes!);
        final pkgIdBytes = _firstBytes(pkg, 1);
        final pkgId = pkgIdBytes != null
            ? (_firstVarint(_readProtoFields(pkgIdBytes), 1) ?? 0x7f)
            : 0x7f;

        for (final typeField in pkg[3] ?? const []) {
          if (typeField.wireType != 2) continue;
          final typeMsg = _readProtoFields(typeField.bytes!);
          final typeIdBytes = _firstBytes(typeMsg, 1);
          final typeId = typeIdBytes != null
              ? (_firstVarint(_readProtoFields(typeIdBytes), 1) ?? 0)
              : 0;
          final typeName = _firstString(typeMsg, 2) ?? '';

          for (final entryField in typeMsg[3] ?? const []) {
            if (entryField.wireType != 2) continue;
            final entryMsg = _readProtoFields(entryField.bytes!);
            final entryIdBytes = _firstBytes(entryMsg, 1);
            final entryId = entryIdBytes != null
                ? (_firstVarint(_readProtoFields(entryIdBytes), 1) ?? 0)
                : 0;
            final entryName = _firstString(entryMsg, 2) ?? '';

            final fullResId =
                ((pkgId & 0xFF) << 24) |
                ((typeId & 0xFF) << 16) |
                (entryId & 0xFFFF);

            String? defaultStr;
            String? anyStr;

            for (final cvField in entryMsg[6] ?? const []) {
              if (cvField.wireType != 2) continue;
              final cv = _readProtoFields(cvField.bytes!);
              final cfgBytes = _firstBytes(cv, 1);
              final isDefault = cfgBytes == null || cfgBytes.isEmpty;
              final valueBytes = _firstBytes(cv, 2);
              if (valueBytes == null) continue;
              final valueMsg = _readProtoFields(valueBytes);
              final itemBytes = _firstBytes(valueMsg, 4);
              if (itemBytes == null) continue;
              final itemMsg = _readProtoFields(itemBytes);
              final strBytes = _firstBytes(itemMsg, 2);
              if (strBytes == null) continue;
              final strVal = _firstString(_readProtoFields(strBytes), 1);
              if (strVal != null && strVal.isNotEmpty) {
                anyStr ??= strVal;
                if (isDefault) defaultStr ??= strVal;
              }
            }

            final picked = defaultStr ?? anyStr;
            if (picked != null) {
              byId[fullResId] = picked;
              if (typeName.isNotEmpty && entryName.isNotEmpty) {
                byName['$typeName/$entryName'] = picked;
              }
            }
          }
        }
      }
      return _ProtoResourceTable(byId, byName);
    } catch (_) {
      return null;
    }
  }

  String? resolveById(int id) => byId[id];

  String? resolveByName(String name) {
    final cleaned = name.startsWith('@') ? name.substring(1) : name;
    return byName[cleaned];
  }
}

class _ProtoField {
  const _ProtoField({required this.wireType, this.varint, this.bytes});

  final int wireType;
  final int? varint;
  final Uint8List? bytes;
}

Map<int, List<_ProtoField>> _readProtoFields(Uint8List data) {
  final map = <int, List<_ProtoField>>{};
  var pos = 0;

  int readVarint() {
    var result = 0;
    var shift = 0;
    while (pos < data.length) {
      final b = data[pos++];
      result |= (b & 0x7F) << shift;
      if ((b & 0x80) == 0) return result;
      shift += 7;
      if (shift >= 64) {
        throw const FormatException('Malformed protobuf varint.');
      }
    }
    throw const FormatException('Unexpected end of protobuf stream.');
  }

  while (pos < data.length) {
    final tag = readVarint();
    final fieldNumber = tag >> 3;
    final wireType = tag & 0x07;

    switch (wireType) {
      case 0: // Varint
        final val = readVarint();
        map.putIfAbsent(fieldNumber, () => []).add(
          _ProtoField(wireType: 0, varint: val),
        );
      case 1: // 64-bit
        if (pos + 8 > data.length) {
          throw const FormatException('Truncated 64-bit protobuf field.');
        }
        pos += 8;
      case 2: // Length-delimited
        final len = readVarint();
        if (len < 0 || pos + len > data.length) {
          throw const FormatException('Invalid protobuf length-delimited field.');
        }
        final slice = Uint8List.sublistView(data, pos, pos + len);
        pos += len;
        map.putIfAbsent(fieldNumber, () => []).add(
          _ProtoField(wireType: 2, bytes: slice),
        );
      case 5: // 32-bit
        if (pos + 4 > data.length) {
          throw const FormatException('Truncated 32-bit protobuf field.');
        }
        pos += 4;
      default:
        throw FormatException('Unsupported protobuf wire type $wireType.');
    }
  }

  return map;
}

Uint8List? _firstBytes(Map<int, List<_ProtoField>> fields, int number) {
  final list = fields[number];
  if (list == null) return null;
  for (final f in list) {
    if (f.wireType == 2 && f.bytes != null) return f.bytes;
  }
  return null;
}

String? _firstString(Map<int, List<_ProtoField>> fields, int number) {
  final b = _firstBytes(fields, number);
  if (b == null) return null;
  return utf8.decode(b, allowMalformed: true);
}

int? _firstVarint(Map<int, List<_ProtoField>> fields, int number) {
  final list = fields[number];
  if (list == null) return null;
  for (final f in list) {
    if (f.wireType == 0 && f.varint != null) return f.varint;
  }
  return null;
}

