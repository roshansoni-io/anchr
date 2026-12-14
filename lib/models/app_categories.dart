/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/Mindful)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:flutter/foundation.dart';
import 'package:mindful/core/enums/app_category.dart';

@immutable
class AppCategories {
  final Map<String, AppCategory> byPackage;

  const AppCategories(this.byPackage);

  static const empty = AppCategories(<String, AppCategory>{});

  factory AppCategories.fromMap(Map<dynamic, dynamic> map) {
    final byPackage = <String, AppCategory>{};

    for (final category in AppCategory.values) {
      final packages = map[category.name];
      if (packages is! List) continue;

      for (final packageName in packages) {
        if (packageName is String && packageName.isNotEmpty) {
          byPackage[packageName] = category;
        }
      }
    }

    return AppCategories(byPackage);
  }

  AppCategory? operator [](String packageName) => byPackage[packageName];
}
