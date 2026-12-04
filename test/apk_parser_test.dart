import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:abid_desk/models/apk_metadata.dart';
import 'package:abid_desk/services/apk_parser_service.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final parser = ApkParserService();
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('abiddesk_apk_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('parses binary AXML APK with resources.arsc string resolution and permissions', () async {
    final manifestBytes = _buildTestAxmlManifest(
      appLabelResId: 0x7F010000,
      packageName: 'site.abidstore.axmldemo',
      versionName: '2.1.4',
      versionCode: 214,
      minSdk: 24,
      targetSdk: 35,
      permissions: const [
        'android.permission.INTERNET',
        'android.permission.POST_NOTIFICATIONS',
      ],
    );
    final arscBytes = _buildTestResourcesArsc(
      packageId: 0x7F,
      typeId: 1,
      appLabel: 'Abid AXML Demo',
    );

    final archive = Archive()
      ..addFile(ArchiveFile('AndroidManifest.xml', manifestBytes.length, manifestBytes))
      ..addFile(ArchiveFile('resources.arsc', arscBytes.length, arscBytes));

    final zipBytes = ZipEncoder().encode(archive);
    final apkFile = File('${tempDir.path}/demo_app.apk');
    await apkFile.writeAsBytes(zipBytes);

    final result = await parser.parseFile(
      fileName: 'demo_app.apk',
      filePath: apkFile.path,
    );

    expect(result.appName.isExtracted, isTrue);
    expect(result.appName.value, 'Abid AXML Demo');
    expect(result.packageName.value, 'site.abidstore.axmldemo');
    expect(result.versionName.value, '2.1.4');
    expect(result.versionCode.value, 214);
    expect(result.minSdk.value, 24);
    expect(result.targetSdk.value, 35);
    expect(result.permissions, [
      'android.permission.INTERNET',
      'android.permission.POST_NOTIFICATIONS',
    ]);
  });

  test('parses protobuf AAB bundle manifest and resources.pb when present, or real aapt2 output', () async {
    final protoManifest = _buildTestProtoManifest(
      packageName: 'site.abidstore.aabdemo',
      versionName: '4.0.1',
      versionCode: 401,
      minSdk: 26,
      targetSdk: 36,
      appLabelRefId: 0x7F010000,
      permissions: const ['android.permission.CAMERA'],
    );
    final protoResources = _buildTestProtoResources(
      appLabel: 'Abid Bundle Demo',
    );

    final archive = Archive()
      ..addFile(
        ArchiveFile(
          'base/manifest/AndroidManifest.xml',
          protoManifest.length,
          protoManifest,
        ),
      )
      ..addFile(
        ArchiveFile(
          'base/resources.pb',
          protoResources.length,
          protoResources,
        ),
      );
    final aabFile = File('${tempDir.path}/demo_bundle.aab');
    await aabFile.writeAsBytes(ZipEncoder().encode(archive));

    final result = await parser.parseFile(
      fileName: 'demo_bundle.aab',
      filePath: aabFile.path,
    );

    expect(result.isBundle, isTrue);
    expect(result.appName.value, 'Abid Bundle Demo');
    expect(result.packageName.value, 'site.abidstore.aabdemo');
    expect(result.versionName.value, '4.0.1');
    expect(result.versionCode.value, 401);
    expect(result.minSdk.value, 26);
    expect(result.targetSdk.value, 36);
    expect(result.permissions, ['android.permission.CAMERA']);
  });

  test('marks unresolved or missing metadata honestly without inventing values', () async {
    // Manifest with @0x7f010000 reference and NO resources.arsc, plus no uses-sdk
    final manifestBytes = _buildTestAxmlManifest(
      appLabelResId: 0x7F010000,
      packageName: 'site.abidstore.minimal',
      versionName: '1.0.0',
      versionCode: null,
      minSdk: null,
      targetSdk: null,
      permissions: const [],
    );

    final archive = Archive()
      ..addFile(ArchiveFile('AndroidManifest.xml', manifestBytes.length, manifestBytes));
    final apkFile = File('${tempDir.path}/minimal.apk');
    await apkFile.writeAsBytes(ZipEncoder().encode(archive));

    final result = await parser.parseFile(
      fileName: 'minimal.apk',
      filePath: apkFile.path,
    );

    expect(result.packageName.value, 'site.abidstore.minimal');
    expect(result.appName.isExtracted, isFalse);
    expect(result.appName.status, MetadataFieldStatus.notAvailable);
    expect(result.versionCode.status, MetadataFieldStatus.notAvailable);
    expect(result.minSdk.status, MetadataFieldStatus.notAvailable);
    expect(result.targetSdk.status, MetadataFieldStatus.notAvailable);
    expect(result.warnings, isNotEmpty);
  });

  test('handles malformed APK/AAB files cleanly with FormatException', () async {
    final badFile = File('${tempDir.path}/corrupt.apk');
    await badFile.writeAsBytes([1, 2, 3, 4, 5, 6]);

    expect(
      () => parser.parseFile(fileName: 'corrupt.apk', filePath: badFile.path),
      throwsFormatException,
    );

    final emptyZip = File('${tempDir.path}/no_manifest.apk');
    final archive = Archive()..addFile(ArchiveFile('classes.dex', 3, [1, 2, 3]));
    await emptyZip.writeAsBytes(ZipEncoder().encode(archive));

    expect(
      () => parser.parseFile(
        fileName: 'no_manifest.apk',
        filePath: emptyZip.path,
      ),
      throwsFormatException,
    );
  });
}

