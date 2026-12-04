import 'dart:convert';
import 'dart:typed_data';

/// Parsed manifest values extracted from Android binary or proto manifests.
class ParsedManifestData {
  const ParsedManifestData({
    this.appName,
    this.appNameUnresolvedRef,
    this.packageName,
    this.versionName,
    this.versionCode,
    this.minSdk,
    this.targetSdk,
    this.permissions = const [],
  });

  final String? appName;
  final String? appNameUnresolvedRef;
  final String? packageName;
  final String? versionName;
  final int? versionCode;
  final int? minSdk;
  final int? targetSdk;
  final List<String> permissions;
}

/// Pure-Dart Android Binary XML (AXML) and `resources.arsc` decoder.
abstract final class BinaryXmlDecoder {
  static const int _chunkStringPool = 0x0001;
  static const int _chunkTable = 0x0002;
  static const int _chunkXml = 0x0003;
  static const int _chunkXmlResourceMap = 0x0180;
  static const int _chunkXmlStartElement = 0x0102;
  static const int _chunkTablePackage = 0x0200;
  static const int _chunkTableType = 0x0201;

  // Android framework resource IDs
  static const int _resAttrLabel = 0x01010001;
  static const int _resAttrName = 0x01010003;
  static const int _resAttrMinSdk = 0x0101020c;
  static const int _resAttrVersionCode = 0x0101021b;
  static const int _resAttrVersionName = 0x0101021c;
  static const int _resAttrTargetSdk = 0x01010270;

  // Res_value types
  static const int _typeReference = 0x01;
  static const int _typeString = 0x03;
  static const int _typeIntDec = 0x10;
  static const int _typeIntHex = 0x11;

  static bool isBinaryXml(Uint8List bytes) {
    if (bytes.length < 8) return false;
    final bd = ByteData.sublistView(bytes);
    return bd.getUint16(0, Endian.little) == _chunkXml;
  }

