import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config/theme.dart';

/// A polished empty-state widget for screens with no data.
///
/// Displays a themed icon, title, optional description, and an optional action
/// button. Uses the jewel-toned palette with subtle animations.
class EmptyStateWidget extends StatelessWidget {
  /// The icon to display in the empty state.
  final IconData icon;

  /// The main title message (e.g., "No members yet").
  final String title;

  /// Optional description text providing further context.
  final String? description;

  /// Optional action button label (e.g., "Add Member").
  final String? actionLabel;

  /// Callback when the action button is tapped.
  final VoidCallback? onAction;

  /// Optional icon for the action button.
  final IconData? actionIcon;

  const EmptyStateWidget({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.actionLabel,
    this.onAction,
    this.actionIcon,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon container with subtle background
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: isDark
                    ? AppTheme.darkPrimaryContainer
                    : AppTheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 36,
                color: AppTheme.dynamicPrimary(context),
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

            // Action button
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppTheme.spacingLG),
              ElevatedButton.icon(
                onPressed: onAction,
                icon: actionIcon != null ? Icon(actionIcon, size: 18) : const SizedBox.shrink(),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
