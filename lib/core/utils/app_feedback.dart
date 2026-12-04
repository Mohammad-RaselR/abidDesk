import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// User-facing snackbar and clipboard feedback helpers.
abstract final class AppFeedback {
  static void showSuccess(BuildContext context, String message) {
    _show(context, message, isError: false);
  }

  static void showError(BuildContext context, String message) {
    _show(context, message, isError: true);
  }

  static void showInfo(BuildContext context, String message) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  static Future<void> copyToClipboard(
    BuildContext context,
    String text, {
    String label = 'Text',
  }) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      showSuccess(context, '$label copied to clipboard.');
    }
  }

  static void _show(
    BuildContext context,
    String message, {
    required bool isError,
  }) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final cs = Theme.of(context).colorScheme;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: isError ? cs.error : null,
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: isError ? cs.onError : cs.inversePrimary,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: isError ? cs.onError : cs.onInverseSurface,
                ),
              ),
            ),
          ],
        ),
        duration: Duration(seconds: isError ? 4 : 3),
      ),
    );
  }
}

