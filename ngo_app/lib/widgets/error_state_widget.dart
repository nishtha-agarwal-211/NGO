import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config/theme.dart';

/// A polished error-state widget for screens that failed to load.
///
/// Displays a themed error icon, title, optional description, and a retry
/// button. Uses the error color from the jewel-toned palette.
class ErrorStateWidget extends StatelessWidget {
  /// The main error message (e.g., "Failed to load members").
  final String title;

  /// Optional description providing further context about the error.
  final String? description;

  /// Optional icon override; defaults to error_outline.
  final IconData icon;

  /// Label for the retry button. Defaults to "Retry".
  final String retryLabel;

  /// Callback when the retry button is tapped.
  final VoidCallback? onRetry;

  const ErrorStateWidget({
    super.key,
    required this.title,
    this.description,
    this.icon = Icons.error_outline_rounded,
    this.retryLabel = 'Retry',
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final errorColor = AppTheme.dynamicError(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Error icon container
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: errorColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 36,
                color: errorColor,
              ),
            ),
            const SizedBox(height: AppTheme.spacingLG),

            // Title
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.dynamicTextPrimary(context),
              ),
              textAlign: TextAlign.center,
            ),

            // Description
            if (description != null) ...[
              const SizedBox(height: AppTheme.spacingSM),
              Text(
                description!,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: AppTheme.dynamicTextSecondary(context),
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
            ],

            // Retry button
            if (onRetry != null) ...[
              const SizedBox(height: AppTheme.spacingLG),
              OutlinedButton.icon(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: errorColor,
                  side: BorderSide(color: errorColor, width: 1.5),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(retryLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
