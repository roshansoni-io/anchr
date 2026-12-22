import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/services/app_update_service.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/models/app_update_info.dart';

final appUpdateProvider = FutureProvider<AppUpdateInfo>(
  (_) => AppUpdateService.instance.check(),
);

/// Tracks the release tag dismissed from the Home update banner.
final dismissedUpdateVersionProvider =
    AsyncNotifierProvider<DismissedUpdateVersionNotifier, String?>(
  DismissedUpdateVersionNotifier.new,
);

class DismissedUpdateVersionNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    final cache = await MethodChannelService.instance.getAppUpdateCache();
    final dismissed = cache['dismissedVersion'];
    return dismissed is String && dismissed.isNotEmpty ? dismissed : null;
  }

  Future<void> dismiss(String version) async {
    if (version.isEmpty) return;
    state = AsyncData(version);
    final cache = await MethodChannelService.instance.getAppUpdateCache();
    await MethodChannelService.instance.setAppUpdateCache({
      ...cache,
      'dismissedVersion': version,
    });
  }
}