  /// Decodes Android binary `AndroidManifest.xml`, optionally resolving
  /// resource IDs (`@0x7f......`) via `resources.arsc`.
  static ParsedManifestData parseBinaryManifest(
    Uint8List manifestBytes, {
    Uint8List? resourcesArscBytes,
  }) {
    if (manifestBytes.length < 8) {
      throw const FormatException('AndroidManifest.xml is truncated.');
    }
    final bd = ByteData.sublistView(manifestBytes);
    final rootType = bd.getUint16(0, Endian.little);
    final rootHeaderSize = bd.getUint16(2, Endian.little);
    final rootSize = bd.getUint32(4, Endian.little);

    if (rootType != _chunkXml) {
      throw FormatException(
        'Unexpected AndroidManifest.xml header type: 0x${rootType.toRadixString(16)}',
      );
    }

    final arscTable = resourcesArscBytes != null
        ? _ArscResourceTable.tryParse(resourcesArscBytes)
        : null;

    var strings = <String>[];
    var resourceMap = <int>[];

    String? packageName;
    String? versionName;
    int? versionCode;
    String? appName;
    String? appNameUnresolved;
    int? minSdk;
    int? targetSdk;
    final permissions = <String>[];
    final seenPermissions = <String>{};

    final endLimit =
        rootSize <= manifestBytes.length ? rootSize : manifestBytes.length;
    var offset = rootHeaderSize;

    while (offset + 8 <= endLimit) {
      final chunkType = bd.getUint16(offset, Endian.little);
      final headerSize = bd.getUint16(offset + 2, Endian.little);
      final chunkSize = bd.getUint32(offset + 4, Endian.little);
      if (chunkSize < 8 || offset + chunkSize > manifestBytes.length) {
        break;
      }

      switch (chunkType) {
        case _chunkStringPool:
          strings = _parseStringPool(manifestBytes, offset);
        case _chunkXmlResourceMap:
          resourceMap = _parseResourceMap(bd, offset, headerSize, chunkSize);
        case _chunkXmlStartElement:
          final attrExtOffset = offset + headerSize;
          if (attrExtOffset + 20 > offset + chunkSize) break;
          final elemNameIdx = bd.getInt32(attrExtOffset + 4, Endian.little);
          final attrStart = bd.getUint16(attrExtOffset + 8, Endian.little);
          final attrSize = bd.getUint16(attrExtOffset + 10, Endian.little);
          final attrCount = bd.getUint16(attrExtOffset + 12, Endian.little);

          final elemName = _stringAt(strings, elemNameIdx);
          final firstAttrOffset = attrExtOffset + attrStart;

          for (var i = 0; i < attrCount; i++) {
            final aOff = firstAttrOffset + (i * attrSize);
            if (aOff + 20 > offset + chunkSize) break;

            final nameIdx = bd.getInt32(aOff + 4, Endian.little);
            final rawValueIdx = bd.getInt32(aOff + 8, Endian.little);
            final valueType = manifestBytes[aOff + 15];
            final valueData = bd.getUint32(aOff + 16, Endian.little);
            final signedValueData = bd.getInt32(aOff + 16, Endian.little);

            final attrName = _stringAt(strings, nameIdx);
            final attrResId =
                (nameIdx >= 0 && nameIdx < resourceMap.length)
                    ? resourceMap[nameIdx]
                    : 0;

            String? resolveString() {
              if (valueType == _typeString) {
                return _stringAt(strings, valueData);
              }
              if (rawValueIdx >= 0 && rawValueIdx < strings.length) {
                final raw = strings[rawValueIdx];
                if (!raw.startsWith('@')) return raw;
              }
              if (valueType == _typeReference && arscTable != null) {
                return arscTable.resolveString(valueData);
              }
              return null;
            }

            int? resolveInt() {
              if (valueType == _typeIntDec || valueType == _typeIntHex) {
                return signedValueData;
              }
              if (valueType == _typeString) {
                final s = _stringAt(strings, valueData);
                return s != null ? int.tryParse(s.trim()) : null;
              }
              if (valueType == _typeReference && arscTable != null) {
                return arscTable.resolveInt(valueData);
              }
              if (rawValueIdx >= 0 && rawValueIdx < strings.length) {
                return int.tryParse(strings[rawValueIdx].trim());
              }
              return null;
            }

            if (elemName == 'manifest') {
              if (attrName == 'package') {
                packageName ??= resolveString();
              } else if (attrResId == _resAttrVersionCode ||
                  attrName == 'versionCode') {
                versionCode ??= resolveInt();
              } else if (attrResId == _resAttrVersionName ||
                  attrName == 'versionName') {
                versionName ??= resolveString();
              }
            } else if (elemName == 'uses-sdk') {
              if (attrResId == _resAttrMinSdk || attrName == 'minSdkVersion') {
                minSdk ??= resolveInt();
              } else if (attrResId == _resAttrTargetSdk ||
                  attrName == 'targetSdkVersion') {
                targetSdk ??= resolveInt();
              }
            } else if (elemName == 'uses-permission' ||
                elemName == 'uses-permission-sdk-23') {
              if (attrResId == _resAttrName || attrName == 'name') {
                final perm = resolveString()?.trim();
                if (perm != null &&
                    perm.isNotEmpty &&
                    seenPermissions.add(perm)) {
                  permissions.add(perm);
                }
              }
            } else if (elemName == 'application') {
              if (attrResId == _resAttrLabel || attrName == 'label') {
                final resolved = resolveString();
                if (resolved != null && resolved.trim().isNotEmpty) {
                  appName ??= resolved.trim();
                } else if (valueType == _typeReference) {
                  appNameUnresolved ??=
                      '@0x${valueData.toRadixString(16).padLeft(8, '0')}';
                }
              }
            }
          }
      }

      offset += chunkSize;
    }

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

  static List<int> _parseResourceMap(
    ByteData bd,
    int offset,
    int headerSize,
    int chunkSize,
  ) {
    final start = offset + headerSize;
    final count = (chunkSize - headerSize) ~/ 4;
    final result = <int>[];
    for (var i = 0; i < count; i++) {
      result.add(bd.getUint32(start + i * 4, Endian.little));
    }
    return result;
  }

  static List<String> _parseStringPool(Uint8List bytes, int chunkStart) {
    final bd = ByteData.sublistView(bytes);
    if (chunkStart + 28 > bytes.length) return const [];

    final headerSize = bd.getUint16(chunkStart + 2, Endian.little);
    final chunkSize = bd.getUint32(chunkStart + 4, Endian.little);
    final stringCount = bd.getUint32(chunkStart + 8, Endian.little);
    final flags = bd.getUint32(chunkStart + 16, Endian.little);
    final stringsStart = bd.getUint32(chunkStart + 20, Endian.little);

    final isUtf8 = (flags & 0x00000100) != 0;
    final offsetsTableStart = chunkStart + headerSize;
    final poolDataStart = chunkStart + stringsStart;
    final chunkEnd = (chunkStart + chunkSize).clamp(0, bytes.length);

    final out = <String>[];
    for (var i = 0; i < stringCount; i++) {
      final offPos = offsetsTableStart + i * 4;
      if (offPos + 4 > chunkEnd) {
        out.add('');
        continue;
      }
      final relOffset = bd.getUint32(offPos, Endian.little);
      var strPos = poolDataStart + relOffset;
      if (strPos >= chunkEnd) {
        out.add('');
        continue;
      }

      if (isUtf8) {
        // First length: UTF-16 code unit count (1 or 2 bytes)
        final first = bytes[strPos++];
        if ((first & 0x80) != 0 && strPos < chunkEnd) {
          strPos++;
        }
        if (strPos >= chunkEnd) {
          out.add('');
          continue;
        }
        // Second length: UTF-8 byte count (1 or 2 bytes)
        var byteLen = bytes[strPos++];
        if ((byteLen & 0x80) != 0 && strPos < chunkEnd) {
          byteLen = ((byteLen & 0x7F) << 8) | bytes[strPos++];
        }
        final end = (strPos + byteLen).clamp(strPos, chunkEnd);
        out.add(utf8.decode(bytes.sublist(strPos, end), allowMalformed: true));
      } else {
        if (strPos + 2 > chunkEnd) {
          out.add('');
          continue;
        }
        var charLen = bd.getUint16(strPos, Endian.little);
        strPos += 2;
        if ((charLen & 0x8000) != 0 && strPos + 2 <= chunkEnd) {
          final low = bd.getUint16(strPos, Endian.little);
          strPos += 2;
          charLen = ((charLen & 0x7FFF) << 16) | low;
        }
        final codeUnits = <int>[];
        for (var c = 0; c < charLen && strPos + 2 <= chunkEnd; c++) {
          codeUnits.add(bd.getUint16(strPos, Endian.little));
          strPos += 2;
        }
        out.add(String.fromCharCodes(codeUnits));
      }
    }
    return out;
  }

  static String? _stringAt(List<String> pool, int index) {
    if (index < 0 || index >= pool.length) return null;
    return pool[index];
  }
}

class _ArscEntryValue {
  const _ArscEntryValue({
    required this.dataType,
    required this.data,
    required this.isDefaultConfig,
    required this.isEnglishConfig,
  });