// -----------------------------------------------------------------------------
// Minimal deterministic binary AXML / ARSC / Protobuf test builders
// -----------------------------------------------------------------------------

Uint8List _buildTestAxmlManifest({
  required int appLabelResId,
  required String packageName,
  required String versionName,
  required int? versionCode,
  required int? minSdk,
  required int? targetSdk,
  required List<String> permissions,
}) {
  // Fixed string pool order matching resourceMap entries at the start
  final strings = <String>[
    'label', // 0 -> 0x01010001
    'name', // 1 -> 0x01010003
    'minSdkVersion', // 2 -> 0x0101020c
    'versionCode', // 3 -> 0x0101021b
    'versionName', // 4 -> 0x0101021c
    'targetSdkVersion', // 5 -> 0x01010270
    'package', // 6
    'manifest', // 7
    'uses-sdk', // 8
    'uses-permission', // 9
    'application', // 10
    'http://schemas.android.com/apk/res/android', // 11
    packageName, // 12
    versionName, // 13
    ...permissions, // 14+
  ];

  final resMapIds = [
    0x01010001,
    0x01010003,
    0x0101020c,
    0x0101021b,
    0x0101021c,
    0x01010270,
  ];

  final stringPoolChunk = _encodeUtf8StringPool(strings);
  final resMapChunk = _encodeResourceMap(resMapIds);

  final chunks = BytesBuilder()
    ..add(stringPoolChunk)
    ..add(resMapChunk);

  // <manifest>
  final manifestAttrs = <_AxmlAttr>[
    _AxmlAttr(nsIdx: -1, nameIdx: 6, rawIdx: 12, valType: 0x03, valData: 12),
    _AxmlAttr(nsIdx: 11, nameIdx: 4, rawIdx: 13, valType: 0x03, valData: 13),
    if (versionCode != null)
      _AxmlAttr(
        nsIdx: 11,
        nameIdx: 3,
        rawIdx: -1,
        valType: 0x10,
        valData: versionCode,
      ),
  ];
  chunks.add(_encodeStartElement(nameIdx: 7, attrs: manifestAttrs));

  // <uses-sdk>
  if (minSdk != null || targetSdk != null) {
    final sdkAttrs = <_AxmlAttr>[
      if (minSdk != null)
        _AxmlAttr(
          nsIdx: 11,
          nameIdx: 2,
          rawIdx: -1,
          valType: 0x10,
          valData: minSdk,
        ),
      if (targetSdk != null)
        _AxmlAttr(
          nsIdx: 11,
          nameIdx: 5,
          rawIdx: -1,
          valType: 0x10,
          valData: targetSdk,
        ),
    ];
    chunks.add(_encodeStartElement(nameIdx: 8, attrs: sdkAttrs));
  }

  // <uses-permission>
  for (var i = 0; i < permissions.length; i++) {
    final permIdx = 14 + i;
    chunks.add(
      _encodeStartElement(
        nameIdx: 9,
        attrs: [
          _AxmlAttr(
            nsIdx: 11,
            nameIdx: 1,
            rawIdx: permIdx,
            valType: 0x03,
            valData: permIdx,
          ),
        ],
      ),
    );
  }

  // <application android:label="@0x7f010000">
  chunks.add(
    _encodeStartElement(
      nameIdx: 10,
      attrs: [
        _AxmlAttr(
          nsIdx: 11,
          nameIdx: 0,
          rawIdx: -1,
          valType: 0x01,
          valData: appLabelResId,
        ),
      ],
    ),
  );

  final body = chunks.toBytes();
  final totalSize = 8 + body.length;
  final out = ByteData(totalSize);
  out.setUint16(0, 0x0003, Endian.little);
  out.setUint16(2, 8, Endian.little);
  out.setUint32(4, totalSize, Endian.little);
  final result = Uint8List(totalSize);
  result.setRange(0, 8, out.buffer.asUint8List());
  result.setRange(8, totalSize, body);
  return result;
}

