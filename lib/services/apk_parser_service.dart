import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../models/apk_metadata.dart';
import 'aab_proto_decoder.dart';
import 'binary_xml_decoder.dart';

/// Local offline parser for `.apk` and `.aab` Android package archives.
class ApkParserService {
  Future<ApkMetadata> parseFile({
    required String fileName,
    String? filePath,
    Uint8List? fallbackBytes,
  }) async {
    final extension = _extractExtension(fileName);
    if (extension != 'apk' && extension != 'aab') {
      throw FormatException(
        'Unsupported file type ".$extension". Only .apk and .aab files are supported.',
      );
    }

    Archive archive;
    int fileSizeBytes;
    InputFileStream? fileStream;

    try {
      if (filePath != null && filePath.trim().isNotEmpty) {
        final file = File(filePath);
        if (!await file.exists()) {
          throw FileSystemException(
            'Selected file could not be accessed on device storage.',
            filePath,
          );
        }
        fileSizeBytes = await file.length();
        fileStream = InputFileStream(filePath);
        archive = ZipDecoder().decodeStream(fileStream);
      } else if (fallbackBytes != null && fallbackBytes.isNotEmpty) {
        fileSizeBytes = fallbackBytes.length;
        archive = ZipDecoder().decodeBytes(fallbackBytes);
      } else {
        throw const FileSystemException(
          'Could not access file path or readable bytes from picker.',
        );
      }

      if (archive.files.isEmpty) {
        throw const FormatException(
          'Archive is empty or not a valid ZIP-based Android package.',
        );
      }

      return extension == 'aab'
          ? _parseAabArchive(
              archive: archive,
              fileName: fileName,
              fileExtension: extension,
              filePath: filePath,
              fileSizeBytes: fileSizeBytes,
            )
          : _parseApkArchive(
              archive: archive,
              fileName: fileName,
              fileExtension: extension,
              filePath: filePath,
              fileSizeBytes: fileSizeBytes,
            );
    } on ArchiveException catch (e) {
      throw FormatException('Malformed or corrupted archive: ${e.message}');
    } finally {
      await fileStream?.close();
    }
  }

  ApkMetadata _parseApkArchive({
    required Archive archive,
    required String fileName,
    required String fileExtension,
    required String? filePath,
    required int fileSizeBytes,
  }) {
    final manifestEntry = _findArchiveFile(archive, 'AndroidManifest.xml');
    if (manifestEntry == null) {
      throw const FormatException(
        'AndroidManifest.xml was not found inside this APK archive.',
      );
    }

    final manifestBytes = _readEntryBytes(manifestEntry);
    if (manifestBytes == null || manifestBytes.isEmpty) {
      throw const FormatException('AndroidManifest.xml inside APK is empty.');
    }

    final resourcesEntry = _findArchiveFile(archive, 'resources.arsc');
    final resourcesBytes =
        resourcesEntry != null ? _readEntryBytes(resourcesEntry) : null;

    final warnings = <String>[];
    ParsedManifestData parsed;

    if (BinaryXmlDecoder.isBinaryXml(manifestBytes)) {
      parsed = BinaryXmlDecoder.parseBinaryManifest(
        manifestBytes,
        resourcesArscBytes: resourcesBytes,
      );
    } else if (_looksLikePlainXml(manifestBytes)) {
      parsed = _parsePlainTextXml(manifestBytes);
    } else {
      throw const FormatException(
        'AndroidManifest.xml format is unrecognized (not valid binary AXML or XML).',
      );
    }

    if (parsed.appName == null && parsed.appNameUnresolvedRef != null) {
      warnings.add(
        'Application label references ${parsed.appNameUnresolvedRef}, which could not be resolved from resources.arsc.',
      );
    }

    return _buildMetadata(
      fileName: fileName,
      fileExtension: fileExtension,
      filePath: filePath,
      fileSizeBytes: fileSizeBytes,
      parsed: parsed,
      warnings: warnings,
      isBundle: false,
    );
  }

