import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config/theme.dart';

/// A styled section header for form screens.
///
/// Displays a primary-colored leading indicator bar, a title, and an optional
/// subtitle. Used to visually separate form sections (e.g., "Personal Info",
/// "Contact Details", "Donation Preferences").
class FormSectionHeader extends StatelessWidget {
  /// The section title (e.g., "Personal Information").
  final String title;

  /// Optional subtitle for additional context.
  final String? subtitle;

  /// Optional icon displayed before the title.
  final IconData? icon;

  /// Padding around the entire header.
  final EdgeInsetsGeometry padding;

  const FormSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.padding = const EdgeInsets.only(
      left: AppTheme.spacingMD,
      right: AppTheme.spacingMD,
      top: AppTheme.spacingLG,
      bottom: AppTheme.spacingSM,
    ),
  });

  @override
  Widget build(BuildContext context) {
    final primaryColor = AppTheme.dynamicPrimary(context);

    return Padding(
      padding: padding,
      child: Row(
        children: [
          // Leading indicator bar
          Container(
            width: 3,
            height: 24,
            decoration: BoxDecoration(
              color: primaryColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: AppTheme.spacingSM),

          // Icon (optional)
          if (icon != null) ...[
            Icon(
              icon,
              size: 20,
              color: primaryColor,
            ),
            const SizedBox(width: AppTheme.spacingSM),
          ],

          // Title and subtitle
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.dynamicTextPrimary(context),
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: AppTheme.dynamicTextSecondary(context),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
