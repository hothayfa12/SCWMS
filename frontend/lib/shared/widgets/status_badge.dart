import 'package:flutter/material.dart';

import '../../app/theme/scwms_theme.dart';

enum BadgeTone { neutral, amber, green, red, purple, blue, indigo }

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.tone});

  final String label;
  final BadgeTone tone;

  factory StatusBadge.fromStatus(String rawStatus) {
    final normalized = rawStatus.trim().toUpperCase().replaceAll(' ', '_');
    return switch (normalized) {
      'DRAFT' || 'CANCELLED' || 'INACTIVE' => StatusBadge(
        label: _humanize(normalized),
        tone: BadgeTone.neutral,
      ),
      'PENDING_APPROVAL' ||
      'LOW_STOCK' ||
      'PREPARING' ||
      'PENDING_PREPARATION' => StatusBadge(
        label: _humanize(normalized),
        tone: BadgeTone.amber,
      ),
      'APPROVED' ||
      'RECEIVED' ||
      'COMPLETED' ||
      'DELIVERED' ||
      'IN_STOCK' ||
      'ACTIVE' => StatusBadge(
        label: _humanize(normalized),
        tone: BadgeTone.green,
      ),
      'REJECTED' || 'OUT_OF_STOCK' || 'OVERDUE' => StatusBadge(
        label: _humanize(normalized),
        tone: BadgeTone.red,
      ),
      'AWAITING_CONFIRMATION' || 'RESERVED' => StatusBadge(
        label: _humanize(normalized),
        tone: BadgeTone.purple,
      ),
      'PARTIALLY_RECEIVED' => StatusBadge(
        label: _humanize(normalized),
        tone: BadgeTone.indigo,
      ),
      'IN_TRANSIT' || 'CONFIRMED' || 'CONFIRMED_IN_TRANSIT' => StatusBadge(
        label:
            normalized == 'CONFIRMED_IN_TRANSIT'
                ? 'Confirmed / In Transit'
                : _humanize(normalized),
        tone: BadgeTone.blue,
      ),
      _ => StatusBadge(label: rawStatus, tone: BadgeTone.neutral),
    };
  }

  static String _humanize(String s) {
    return s
        .split('_')
        .where((e) => e.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      BadgeTone.neutral => (ScwmsColors.neutralBg, ScwmsColors.neutralFg),
      BadgeTone.amber => (ScwmsColors.warningBg, ScwmsColors.warningFg),
      BadgeTone.green => (ScwmsColors.successBg, ScwmsColors.successFg),
      BadgeTone.red => (ScwmsColors.errorBg, ScwmsColors.errorFg),
      BadgeTone.purple => (ScwmsColors.purpleBg, ScwmsColors.purpleFg),
      BadgeTone.blue => (ScwmsColors.infoBg, ScwmsColors.infoFg),
      BadgeTone.indigo => (ScwmsColors.indigoBg, ScwmsColors.indigoFg),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          height: 1.2,
        ),
      ),
    );
  }
}
