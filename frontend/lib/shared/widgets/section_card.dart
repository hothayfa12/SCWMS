import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/scwms_theme.dart';
import '../../core/config/ui_preferences.dart';

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.badge,
    this.actionLabel,
    this.onAction,
    this.footerNote,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final Widget child;
  final Widget? badge;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? footerNote;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ScwmsColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ScwmsColors.borderOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: ScwmsColors.textPrimaryOf(context),
                        ),
                      ),
                      if (badge != null) badge!,
                    ],
                  ),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(
                      foregroundColor: ScwmsColors.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      actionLabel!,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(padding: padding, child: child),
          if (footerNote != null) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Text(
                footerNote!,
                style: TextStyle(
                  fontSize: 12,
                  color: ScwmsColors.textSecondaryOf(context),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Horizontally scrollable enterprise table wrapper that prevents viewport blowout
/// on 1280px, 1024px, and narrower screens while keeping full width on 1440px+.
/// Also applies the live [tableDensityProvider] row spacing across all tables.
class EnterpriseTableContainer extends ConsumerWidget {
  const EnterpriseTableContainer({
    super.key,
    required this.minWidth,
    required this.child,
  });

  final double minWidth;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final density = ref.watch(tableDensityProvider);
    final isCompact = density == TableDensity.compact;

    return LayoutBuilder(
      builder: (context, constraints) {
        final targetMin =
            constraints.maxWidth > minWidth ? constraints.maxWidth : minWidth;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: targetMin),
            child: DataTableTheme(
              data: DataTableThemeData(
                headingRowHeight: isCompact ? 38 : 46,
                dataRowMinHeight: isCompact ? 38 : 50,
                dataRowMaxHeight: isCompact ? 44 : 58,
                headingRowColor: WidgetStatePropertyAll(
                  ScwmsColors.tableHeaderOf(context),
                ),
                headingTextStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ScwmsColors.textSecondaryOf(context),
                ),
                dataTextStyle: TextStyle(
                  fontSize: 13.5,
                  color: ScwmsColors.textPrimaryOf(context),
                ),
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