class _AxmlAttr {
  const _AxmlAttr({
    required this.nsIdx,
    required this.nameIdx,
    required this.rawIdx,
    required this.valType,
    required this.valData,
  });

  final int nsIdx;
  final int nameIdx;
  final int rawIdx;
  final int valType;
  final int valData;
}

Uint8List _encodeUtf8StringPool(List<String> strings) {
  final offsets = <int>[];
  final strData = BytesBuilder();
  for (final s in strings) {
    offsets.add(strData.length);
    final utf8Bytes = utf8.encode(s);
    strData.addByte(s.length & 0x7F);
    strData.addByte(utf8Bytes.length & 0x7F);
    strData.add(utf8Bytes);
    strData.addByte(0);
  }
  while (strData.length % 4 != 0) {
    strData.addByte(0);
  }
  final headerSize = 28;
  final stringsStart = headerSize + strings.length * 4;
  final chunkSize = stringsStart + strData.length;
  final bd = ByteData(chunkSize);
  bd.setUint16(0, 0x0001, Endian.little);
  bd.setUint16(2, headerSize, Endian.little);
  bd.setUint32(4, chunkSize, Endian.little);
  bd.setUint32(8, strings.length, Endian.little);
  bd.setUint32(12, 0, Endian.little);
  bd.setUint32(16, 0x00000100, Endian.little); // UTF-8
  bd.setUint32(20, stringsStart, Endian.little);
  bd.setUint32(24, 0, Endian.little);
  for (var i = 0; i < offsets.length; i++) {
    bd.setUint32(28 + i * 4, offsets[i], Endian.little);
  }
  final out = bd.buffer.asUint8List();
  out.setRange(stringsStart, chunkSize, strData.toBytes());
  return out;
}

Uint8List _encodeResourceMap(List<int> ids) {
  final chunkSize = 8 + ids.length * 4;
  final bd = ByteData(chunkSize);
  bd.setUint16(0, 0x0180, Endian.little);
  bd.setUint16(2, 8, Endian.little);
  bd.setUint32(4, chunkSize, Endian.little);
  for (var i = 0; i < ids.length; i++) {
    bd.setUint32(8 + i * 4, ids[i], Endian.little);
  }
  return bd.buffer.asUint8List();
}

