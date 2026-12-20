/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:flutter/material.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/ui/common/navbar_item.dart';
import 'package:mindful/ui/common/styled_text.dart';

/// Floating two-pill bottom navigation bar using active [ColorScheme] tokens.
///
/// For 4 items (Focus, Statistics, Schedule, Blocks), items 0..2 sit in the
/// primary pill and the last item sits in a separate pill. For 2–3 items,
/// all items render inside a single pill.
class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.tabController,
  }) : assert(items.length >= 2, 'FloatingPillNav requires at least 2 items');

  final List<NavbarItem> items;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final TabController? tabController;

  @override
  Widget build(BuildContext context) {
    final animation = tabController?.animation;
    if (animation == null) {
      return _buildNav(context, null);
    }

    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => _buildNav(context, animation.value),
    );
  }

  int _resolveSelectedIndex(double? animValue) {
    final controller = tabController;
    if (controller == null || animValue == null) return selectedIndex;
    if (controller.indexIsChanging) return controller.index;
    return animValue.round().clamp(0, items.length - 1);
  }

  double? _resolveSelectionProgress(int index, double? animValue) {
    final controller = tabController;
    if (controller == null || animValue == null) return null;

    if (controller.indexIsChanging) {
      final prev = controller.previousIndex;
      final target = controller.index;
      if (prev != target) {
        final t = ((animValue - prev) / (target - prev)).clamp(0.0, 1.0);
        if (index == target) return t;
        if (index == prev) return 1.0 - t;
        return 0.0;
      }
    }

    return (1.0 - (animValue - index).abs()).clamp(0.0, 1.0);
  }

  Widget _buildNav(BuildContext context, double? animValue) {
    final splitLastPill = items.length >= 4;
    final primaryCount = splitLastPill ? items.length - 1 : items.length;
    final activeIndex = _resolveSelectedIndex(animValue);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: _NavPillContainer(
                child: Row(
                  children: List.generate(
                    primaryCount,
                    (i) => Expanded(
                      child: _NavPillItem(
                        item: items[i],
                        isSelected: activeIndex == i,
                        selectionProgress:
                            _resolveSelectionProgress(i, animValue),
                        onTap: () => onDestinationSelected(i),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (splitLastPill) ...[
              10.hBox,
              _NavPillContainer(
                child: _NavPillItem(
                  item: items.last,
                  isSelected: activeIndex == items.length - 1,
                  selectionProgress:
                      _resolveSelectionProgress(items.length - 1, animValue),
                  horizontalPadding: 16,
                  onTap: () => onDestinationSelected(items.length - 1),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NavPillContainer extends StatelessWidget {
  const _NavPillContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surfaceContainerHigh,
      elevation: 3,
      shadowColor: colorScheme.shadow.withValues(alpha: 0.22),
      shape: StadiumBorder(
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: child,
      ),
    );
  }
}

class _NavPillItem extends StatelessWidget {
  const _NavPillItem({
    required this.item,
    required this.isSelected,
    required this.onTap,
    this.selectionProgress,
    this.horizontalPadding = 8,
  });

  final NavbarItem item;
  final bool isSelected;
  final VoidCallback onTap;
  final double? selectionProgress;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final label = item.titleText ?? '';
    final progress = selectionProgress;

    final fgColor = progress != null
        ? Color.lerp(
            colorScheme.onSurfaceVariant,
            colorScheme.onSecondaryContainer,
            progress,
          )!
        : (isSelected
            ? colorScheme.onSecondaryContainer
            : colorScheme.onSurfaceVariant);

    final bgColor = progress != null
        ? colorScheme.secondaryContainer.withValues(
            alpha: colorScheme.secondaryContainer.a * progress,
          )
        : (isSelected ? colorScheme.secondaryContainer : Colors.transparent);

    final icon = Icon(
      isSelected ? item.filledIcon : item.icon,
      size: 21,
      color: fgColor,
    );

    final content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        progress != null
            ? Transform.scale(
                scale: 1.0 + (0.06 * progress),
                child: icon,
              )
            : AnimatedScale(
                scale: isSelected ? 1.06 : 1.0,
                duration: AppConstants.defaultAnimDuration,
                curve: AppConstants.defaultCurve,
                child: icon,
              ),
        if (label.isNotEmpty) ...[
          2.vBox,
          StyledText(
            label,
            fontSize: 11,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: fgColor,
          ),
        ],
      ],
    );

    final decoration = ShapeDecoration(
      shape: const StadiumBorder(),
      color: bgColor,
    );

    return Semantics(
      selected: isSelected,
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          splashFactory: InkSparkle.splashFactory,
          child: progress != null
              ? Container(
                  height: 52,
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  decoration: decoration,
                  child: content,
                )
              : AnimatedContainer(
                  duration: AppConstants.defaultAnimDuration,
                  curve: AppConstants.defaultCurve,
                  height: 52,
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  decoration: decoration,
                  child: content,
                ),
        ),
      ),
    );
  }
}
