import 'package:flutter/material.dart';

import '../../app/theme/scwms_theme.dart';

class ConfirmActionDialog extends StatelessWidget {
  const ConfirmActionDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmLabel = 'Confirm',
    this.destructive = false,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final bool destructive;

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    bool destructive = false,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      builder:
          (_) => ConfirmActionDialog(
            title: title,
            message: message,
            confirmLabel: confirmLabel,
            destructive: destructive,
          ),
    );
    return res == true;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: ScwmsColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ScwmsColors.borderOf(context)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: ScwmsColors.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                style: TextStyle(
                  fontSize: 14,
                  color: ScwmsColors.textSecondaryOf(context),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    style:
                        destructive
                            ? ElevatedButton.styleFrom(
                              backgroundColor: ScwmsColors.error,
                              foregroundColor: Colors.white,
                            )
                            : null,
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(confirmLabel),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PaginationBar extends StatelessWidget {
  const PaginationBar({
    super.key,
    required this.page,
    required this.totalPages,
    required this.totalElements,
    required this.itemCount,
    required this.pageSize,
    required this.entityLabel,
    required this.onPageChanged,
  });

  final int page;
  final int totalPages;
  final int totalElements;
  final int itemCount;
  final int pageSize;
  final String entityLabel;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    final start = totalElements == 0 ? 0 : (page * pageSize) + 1;
    final end = totalElements == 0 ? 0 : start + itemCount - 1;
    final safeTotalPages = totalPages < 1 ? 1 : totalPages;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          Text(
            'Showing $start–$end of $totalElements $entityLabel',
            style: TextStyle(
              fontSize: 13,
              color: ScwmsColors.textSecondaryOf(context),
            ),
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: page > 0 ? () => onPageChanged(page - 1) : null,
                child: const Text('Previous'),
              ),
              Text(
                'Page ${page + 1} of $safeTotalPages',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: ScwmsColors.textPrimaryOf(context),
                ),
              ),
              OutlinedButton(
                onPressed:
                    (page + 1) < safeTotalPages
                        ? () => onPageChanged(page + 1)
                        : null,
                child: const Text('Next'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
