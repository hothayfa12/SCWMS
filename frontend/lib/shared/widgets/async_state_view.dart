import 'package:flutter/material.dart';

import '../../app/theme/scwms_theme.dart';

class EmptyStateBox extends StatelessWidget {
  const EmptyStateBox({
    super.key,
    required this.message,
    this.icon = Icons.inbox_outlined,
  });

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 32, color: ScwmsColors.textSecondary),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: ScwmsColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class ErrorStateBanner extends StatelessWidget {
  const ErrorStateBanner({
    super.key,
    required this.message,
    this.onRetry,
    this.code,
  });

  final String message;
  final String? code;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ScwmsColors.errorBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ScwmsColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: ScwmsColors.errorFg, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: ScwmsColors.errorFg,
                  ),
                ),
                if (code != null && code!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Error code: $code',
                    style: TextStyle(
                      fontSize: 11,
                      color: ScwmsColors.errorFg.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: ScwmsColors.errorFg,
                side: const BorderSide(color: ScwmsColors.errorFg),
              ),
              child: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }
}
