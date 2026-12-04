import '../core/constants/app_constants.dart';
import '../core/utils/formatters.dart';
import '../core/utils/validators.dart';
import '../models/app_entry.dart';
import '../models/changelog_entry.dart';

/// Validation output for custom release announcement templates.
class TemplateValidationResult {
  const TemplateValidationResult({
    required this.isValid,
    this.errorMessage,
    this.unknownPlaceholders = const [],
  });

  final bool isValid;
  final String? errorMessage;
  final List<String> unknownPlaceholders;
}

/// Offline release announcement generator for Telegram, WhatsApp, and Facebook.
class PostGeneratorService {
  static final RegExp _placeholderRegex = RegExp(r'\{[^{}\s]+\}');

  /// Validates template syntax and verifies all `{placeholder}` tokens are supported.
  TemplateValidationResult validateTemplate(String templateText) {
    if (templateText.trim().isEmpty) {
      return const TemplateValidationResult(
        isValid: false,
        errorMessage: 'Template cannot be empty.',
      );
    }

    // Check balanced curly braces
    var depth = 0;
    for (var i = 0; i < templateText.length; i++) {
      final ch = templateText[i];
      if (ch == '{') {
        depth++;
        if (depth > 1) {
          return const TemplateValidationResult(
            isValid: false,
            errorMessage: 'Nested "{" braces are not allowed in templates.',
          );
        }
      } else if (ch == '}') {
        depth--;
        if (depth < 0) {
          return const TemplateValidationResult(
            isValid: false,
            errorMessage: 'Unmatched "}" brace found in template.',
          );
        }
      }
    }
    if (depth != 0) {
      return const TemplateValidationResult(
        isValid: false,
        errorMessage: 'Unclosed "{" placeholder found in template.',
      );
    }

    final unknown = <String>[];
    for (final match in _placeholderRegex.allMatches(templateText)) {
      final token = match.group(0)!;
      if (!AppConstants.supportedPlaceholders.contains(token) &&
          !unknown.contains(token)) {
        unknown.add(token);
      }
    }

    if (unknown.isNotEmpty) {
      return TemplateValidationResult(
        isValid: false,
        unknownPlaceholders: unknown,
        errorMessage: 'Unsupported placeholder(s): ${unknown.join(', ')}',
      );
    }

    return const TemplateValidationResult(isValid: true);
  }

  /// Generates a formatted post for [app] using [templateText].
  String generatePost({
    required AppEntry app,
    required String templateText,
    required String websiteUrl,
    ChangelogEntry? latestChangelog,
  }) {
    final normalizedWebsite = Validators.normalizeWebsiteUrl(websiteUrl);

    final rawChangelog = (latestChangelog?.releaseNotes.trim().isNotEmpty ?? false)
        ? latestChangelog!.releaseNotes.trim()
        : app.releaseNotes.trim();
    final changelog = rawChangelog.isNotEmpty
        ? rawChangelog
        : '• General stability and performance improvements';

    final description = app.shortDescription.trim().isNotEmpty
        ? app.shortDescription.trim()
        : 'Android application release hosted on ${AppConstants.websiteHost}.';

    final versionCodeText =
        app.versionCode != null ? '${app.versionCode}' : 'N/A';

    final fileSizeText = app.fileSizeMb > 0
        ? Formatters.formatSizeMb(app.fileSizeMb)
        : 'Not specified';

    final mirrorUrl = app.backupMirrorUrl.trim();

    var output = templateText;

    // Gracefully strip empty mirror sections so posts stay clean when an app
    // does not configure a backup mirror URL.
    if (mirrorUrl.isEmpty) {
      output = output
          .replaceAll(
            RegExp(r'\n?[^\n]*Mirror[^\n]*\n\{mirror_url\}\n?', caseSensitive: false),
            '\n',
          )
          .replaceAll(
            RegExp(r'\n?[^\n]*\{mirror_url\}[^\n]*\n?', caseSensitive: false),
            '\n',
          );
    }

    final replacements = <String, String>{
      '{app_name}': app.appName,
      '{version}': app.currentVersionName,
      '{version_code}': versionCodeText,
      '{file_size}': fileSizeText,
      '{package_name}': app.packageName,
      '{category}': app.category.label,
      '{description}': description,
      '{changelog}': changelog,
      '{download_url}': app.primaryDownloadUrl,
      '{mirror_url}': mirrorUrl.isNotEmpty ? mirrorUrl : 'Not available',
      '{website}': normalizedWebsite,
    };

    for (final entry in replacements.entries) {
      output = output.replaceAll(entry.key, entry.value);
    }

    // Collapse 3+ consecutive newlines caused by removed optional sections.
    output = output.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    return output;
  }
}

