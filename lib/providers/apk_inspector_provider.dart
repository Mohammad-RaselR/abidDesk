import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../models/apk_metadata.dart';
import '../../services/apk_parser_service.dart';

/// State manager for local APK/AAB inspection.
class ApkInspectorProvider extends ChangeNotifier {
  ApkInspectorProvider(this._parser);

  final ApkParserService _parser;

  bool _isInspecting = false;
  ApkMetadata? _lastResult;
  String? _errorMessage;

  bool get isInspecting => _isInspecting;
  ApkMetadata? get lastResult => _lastResult;
  String? get errorMessage => _errorMessage;

  /// Prompts the user to pick a local `.apk` or `.aab` file and parses it locally.
  Future<ApkMetadata?> pickAndInspectFile() async {
    _errorMessage = null;
    notifyListeners();

    try {
      // Android SAF document pickers often lack MIME mapping for `.aab`,
      // so use FileType.any on Android and validate extension explicitly.
      final useCustom = !Platform.isAndroid;
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Select APK or AAB File',
        type: useCustom ? FileType.custom : FileType.any,
        allowedExtensions: useCustom ? const ['apk', 'aab'] : null,
      );

      if (picked == null) {
        return null;
      }

      Uint8List? fallbackBytes;
      if (picked.path == null || picked.path!.trim().isEmpty) {
        fallbackBytes = await picked.readAsBytes();
      }

      return await inspectFile(
        fileName: picked.name,
        filePath: picked.path,
        fallbackBytes: fallbackBytes,
      );
    } catch (e) {
      _errorMessage = 'File selection failed: $e';
      notifyListeners();
      return null;
    }
  }

  /// Parses an explicitly provided `.apk` or `.aab` file on device storage.
  Future<ApkMetadata?> inspectFile({
    required String fileName,
    String? filePath,
    Uint8List? fallbackBytes,
  }) async {
    _isInspecting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _parser.parseFile(
        fileName: fileName,
        filePath: filePath,
        fallbackBytes: fallbackBytes,
      );
      _lastResult = result;
      return result;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('FormatException: ', '');
      return null;
    } finally {
      _isInspecting = false;
      notifyListeners();
    }
  }

  void clearResult() {
    _lastResult = null;
    _errorMessage = null;
    notifyListeners();
  }
}
