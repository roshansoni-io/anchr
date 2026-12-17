/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:mindful/core/enums/app_category.dart';
import 'package:mindful/core/enums/usage_type.dart';
import 'package:mindful/core/extensions/ext_int.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/models/usage_model.dart';
import 'package:mindful/ui/common/styled_text.dart';

class DefaultBarChart extends StatelessWidget {
  /// Base bar chart used for displaying app/device usage convert the [data] to percentage range from 0% - 100%
  const DefaultBarChart({
    super.key,
    required this.usageType,
    required this.selectedDay,
    required this.data,
    required this.onDayBarTap,
    this.categoryData,
    this.height = 232,
    this.width = double.infinity,
    this.padding = const EdgeInsets.symmetric(vertical: 12),
  }) : assert(
          data.length == 0 || data.length == 7,
          "Data must have 7 entries for each day of week",
        );

  final double height;
  final double width;
  final EdgeInsets padding;

  final Map<DateTime, UsageModel> data;
  final Map<DateTime, Map<AppCategory, int>>? categoryData;
  final UsageType usageType;
  final DateTime selectedDay;
  final Function(DateTime barIndex) onDayBarTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final unselectedGrad = [
      colorScheme.secondaryContainer.withValues(alpha: 0.7),
      colorScheme.secondaryContainer,
    ];
    final selectedGrad = [
      colorScheme.primary.withValues(alpha: 0.8),
      colorScheme.primary,
    ];

    /// Map from model to individual data based on usage type
    final mappedData = data.values
        .map(
          (e) =>
              usageType == UsageType.screenUsage ? e.screenTime : e.totalData,
        )
        .toList();

    final dataMax = mappedData.fold(0, (p, e) => math.max(p, e));
    // adding one to show bar chart if all values are zeroes
    final barMaxHeight = dataMax + 1;

    return Semantics(
      excludeSemantics: true,
      child: Container(
        height: height,
        width: width,
        padding: padding,
        child: categoryData != null && usageType == UsageType.screenUsage
            ? _SegmentedWeeklyBarChart(
                data: data,
                categoryData: categoryData!,
                mappedData: mappedData,
                dataMax: dataMax,
                barMaxHeight: barMaxHeight,
                selectedDay: selectedDay,
                onDayBarTap: onDayBarTap,
                sideLabelBuilder: (yData) =>
                    _generateSideLabels(context, yData),
              )
            : BarChart(
          BarChartData(
            barGroups: List.generate(
              data.length,
              (index) {
                final isSelected = selectedDay == data.keys.elementAt(index);
                final toPercentY = (mappedData[index] / barMaxHeight) * 100;
                return BarChartGroupData(
                  groupVertically: true,
                  x: index,
                  barRods: [
                    BarChartRodData(
                      width: 22,
                      toY: toPercentY,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(8),
                      ),
                      gradient: LinearGradient(
                        colors: isSelected ? selectedGrad : unselectedGrad,
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                      ),
                    ),
                  ],
                );
              },
            ),
            maxY: 100,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: 26,
              getDrawingHorizontalLine: (s) => FlLine(
                color: colorScheme.outlineVariant.withValues(alpha: 0.45),
                strokeWidth: 0.8,
                dashArray: [6, 6],
              ),
            ),
            borderData: FlBorderData(show: false),
            titlesData: _generateTitles(dataMax, context),
            barTouchData: BarTouchData(
              touchExtraThreshold:
                  const EdgeInsets.symmetric(vertical: 200, horizontal: 12),
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, groupIndex, rod, rodIndex) => null,
              ),
              touchCallback: (tEvent, tResponse) {
                if (!tEvent.isInterestedForInteractions) {
                  final touchedIndex = tResponse?.spot?.touchedBarGroupIndex;
                  if (touchedIndex == null) return;

                  /// Touched day
                  final touchedDay = data.keys.elementAt(touchedIndex);

                  if (touchedDay != selectedDay &&
                      touchedDay.isBefore(DateTime.now())) {
                    onDayBarTap(touchedDay);
                  }
                }
              },
            ),
          ),
          curve: Curves.fastEaseInToSlowEaseOut,
          duration: AppConstants.defaultAnimDuration * 2,
        ),
      ),
    );
  }

  FlTitlesData _generateTitles(int dataMax, BuildContext context) {
    final days = AppConstants.daysShort(context);
    final selectedDayColor = Theme.of(context).colorScheme.primary;
    final hintColor = Theme.of(context).hintColor;

    return FlTitlesData(
      show: true,
      leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 32,
          interval: 26,
          getTitlesWidget: (yPos, meta) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: StyledText(
              _generateSideLabels(context, yPos * dataMax ~/ 100),
              color: hintColor,
            ),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 24,
          getTitlesWidget: (value, meta) {
            final index = value.toInt();
            final isValid = index >= 0 && index < data.length;
            final isSelected =
                isValid && selectedDay == data.keys.elementAt(index);

            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topCenter,
                child: StyledText(
                  index >= 0 && index < days.length ? days[index] : '',
                  color: isSelected ? selectedDayColor : hintColor,
                  fontWeight: isSelected ? FontWeight.w700 : null,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  String _generateSideLabels(BuildContext context, int yData) {
    if (usageType == UsageType.screenUsage) {
      return (yData.inHours > 1)
          ? "${yData.inHours.round()}h"
          : yData.inMinutes >= 1
              ? "${yData.inMinutes}m"
              : "${yData}s";
    } else {
      return (yData.gb >= 1)
          ? "${yData.gb.round()}gb"
          : (yData.mb >= 1)
              ? "${yData.mb}mb"
              : "${yData}kb";
    }
  }
}

class _SegmentedWeeklyBarChart extends StatelessWidget {
  const _SegmentedWeeklyBarChart({
    required this.data,
    required this.categoryData,
    required this.mappedData,
    required this.dataMax,
    required this.barMaxHeight,
    required this.selectedDay,
    required this.onDayBarTap,
    required this.sideLabelBuilder,
  });

  final Map<DateTime, UsageModel> data;
  final Map<DateTime, Map<AppCategory, int>> categoryData;
  final List<int> mappedData;
  final int dataMax;
  final int barMaxHeight;
  final DateTime selectedDay;
  final Function(DateTime barIndex) onDayBarTap;
  final String Function(int yData) sideLabelBuilder;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final days = AppConstants.daysShort(context);
    final hintColor = Theme.of(context).hintColor;
    final keys = data.keys.toList();

    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _DashedHorizontalGridPainter(
                          color: colorScheme.outlineVariant
                              .withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < keys.length; i++)
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                final touchedDay = keys[i];
                                if (touchedDay != selectedDay &&
                                    touchedDay.isBefore(DateTime.now())) {
                                  onDayBarTap(touchedDay);
                                }
                              },
                              child: _DaySegmentedBar(
                                dayTotal: mappedData[i],
                                barMaxHeight: barMaxHeight,
                                dayCats: categoryData[keys[i]],
                                isSelected: selectedDay == keys[i],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 32,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final yPercent in const [78, 52, 26, 0])
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: StyledText(
                          sideLabelBuilder(yPercent * dataMax ~/ 100),
                          color: hintColor,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 24,
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    for (var i = 0; i < keys.length; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.topCenter,
                            child: StyledText(
                              i < days.length ? days[i] : '',
                              color: selectedDay == keys[i]
                                  ? colorScheme.primary
                                  : hintColor,
                              fontWeight: selectedDay == keys[i]
                                  ? FontWeight.w700
                                  : null,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 32),
            ],
          ),
        ),
      ],
    );
  }
}

