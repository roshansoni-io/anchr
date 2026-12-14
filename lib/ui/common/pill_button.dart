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
import 'package:mindful/ui/common/styled_text.dart';

/// Full-pill CTA button styled with the active [ColorScheme].
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailing,
    this.isPrimary = true,
    this.isOutlined = false,
    this.expanded = true,
    this.height = 52,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? trailing;
  final bool isPrimary;
  final bool isOutlined;
  final bool expanded;
  final double height;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isEnabled = onPressed != null;

    final resolvedBg = backgroundColor ??
        (isOutlined
            ? Colors.transparent
            : isPrimary
                ? colorScheme.primary
                : colorScheme.secondaryContainer);

    final resolvedFg = foregroundColor ??
        (isOutlined
            ? colorScheme.onSurface
            : isPrimary
                ? colorScheme.onPrimary
                : colorScheme.onSecondaryContainer);

    final effectiveFg = isEnabled ? resolvedFg : Theme.of(context).disabledColor;
    final effectiveBg = isEnabled
        ? resolvedBg
        : (isOutlined
            ? Colors.transparent
            : colorScheme.surfaceContainerHighest);

    final shape = StadiumBorder(
      side: isOutlined
          ? BorderSide(
              color: isEnabled
                  ? colorScheme.outlineVariant
                  : Theme.of(context).disabledColor.withValues(alpha: 0.3),
            )
          : BorderSide.none,
    );

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: effectiveFg),
            8.hBox,
          ],
          Flexible(
            child: StyledText(
              label,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: effectiveFg,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (trailing != null) ...[
            8.hBox,
            trailing!,
          ],
        ],
      ),
    );

    return SizedBox(
      width: expanded ? double.infinity : null,
      height: height,
      child: Material(
        color: effectiveBg,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: shape,
          splashFactory: InkSparkle.splashFactory,
          child: Center(child: content),
        ),
      ),
    );
  }
}
