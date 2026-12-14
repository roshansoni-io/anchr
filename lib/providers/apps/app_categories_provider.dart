/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/Mindful)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/models/app_categories.dart';

final appCategoriesProvider = FutureProvider<AppCategories>((ref) async {
  try {
    final json = await rootBundle.loadString(AppConstants.appCategoriesAsset);
    return AppCategories.fromMap(jsonDecode(json) as Map<String, dynamic>);
  } catch (e) {
    debugPrint("appCategoriesProvider Error: $e");
    return AppCategories.empty;
  }
});
