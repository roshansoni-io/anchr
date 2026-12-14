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
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/styled_text.dart';

/// Compact selectable pill chip built on [RoundedContainer] and [ColorScheme].
class FilterPill extends StatelessWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onPressed,
    this.dotColor,
    this.icon,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onPressed;
  final Color? dotColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fgColor = isSelected
        ? colorScheme.onSecondaryContainer
        : colorScheme.onSurfaceVariant;

    return RoundedContainer(
      circularRadius: 100,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: isSelected
          ? colorScheme.secondaryContainer
          : colorScheme.surfaceContainer,
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            6.hBox,
          ] else if (icon != null) ...[
            Icon(icon, size: 15, color: fgColor),
            6.hBox,
          ],
          StyledText(
            label,
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: fgColor,
          ),
        ],
      ),
    );
  }
}
