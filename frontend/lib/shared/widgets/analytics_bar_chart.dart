import 'package:flutter/material.dart';

import '../../app/theme/scwms_theme.dart';
import 'section_card.dart';

class AnalyticsBarPoint {
  const AnalyticsBarPoint({
    required this.label,
    required this.value,
    required this.formattedValue,
    this.color = ScwmsColors.primary,
  });

  final String label;
  final double value;
  final String formattedValue;
  final Color color;
}

/// Real-data horizontal bar chart card driven exclusively by live backend metrics.
class AnalyticsBarChartCard extends StatelessWidget {
  const AnalyticsBarChartCard({
    super.key,
    required this.title,
    required this.points,
    this.subtitle,
    this.emptyMessage = 'No live metrics available for this period.',
  });

  final String title;
  final String? subtitle;
  final List<AnalyticsBarPoint> points;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final maxVal = points.fold<double>(
      0,
      (prev, p) => p.value > prev ? p.value : prev,
    );

    return SectionCard(
      title: title,
      footerNote: subtitle,
      padding: const EdgeInsets.all(20),
      child:
          points.isEmpty
              ? Text(
                emptyMessage,
                style: const TextStyle(
                  fontSize: 13,
                  color: ScwmsColors.textSecondary,
                ),
              )
              : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < points.length; i++) ...[
                    if (i > 0) const SizedBox(height: 14),
                    _BarRow(point: points[i], maxVal: maxVal),
                  ],
                ],
              ),
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({required this.point, required this.maxVal});

  final AnalyticsBarPoint point;
  final double maxVal;

  @override
  Widget build(BuildContext context) {
    final ratio = maxVal <= 0 ? 0.0 : (point.value / maxVal).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                point.label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              point.formattedValue,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 10,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: ScwmsColors.neutralBg),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: ratio == 0 ? 0.02 : ratio,
                  child: ColoredBox(color: point.color),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
