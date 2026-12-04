/// Extraction status for individual APK/AAB metadata fields.
enum MetadataFieldStatus {
  extracted,
  notAvailable,
  unsupported,
  couldNotParse;

  String get fallbackLabel => switch (this) {
    MetadataFieldStatus.extracted => '',
    MetadataFieldStatus.notAvailable => 'Not available',
    MetadataFieldStatus.unsupported => 'Unsupported',
    MetadataFieldStatus.couldNotParse => 'Could not parse',
  };
}

/// Wraps a parsed metadata field along with explicit extraction confidence.
class MetadataField<T> {
  const MetadataField.extracted(this.value, {this.note})
      : status = MetadataFieldStatus.extracted;

  const MetadataField.notAvailable({this.note})
      : value = null,
        status = MetadataFieldStatus.notAvailable;

  const MetadataField.unsupported({this.note})
      : value = null,
        status = MetadataFieldStatus.unsupported;

  const MetadataField.couldNotParse({this.note})
      : value = null,
        status = MetadataFieldStatus.couldNotParse;

  final T? value;
  final MetadataFieldStatus status;
  final String? note;

  bool get isExtracted =>
      status == MetadataFieldStatus.extracted && value != null;

  String displayText([String Function(T value)? formatter]) {
    if (isExtracted) {
      final v = value as T;
      return formatter != null ? formatter(v) : v.toString();
    }
    return note ?? status.fallbackLabel;
  }
}

/// Structured result produced locally by parsing an `.apk` or `.aab` archive.
class ApkMetadata {
  const ApkMetadata({
    required this.fileName,
    required this.fileExtension,
    required this.filePath,
    required this.fileSizeBytes,
    required this.appName,
    required this.packageName,
    required this.versionName,
    required this.versionCode,
    required this.minSdk,
    required this.targetSdk,
    required this.permissions,
    required this.permissionsStatus,
    this.permissionsNote,
    this.warnings = const [],
  });

  final String fileName;
  final String fileExtension;
  final String? filePath;
  final int fileSizeBytes;
  final MetadataField<String> appName;
  final MetadataField<String> packageName;
  final MetadataField<String> versionName;
  final MetadataField<int> versionCode;
  final MetadataField<int> minSdk;
  final MetadataField<int> targetSdk;
  final List<String> permissions;
  final MetadataFieldStatus permissionsStatus;
  final String? permissionsNote;
  final List<String> warnings;

  bool get isBundle => fileExtension.toLowerCase() == 'aab';

  double get fileSizeMb => fileSizeBytes / (1024 * 1024);

  bool get hasMinimumCatalogFields =>
      packageName.isExtracted || appName.isExtracted;
}