  ApkMetadata _parseAabArchive({
    required Archive archive,
    required String fileName,
    required String fileExtension,
    required String? filePath,
    required int fileSizeBytes,
  }) {
    final manifestEntry =
        _findArchiveFile(archive, 'base/manifest/AndroidManifest.xml') ??
        _findArchiveFile(archive, 'AndroidManifest.xml');

    if (manifestEntry == null) {
      throw const FormatException(
        'Bundle manifest (base/manifest/AndroidManifest.xml) was not found inside this AAB archive.',
      );
    }

    final manifestBytes = _readEntryBytes(manifestEntry);
    if (manifestBytes == null || manifestBytes.isEmpty) {
      throw const FormatException('Bundle manifest inside AAB is empty.');
    }

    final resourcesPbEntry = _findArchiveFile(archive, 'base/resources.pb');
    final resourcesPbBytes =
        resourcesPbEntry != null ? _readEntryBytes(resourcesPbEntry) : null;

    final resourcesArscEntry = _findArchiveFile(archive, 'resources.arsc');
    final resourcesArscBytes =
        resourcesArscEntry != null ? _readEntryBytes(resourcesArscEntry) : null;

    final warnings = <String>[];
    ParsedManifestData parsed;

    if (BinaryXmlDecoder.isBinaryXml(manifestBytes)) {
      parsed = BinaryXmlDecoder.parseBinaryManifest(
        manifestBytes,
        resourcesArscBytes: resourcesArscBytes,
      );
    } else if (_looksLikePlainXml(manifestBytes)) {
      parsed = _parsePlainTextXml(manifestBytes);
    } else {
      try {
        parsed = AabProtoDecoder.parseProtoManifest(
          manifestBytes,
          resourcesPbBytes: resourcesPbBytes,
        );
      } catch (e) {
        return ApkMetadata(
          fileName: fileName,
          fileExtension: fileExtension,
          filePath: filePath,
          fileSizeBytes: fileSizeBytes,
          appName: const MetadataField.couldNotParse(),
          packageName: const MetadataField.couldNotParse(),
          versionName: const MetadataField.couldNotParse(),
          versionCode: const MetadataField.couldNotParse(),
          minSdk: const MetadataField.couldNotParse(),
          targetSdk: const MetadataField.couldNotParse(),
          permissions: const [],
          permissionsStatus: MetadataFieldStatus.couldNotParse,
          permissionsNote: 'Could not parse bundle manifest: $e',
          warnings: [
            'Failed to decode AAB protobuf manifest: $e',
          ],
        );
      }
    }

    if (parsed.appName == null && parsed.appNameUnresolvedRef != null) {
      warnings.add(
        'Bundle label references ${parsed.appNameUnresolvedRef}, which could not be resolved from base/resources.pb.',
      );
    }

    return _buildMetadata(
      fileName: fileName,
      fileExtension: fileExtension,
      filePath: filePath,
      fileSizeBytes: fileSizeBytes,
      parsed: parsed,
      warnings: warnings,
      isBundle: true,
    );
  }