  final int dataType;
  final int data;
  final bool isDefaultConfig;
  final bool isEnglishConfig;
}

class _ArscResourceTable {
  _ArscResourceTable(this.globalStrings, this.entries);

  final List<String> globalStrings;
  final Map<int, List<_ArscEntryValue>> entries;

  static _ArscResourceTable? tryParse(Uint8List bytes) {
    try {
      if (bytes.length < 12) return null;
      final bd = ByteData.sublistView(bytes);
      final type = bd.getUint16(0, Endian.little);
      final headerSize = bd.getUint16(2, Endian.little);
      final tableSize = bd.getUint32(4, Endian.little);
      if (type != BinaryXmlDecoder._chunkTable) return null;

      final limit = tableSize <= bytes.length ? tableSize : bytes.length;
      var globalStrings = <String>[];
      final entries = <int, List<_ArscEntryValue>>{};

      var offset = headerSize;
      while (offset + 8 <= limit) {
        final chunkType = bd.getUint16(offset, Endian.little);
        final chunkSize = bd.getUint32(offset + 4, Endian.little);
        if (chunkSize < 8 || offset + chunkSize > limit) break;

        if (chunkType == BinaryXmlDecoder._chunkStringPool) {
          globalStrings = BinaryXmlDecoder._parseStringPool(bytes, offset);
        } else if (chunkType == _chunkTablePackage) {
          _parsePackageChunk(bytes, bd, offset, chunkSize, entries);
        }
        offset += chunkSize;
      }

      return _ArscResourceTable(globalStrings, entries);
    } catch (_) {
      return null;
    }
  }

  static void _parsePackageChunk(
    Uint8List bytes,
    ByteData bd,
    int pkgStart,
    int pkgSize,
    Map<int, List<_ArscEntryValue>> entries,
  ) {
    if (pkgStart + 12 > bytes.length) return;
    final pkgHeaderSize = bd.getUint16(pkgStart + 2, Endian.little);
    final packageId = bd.getUint32(pkgStart + 8, Endian.little);
    final pkgEnd = pkgStart + pkgSize;

    var offset = pkgStart + pkgHeaderSize;
    while (offset + 8 <= pkgEnd) {
      final chunkType = bd.getUint16(offset, Endian.little);
      final chunkHeaderSize = bd.getUint16(offset + 2, Endian.little);
      final chunkSize = bd.getUint32(offset + 4, Endian.little);
      if (chunkSize < 8 || offset + chunkSize > pkgEnd) break;

      if (chunkType == _chunkTableType) {
        _parseTypeChunk(
          bytes,
          bd,
          offset,
          chunkHeaderSize,
          chunkSize,
          packageId,
          entries,
        );
      }

      offset += chunkSize;
    }
  }

