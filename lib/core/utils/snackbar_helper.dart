import 'package:flutter/material.dart';

class SnackbarHelper {
  SnackbarHelper._();

  static void showSuccess(BuildContext context, String message) {
    _show(context, message, const Color(0xFF15803D), Icons.check_circle_rounded);
  }

  static void showError(BuildContext context, String message) {
    _show(context, message, const Color(0xFFB91C1C), Icons.error_rounded);
  }

  static void showWarning(BuildContext context, String message) {
    _show(context, message, const Color(0xFFB45309), Icons.warning_rounded);
  }

  static void showInfo(BuildContext context, String message) {
    _show(context, message, const Color(0xFF1D4ED8), Icons.info_rounded);
  }

  static void _show(
    BuildContext context,
    String message,
    Color bg,
    IconData icon,
  ) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: bg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Row(
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }
}