  ApkMetadata _buildMetadata({
    required String fileName,
    required String fileExtension,
    required String? filePath,
    required int fileSizeBytes,
    required ParsedManifestData parsed,
    required List<String> warnings,
    required bool isBundle,
  }) {
    final appNameField =
        parsed.appName != null && parsed.appName!.trim().isNotEmpty
            ? MetadataField.extracted(parsed.appName!.trim())
            : MetadataField<String>.notAvailable(
                note: parsed.appNameUnresolvedRef != null
                    ? 'Not available (${parsed.appNameUnresolvedRef})'
                    : 'Not available',
              );

    final packageField =
        parsed.packageName != null && parsed.packageName!.trim().isNotEmpty
            ? MetadataField.extracted(parsed.packageName!.trim())
            : const MetadataField<String>.notAvailable();

    final versionNameField =
        parsed.versionName != null && parsed.versionName!.trim().isNotEmpty
            ? MetadataField.extracted(parsed.versionName!.trim())
            : const MetadataField<String>.notAvailable();

    final versionCodeField = parsed.versionCode != null
        ? MetadataField.extracted(parsed.versionCode!)
        : const MetadataField<int>.notAvailable();

    final minSdkField = parsed.minSdk != null
        ? MetadataField.extracted(parsed.minSdk!)
        : MetadataField<int>.notAvailable(
            note: isBundle ? 'Not available in bundle manifest' : 'Not available',
          );

    final targetSdkField = parsed.targetSdk != null
        ? MetadataField.extracted(parsed.targetSdk!)
        : MetadataField<int>.notAvailable(
            note: isBundle ? 'Not available in bundle manifest' : 'Not available',
          );

    return ApkMetadata(
      fileName: fileName,
      fileExtension: fileExtension,
      filePath: filePath,
      fileSizeBytes: fileSizeBytes,
      appName: appNameField,
      packageName: packageField,
      versionName: versionNameField,
      versionCode: versionCodeField,
      minSdk: minSdkField,
      targetSdk: targetSdkField,
      permissions: parsed.permissions,
      permissionsStatus: MetadataFieldStatus.extracted,
      warnings: warnings,
    );
  }

  ParsedManifestData _parsePlainTextXml(Uint8List bytes) {
    final text = utf8.decode(bytes, allowMalformed: true);
    final doc = XmlDocument.parse(text);
    final root = doc.rootElement;

    String? attr(XmlElement el, String localName) {
      for (final a in el.attributes) {
        if (a.localName == localName) return a.value.trim();
      }
      return null;
    }

    final pkg = attr(root, 'package');
    final versionName = attr(root, 'versionName');
    final versionCodeStr = attr(root, 'versionCode');

    int? minSdk;
    int? targetSdk;
    for (final usesSdk in root.findAllElements('uses-sdk')) {
      minSdk ??= int.tryParse(attr(usesSdk, 'minSdkVersion') ?? '');
      targetSdk ??= int.tryParse(attr(usesSdk, 'targetSdkVersion') ?? '');
    }

    final perms = <String>[];
    final seen = <String>{};
    for (final permEl in [
      ...root.findAllElements('uses-permission'),
      ...root.findAllElements('uses-permission-sdk-23'),
    ]) {
      final name = attr(permEl, 'name');
      if (name != null && name.isNotEmpty && seen.add(name)) {
        perms.add(name);
      }
    }

    String? appName;
    String? appNameRef;
    for (final appEl in root.findAllElements('application')) {
      final label = attr(appEl, 'label');
      if (label != null && label.isNotEmpty) {
        if (label.startsWith('@')) {
          appNameRef ??= label;
        } else {
          appName ??= label;
        }
      }
    }

    return ParsedManifestData(
      appName: appName,
      appNameUnresolvedRef: appNameRef,
      packageName: pkg,
      versionName: versionName,
      versionCode: versionCodeStr != null ? int.tryParse(versionCodeStr) : null,
      minSdk: minSdk,
      targetSdk: targetSdk,
      permissions: perms,
    );
  }

  ArchiveFile? _findArchiveFile(Archive archive, String targetName) {
    final lowerTarget = targetName.toLowerCase();
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final normalized = file.name.replaceAll('\\', '/').toLowerCase();
      if (normalized == lowerTarget) return file;
    }
    return null;
  }

  Uint8List? _readEntryBytes(ArchiveFile entry) {
    final content = entry.readBytes();
    return content;
  }

  bool _looksLikePlainXml(Uint8List bytes) {
    final limit = bytes.length < 64 ? bytes.length : 64;
    final prefix = utf8.decode(bytes.sublist(0, limit), allowMalformed: true).trimLeft();
    return prefix.startsWith('<');
  }

  String _extractExtension(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return '';
    return fileName.substring(dot + 1).toLowerCase();
  }
}

