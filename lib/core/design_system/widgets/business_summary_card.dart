import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../tokens.dart';
import '../typography.dart';
import 'surfaces.dart';

/// Shared hero summary for role dashboards.
class BusinessSummaryCard extends StatelessWidget {
  const BusinessSummaryCard({
    required this.title,
    required this.value,
    required this.detail,
    required this.icon,
    super.key,
  });

  final String title;
  final String value;
  final String detail;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return GradientCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onHero.withValues(alpha: 0.84),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Icon(icon, color: colors.onHero),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.numeric(
              theme.textTheme.displaySmall!.copyWith(color: colors.onHero),
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            detail,
            style: theme.textTheme.bodyMedium?.copyWith(color: colors.onHero),
          ),
        ],
      ),
    );
  }
}