Uint8List _encodeStartElement({
  required int nameIdx,
  required List<_AxmlAttr> attrs,
}) {
  final headerSize = 16;
  final extSize = 20;
  final chunkSize = headerSize + extSize + attrs.length * 20;
  final bd = ByteData(chunkSize);
  bd.setUint16(0, 0x0102, Endian.little);
  bd.setUint16(2, headerSize, Endian.little);
  bd.setUint32(4, chunkSize, Endian.little);
  bd.setUint32(8, 1, Endian.little); // line
  bd.setInt32(12, -1, Endian.little); // comment

  bd.setInt32(16, -1, Endian.little); // ns
  bd.setInt32(20, nameIdx, Endian.little);
  bd.setUint16(24, 20, Endian.little); // attrStart
  bd.setUint16(26, 20, Endian.little); // attrSize
  bd.setUint16(28, attrs.length, Endian.little);

  for (var i = 0; i < attrs.length; i++) {
    final a = attrs[i];
    final off = 36 + i * 20;
    bd.setInt32(off, a.nsIdx, Endian.little);
    bd.setInt32(off + 4, a.nameIdx, Endian.little);
    bd.setInt32(off + 8, a.rawIdx, Endian.little);
    bd.setUint16(off + 12, 8, Endian.little);
    bd.setUint8(off + 14, 0);
    bd.setUint8(off + 15, a.valType);
    bd.setUint32(off + 16, a.valData, Endian.little);
  }
  return bd.buffer.asUint8List();
}

Uint8List _buildTestResourcesArsc({
  required int packageId,
  required int typeId,
  required String appLabel,
}) {
  final globalPool = _encodeUtf8StringPool([appLabel]);

  // ResTable_type chunk with 1 entry (index 0)
  final typeHeaderSize = 36;
  final entriesStart = typeHeaderSize + 4; // 1 entry offset
  final entryBytes = ByteData(16);
  entryBytes.setUint16(0, 8, Endian.little); // ResTable_entry size
  entryBytes.setUint16(2, 0, Endian.little); // non-complex
  entryBytes.setInt32(4, 0, Endian.little); // key
  entryBytes.setUint16(8, 8, Endian.little); // Res_value size
  entryBytes.setUint8(10, 0);
  entryBytes.setUint8(11, 0x03); // TYPE_STRING
  entryBytes.setUint32(12, 0, Endian.little); // string pool index 0

  final typeChunkSize = entriesStart + 16;
  final typeBd = ByteData(typeChunkSize);
  typeBd.setUint16(0, 0x0201, Endian.little);
  typeBd.setUint16(2, typeHeaderSize, Endian.little);
  typeBd.setUint32(4, typeChunkSize, Endian.little);
  typeBd.setUint8(8, typeId);
  typeBd.setUint8(9, 0);
  typeBd.setUint32(12, 1, Endian.little); // entryCount
  typeBd.setUint32(16, entriesStart, Endian.little);
  typeBd.setUint32(20, 16, Endian.little); // ResTable_config size
  typeBd.setUint32(typeHeaderSize, 0, Endian.little); // entry 0 offset
  final typeBytes = typeBd.buffer.asUint8List();
  typeBytes.setRange(entriesStart, typeChunkSize, entryBytes.buffer.asUint8List());

  // ResTable_package chunk
  const pkgHeaderSize = 288;
  final pkgChunkSize = pkgHeaderSize + typeChunkSize;
  final pkgBd = ByteData(pkgChunkSize);
  pkgBd.setUint16(0, 0x0200, Endian.little);
  pkgBd.setUint16(2, pkgHeaderSize, Endian.little);
  pkgBd.setUint32(4, pkgChunkSize, Endian.little);
  pkgBd.setUint32(8, packageId, Endian.little);
  final pkgBytes = pkgBd.buffer.asUint8List();
  pkgBytes.setRange(pkgHeaderSize, pkgChunkSize, typeBytes);

  // ResTable root chunk
  const rootHeaderSize = 12;
  final totalSize = rootHeaderSize + globalPool.length + pkgChunkSize;
  final rootBd = ByteData(totalSize);
  rootBd.setUint16(0, 0x0002, Endian.little);
  rootBd.setUint16(2, rootHeaderSize, Endian.little);
  rootBd.setUint32(4, totalSize, Endian.little);
  rootBd.setUint32(8, 1, Endian.little); // packageCount
  final out = rootBd.buffer.asUint8List();
  out.setRange(rootHeaderSize, rootHeaderSize + globalPool.length, globalPool);
  out.setRange(rootHeaderSize + globalPool.length, totalSize, pkgBytes);
  return out;
}