class _DaySegmentedBar extends StatelessWidget {
  const _DaySegmentedBar({
    required this.dayTotal,
    required this.barMaxHeight,
    required this.dayCats,
    required this.isSelected,
  });

  final int dayTotal;
  final int barMaxHeight;
  final Map<AppCategory, int>? dayCats;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fraction =
        dayTotal <= 0 ? 0.0 : (dayTotal / barMaxHeight).clamp(0.0, 1.0);
    final segments = [
      for (final category in AppCategory.values)
        if ((dayCats?[category] ?? 0) > 0)
          (
            category: category,
            value: dayCats![category]!,
          ),
    ];
    final segSum = segments.fold<int>(0, (sum, s) => sum + s.value);

    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedFractionallySizedBox(
        duration: AppConstants.defaultAnimDuration * 2,
        curve: Curves.fastEaseInToSlowEaseOut,
        heightFactor: fraction,
        child: SizedBox(
          width: 22,
          child: dayTotal <= 0
              ? const SizedBox.shrink()
              : ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(8),
                  ),
                  child: segments.isEmpty || segSum <= 0
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: isSelected
                                  ? [
                                      colorScheme.primary
                                          .withValues(alpha: 0.72),
                                      colorScheme.primary,
                                    ]
                                  : [
                                      colorScheme.secondaryContainer
                                          .withValues(alpha: 0.65),
                                      colorScheme.secondaryContainer,
                                    ],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                          ),
                        )
                      : Stack(
                          fit: StackFit.expand,
                          alignment: Alignment.bottomCenter,
                          children: _buildStackedLayers(
                            colorScheme: colorScheme,
                            segments: segments,
                            segSum: segSum,
                            isSelected: isSelected,
                          ),
                        ),
                ),
        ),
      ),
    );
  }

  List<Widget> _buildStackedLayers({
    required ColorScheme colorScheme,
    required List<({AppCategory category, int value})> segments,
    required int segSum,
    required bool isSelected,
  }) {
    final layers = <Widget>[];
    var cumulative = 0;

    for (final segment in segments) {
      cumulative += segment.value;
      final factor = (cumulative / segSum).clamp(0.0, 1.0);
      final baseColor = segment.category.color(colorScheme);
      final leftColor = baseColor.withValues(alpha: isSelected ? 0.72 : 0.38);
      final rightColor = baseColor.withValues(alpha: isSelected ? 1.0 : 0.58);

      layers.add(
        FractionallySizedBox(
          heightFactor: factor,
          widthFactor: 1,
          alignment: Alignment.bottomCenter,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(2),
              ),
              gradient: LinearGradient(
                colors: [leftColor, rightColor],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
          ),
        ),
      );
    }

    // Paint tallest (top-most) layer in back, shortest (bottom-most) in front
    // so each color transition has a rounded top edge.
    return layers.reversed.toList();
  }
}

class _DashedHorizontalGridPainter extends CustomPainter {
  const _DashedHorizontalGridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.8;

    for (final yPercent in const [0.0, 0.26, 0.52, 0.78]) {
      final y = size.height * (1 - yPercent);
      var x = 0.0;
      while (x < size.width) {
        final endX = math.min(x + 6.0, size.width);
        canvas.drawLine(Offset(x, y), Offset(endX, y), paint);
        x += 12.0;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedHorizontalGridPainter oldDelegate) =>
      oldDelegate.color != color;
}
