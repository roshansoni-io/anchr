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
        child: BarChart(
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