// Minimal AAPT2 Protobuf builders matching aapt.pb.XmlNode and ResourceTable
Uint8List _pbVarint(int v) {
  final out = BytesBuilder();
  var val = v;
  while (val >= 0x80) {
    out.addByte((val & 0x7F) | 0x80);
    val >>= 7;
  }
  out.addByte(val);
  return out.toBytes();
}

Uint8List _pbTagBytes(int field, List<int> data) {
  return (BytesBuilder()
        ..add(_pbVarint((field << 3) | 2))
        ..add(_pbVarint(data.length))
        ..add(data))
      .toBytes();
}

Uint8List _pbTagStr(int field, String s) => _pbTagBytes(field, utf8.encode(s));

Uint8List _pbTagInt(int field, int v) {
  return (BytesBuilder()
        ..add(_pbVarint((field << 3) | 0))
        ..add(_pbVarint(v)))
      .toBytes();
}

Uint8List _pbAttr(String name, String value, {int? intVal, int? refId}) {
  final b = BytesBuilder()
    ..add(_pbTagStr(2, name))
    ..add(_pbTagStr(3, value));
  if (intVal != null) {
    final prim = _pbTagInt(6, intVal);
    final item = _pbTagBytes(7, prim);
    b.add(_pbTagBytes(6, item));
  } else if (refId != null) {
    final ref = (BytesBuilder()
          ..add(_pbTagInt(2, refId))
          ..add(_pbTagStr(3, 'string/app_name')))
        .toBytes();
    final item = _pbTagBytes(1, ref);
    b.add(_pbTagBytes(6, item));
  }
  return _pbTagBytes(4, b.toBytes());
}

Uint8List _pbNodeElem(String tagName, List<Uint8List> attrs, [List<Uint8List> children = const []]) {
  final el = BytesBuilder()..add(_pbTagStr(3, tagName));
  for (final a in attrs) {
    el.add(a);
  }
  for (final c in children) {
    el.add(_pbTagBytes(5, c));
  }
  return _pbTagBytes(1, el.toBytes());
}

Uint8List _buildTestProtoManifest({
  required String packageName,
  required String versionName,
  required int versionCode,
  required int minSdk,
  required int targetSdk,
  required int appLabelRefId,
  required List<String> permissions,
}) {
  final usesSdk = _pbNodeElem('uses-sdk', [
    _pbAttr('minSdkVersion', '$minSdk', intVal: minSdk),
    _pbAttr('targetSdkVersion', '$targetSdk', intVal: targetSdk),
  ]);
  final permNodes = permissions
      .map((p) => _pbNodeElem('uses-permission', [_pbAttr('name', p)]))
      .toList();
  final appNode = _pbNodeElem('application', [
    _pbAttr('label', '@string/app_name', refId: appLabelRefId),
  ]);

  return _pbNodeElem(
    'manifest',
    [
      _pbAttr('package', packageName),
      _pbAttr('versionCode', '$versionCode', intVal: versionCode),
      _pbAttr('versionName', versionName),
    ],
    [usesSdk, ...permNodes, appNode],
  );
}

Uint8List _buildTestProtoResources({required String appLabel}) {
  final strMsg = _pbTagStr(1, appLabel);
  final itemMsg = _pbTagBytes(2, strMsg);
  final valueMsg = _pbTagBytes(4, itemMsg);
  final cvMsg = _pbTagBytes(2, valueMsg);
  final entryMsg = (BytesBuilder()
        ..add(_pbTagBytes(1, _pbTagInt(1, 0)))
        ..add(_pbTagStr(2, 'app_name'))
        ..add(_pbTagBytes(6, cvMsg)))
      .toBytes();
  final typeMsg = (BytesBuilder()
        ..add(_pbTagBytes(1, _pbTagInt(1, 1)))
        ..add(_pbTagStr(2, 'string'))
        ..add(_pbTagBytes(3, entryMsg)))
      .toBytes();
  final pkgMsg = (BytesBuilder()
        ..add(_pbTagBytes(1, _pbTagInt(1, 0x7F)))
        ..add(_pbTagBytes(3, typeMsg)))
      .toBytes();
  return _pbTagBytes(2, pkgMsg);
}