  static void _parseTypeChunk(
    Uint8List bytes,
    ByteData bd,
    int chunkStart,
    int headerSize,
    int chunkSize,
    int packageId,
    Map<int, List<_ArscEntryValue>> entries,
  ) {
    if (chunkStart + 20 > bytes.length) return;
    final typeId = bytes[chunkStart + 8];
    final flags = bytes[chunkStart + 9];
    final isSparse = (flags & 0x01) != 0;
    final entryCount = bd.getUint32(chunkStart + 12, Endian.little);
    final entriesStart = bd.getUint32(chunkStart + 16, Endian.little);

    // Inspect ResTable_config language bytes at chunkStart + 28 (after 4-byte config size).
    var isDefaultConfig = true;
    var isEnglishConfig = false;
    if (headerSize >= 32 && chunkStart + 32 <= bytes.length) {
      final lang0 = bytes[chunkStart + 28];
      final lang1 = bytes[chunkStart + 29];
      isDefaultConfig = lang0 == 0 && lang1 == 0;
      isEnglishConfig = lang0 == 0x65 && lang1 == 0x6e; // 'en'
    }

    final offsetsStart = chunkStart + headerSize;
    final dataBase = chunkStart + entriesStart;
    final chunkEnd = chunkStart + chunkSize;

    if (isSparse) {
      for (var i = 0; i < entryCount; i++) {
        final pairPos = offsetsStart + i * 4;
        if (pairPos + 4 > chunkEnd) break;
        final entryIdx = bd.getUint16(pairPos, Endian.little);
        final entryRelOffset = bd.getUint16(pairPos + 2, Endian.little) * 4;
        _readEntryAt(
          bytes,
          bd,
          dataBase + entryRelOffset,
          chunkEnd,
          packageId,
          typeId,
          entryIdx,
          isDefaultConfig,
          isEnglishConfig,
          entries,
        );
      }
      return;
    }

    for (var idx = 0; idx < entryCount; idx++) {
      final offPos = offsetsStart + idx * 4;
      if (offPos + 4 > chunkEnd) break;
      final entryRelOffset = bd.getUint32(offPos, Endian.little);
      if (entryRelOffset == 0xFFFFFFFF) continue;
      _readEntryAt(
        bytes,
        bd,
        dataBase + entryRelOffset,
        chunkEnd,
        packageId,
        typeId,
        idx,
        isDefaultConfig,
        isEnglishConfig,
        entries,
      );
    }
  }

  static void _readEntryAt(
    Uint8List bytes,
    ByteData bd,
    int entryPos,
    int chunkEnd,
    int packageId,
    int typeId,
    int entryIndex,
    bool isDefaultConfig,
    bool isEnglishConfig,
    Map<int, List<_ArscEntryValue>> entries,
  ) {
    if (entryPos + 8 > chunkEnd) return;
    final entrySize = bd.getUint16(entryPos, Endian.little);
    final entryFlags = bd.getUint16(entryPos + 2, Endian.little);
    // Skip complex entries (bags/styles)
    if ((entryFlags & 0x0001) != 0) return;

    final valPos = entryPos + entrySize;
    if (valPos + 8 > chunkEnd) return;
    final dataType = bytes[valPos + 3];
    final data = bd.getUint32(valPos + 4, Endian.little);

    final resId =
        ((packageId & 0xFF) << 24) |
        ((typeId & 0xFF) << 16) |
        (entryIndex & 0xFFFF);

    entries.putIfAbsent(resId, () => []).add(
      _ArscEntryValue(
        dataType: dataType,
        data: data,
        isDefaultConfig: isDefaultConfig,
        isEnglishConfig: isEnglishConfig,
      ),
    );
  }

  static const int _chunkTablePackage = BinaryXmlDecoder._chunkTablePackage;
  static const int _chunkTableType = BinaryXmlDecoder._chunkTableType;

  String? resolveString(int resId, {int depth = 0}) {
    if (depth > 4) return null;
    final list = entries[resId];
    if (list == null || list.isEmpty) return null;

    final picked = _pickBestConfig(list);
    if (picked.dataType == BinaryXmlDecoder._typeString) {
      if (picked.data >= 0 && picked.data < globalStrings.length) {
        return globalStrings[picked.data];
      }
    } else if (picked.dataType == BinaryXmlDecoder._typeReference) {
      return resolveString(picked.data, depth: depth + 1);
    }
    return null;
  }

  int? resolveInt(int resId, {int depth = 0}) {
    if (depth > 4) return null;
    final list = entries[resId];
    if (list == null || list.isEmpty) return null;

    final picked = _pickBestConfig(list);
    if (picked.dataType == BinaryXmlDecoder._typeIntDec ||
        picked.dataType == BinaryXmlDecoder._typeIntHex) {
      return picked.data.toSigned(32);
    } else if (picked.dataType == BinaryXmlDecoder._typeReference) {
      return resolveInt(picked.data, depth: depth + 1);
    }
    return null;
  }

  _ArscEntryValue _pickBestConfig(List<_ArscEntryValue> list) {
    for (final item in list) {
      if (item.isDefaultConfig) return item;
    }
    for (final item in list) {
      if (item.isEnglishConfig) return item;
    }
    return list.first;
  }
}

