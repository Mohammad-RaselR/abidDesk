/// Input validation helpers enforcing AbidDesk data integrity rules.
abstract final class Validators {
  /// Android package name rules:
  /// - At least two dot-separated segments (e.g. `com.example.app`)
  /// - Each segment starts with a letter `[a-zA-Z]`
  /// - Subsequent characters in a segment are alphanumeric or underscore
  static final RegExp _androidPackageRegex = RegExp(
    r'^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$',
  );

  static String? validateRequired(String? value, String fieldLabel) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldLabel cannot be empty.';
    }
    return null;
  }

  static String? validatePackageName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Package name cannot be empty.';
    }
    if (trimmed.length > 150) {
      return 'Package name is too long (max 150 characters).';
    }
    if (!_androidPackageRegex.hasMatch(trimmed)) {
      return 'Enter a valid Android package name (e.g., com.example.app).';
    }
    return null;
  }

  static String? validateVersionName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Version name cannot be empty.';
    }
    if (trimmed.contains(RegExp(r'[\r\n]'))) {
      return 'Version name must be a single line.';
    }
    return null;
  }

  static String? validateOptionalVersionCode(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed <= 0) {
      return 'Version code must be a positive integer.';
    }
    return null;
  }

  static String? validateFileSizeMb(String? value, {bool required = false}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return required ? 'File size cannot be empty.' : null;
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) {
      return 'Enter a valid numeric file size in MB.';
    }
    if (parsed < 0) {
      return 'File size cannot be negative.';
    }
    return null;
  }

  static String? validateHttpUrl(String? value, {bool required = false}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return required ? 'Download URL is required.' : null;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.trim().isEmpty ||
        !uri.host.contains('.')) {
      return 'Enter a valid HTTP or HTTPS URL (e.g., https://abidstore.site/app.apk).';
    }
    if (trimmed.contains(' ')) {
      return 'URL cannot contain spaces.';
    }
    return null;
  }

  static String? validateWebsiteUrl(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Website address cannot be empty.';
    }
    final normalized =
        trimmed.startsWith('http://') || trimmed.startsWith('https://')
            ? trimmed
            : 'https://$trimmed';
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty || !uri.host.contains('.')) {
      return 'Enter a valid website address (e.g., https://abidstore.site).';
    }
    return null;
  }

  static String normalizeWebsiteUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'https://abidstore.site';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed.endsWith('/')
          ? trimmed.substring(0, trimmed.length - 1)
          : trimmed;
    }
    final cleaned = trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    return 'https://$cleaned';
  }

  static bool isValidHttpUrl(String url) =>
      validateHttpUrl(url, required: true) == null;

  static bool isValidPackageName(String pkg) =>
      validatePackageName(pkg) == null;
}

