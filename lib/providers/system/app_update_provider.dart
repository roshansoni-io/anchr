import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/services/app_update_service.dart';
import 'package:mindful/models/app_update_info.dart';

final appUpdateProvider = FutureProvider<AppUpdateInfo>(
  (_) => AppUpdateService.instance.check(),
);
