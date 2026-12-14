/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/Mindful)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:flutter/material.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/ui/common/default_segmented_button.dart';
import 'package:mindful/ui/common/styled_text.dart';

/// Underline segmented tab selector matching [ColorScheme] tokens.
class SegmentedUnderline<T> extends StatelessWidget {
  const SegmentedUnderline({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.segments,
  }) : assert(segments.length > 0, 'SegmentedUnderline requires >= 1 segment');

  final T selected;
  final ValueChanged<T> onChanged;
  final List<SegmentItem<T>> segments;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selectedIndex = segments.indexWhere((e) => e.value == selected);
    final activeIndex = selectedIndex < 0 ? 0 : selectedIndex;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final alignmentX = segments.length <= 1
        ? 0.0
        : -1.0 + (2.0 * activeIndex / (segments.length - 1));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: segments.map((segment) {
            final isSelected = segment.value == selected;
            final fgColor = isSelected
                ? colorScheme.primary
                : Theme.of(context).hintColor;

            return Expanded(
              child: InkWell(
                onTap: () {
                  if (!isSelected) onChanged(segment.value);
                },
                borderRadius: BorderRadius.circular(10),
                splashFactory: InkSparkle.splashFactory,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (segment.icon != null) ...[
                        Icon(
                          isSelected && segment.filledIcon != null
                              ? segment.filledIcon
                              : segment.icon,
                          size: 18,
                          color: fgColor,
                        ),
                        if (segment.label != null) 6.hBox,
                      ],
                      if (segment.label != null)
                        Flexible(
                          child: StyledText(
                            segment.label!,
                            fontSize: 14,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: fgColor,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        SizedBox(
          height: 2.5,
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    height: 1,
                    color: colorScheme.outlineVariant.withValues(alpha: 0.35),
                  ),
                ),
              ),
              AnimatedAlign(
                duration: AppConstants.defaultAnimDuration,
                curve: AppConstants.defaultCurve,
                alignment: Alignment(isRtl ? -alignmentX : alignmentX, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / segments.length,
                  child: Center(
                    child: Container(
                      width: 56,
                      height: 2.5,
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        borderRadius: BorderRadius.circular(100),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
