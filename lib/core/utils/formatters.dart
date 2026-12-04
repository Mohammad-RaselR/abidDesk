import 'package:intl/intl.dart';

/// Shared date, file size, and permission formatting helpers.
abstract final class Formatters {
  static final DateFormat _dateTimeFmt = DateFormat('MMM d, yyyy • HH:mm');
  static final DateFormat _dateOnlyFmt = DateFormat('MMM d, yyyy');
  static final DateFormat _fileStampFmt = DateFormat('yyyyMMdd_HHmmss');

  static String formatDateTime(DateTime dt) =>
      _dateTimeFmt.format(dt.toLocal());

  static String formatDate(DateTime dt) => _dateOnlyFmt.format(dt.toLocal());

  static String formatFileTimestamp(DateTime dt) =>
      _fileStampFmt.format(dt.toLocal());

  static String formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return formatDate(dt);
  }

  /// Formats a size stored in MB cleanly (`25.4 MB`, `820 KB`, `0 MB`).
  static String formatSizeMb(double sizeMb) {
    if (sizeMb <= 0) return '0 MB';
    if (sizeMb < 1) {
      final kb = (sizeMb * 1024).round();
      return '$kb KB';
    }
    final fixed = sizeMb >= 100
        ? sizeMb.toStringAsFixed(1)
        : sizeMb.toStringAsFixed(2);
    return '${_trimTrailingZeros(fixed)} MB';
  }

  /// Formats raw byte count into human-readable MB/KB string.
  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    final mb = bytes / (1024 * 1024);
    return '${_trimTrailingZeros(mb.toStringAsFixed(2))} MB';
  }

  static double bytesToMb(int bytes) => bytes / (1024 * 1024);

  static String _trimTrailingZeros(String s) {
    if (!s.contains('.')) return s;
    return s.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  /// Extracts readable short name from an Android permission string.
  /// e.g. `android.permission.POST_NOTIFICATIONS` -> `POST_NOTIFICATIONS`
  static String shortPermissionName(String permission) {
    const prefix = 'android.permission.';
    if (permission.startsWith(prefix)) {
      return permission.substring(prefix.length);
    }
    return permission;
  }

  /// Maps Android API levels to readable Android version labels when known.
  static String formatSdkLevel(int apiLevel) {
    const map = <int, String>{
      21: '5.0 Lollipop',
      22: '5.1 Lollipop',
      23: '6.0 Marshmallow',
      24: '7.0 Nougat',
      25: '7.1 Nougat',
      26: '8.0 Oreo',
      27: '8.1 Oreo',
      28: '9 Pie',
      29: '10',
      30: '11',
      31: '12',
      32: '12L',
      33: '13',
      34: '14',
      35: '15',
      36: '16',
    };
    final label = map[apiLevel];
    return label == null ? 'API $apiLevel' : 'API $apiLevel (Android $label)';
  }
}

