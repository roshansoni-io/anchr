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

/// Descriptor for a single navigation tab inside [ScaffoldShell].
@immutable
class NavbarItem {
  final IconData icon;
  final IconData filledIcon;
  final String? titleText;
  final Widget Function(double collapsingPercentage)? titleBuilder;
  final Widget? fab;
  final Widget sliverBody;
  final Widget? appBarBg;
  final List<Widget>? actions;

  const NavbarItem({
    required this.icon,
    required this.filledIcon,
    required this.sliverBody,
    this.titleText,
    this.titleBuilder,
    this.fab,
    this.appBarBg,
    this.actions,
  }) : assert(
          titleText != null || titleBuilder != null,
          "Title and TitleBuilder both can't be null, Specify at least one of them",
        );
}
