import 'dart:convert';
import 'dart:io';

import 'package:mindful/config/app_constants.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/models/app_update_info.dart';

class AppUpdateService {
  AppUpdateService._();

  static final instance = AppUpdateService._();
  static const _cacheLifetime = Duration(hours: 24);

  Future<AppUpdateInfo> check() async {
    final currentVersion =
        MethodChannelService.instance.deviceInfo.mindfulVersion;
    final cache = await MethodChannelService.instance.getAppUpdateCache();
    final rawCheckedAt = cache['checkedAt'];
    final checkedAt = DateTime.fromMillisecondsSinceEpoch(
      rawCheckedAt is int ? rawCheckedAt : 0,
    );
    final now = DateTime.now();

    Map<String, dynamic>? release;
    if (_hasValidRelease(cache) &&
        !checkedAt.isAfter(now) &&
        now.difference(checkedAt) < _cacheLifetime) {
      release = cache;
    } else {
      try {
        release = await _fetchLatestRelease();
        final latestCache =
            await MethodChannelService.instance.getAppUpdateCache();
        final dismissed = latestCache['dismissedVersion'];
        if (dismissed is String && dismissed.isNotEmpty) {
          release = {...release, 'dismissedVersion': dismissed};
        }
        await MethodChannelService.instance.setAppUpdateCache(release);
      } catch (_) {
        if (_hasValidRelease(cache)) {
          release = cache;
        }
      }
    }

    if (release == null) {
      return AppUpdateInfo(
        state: AppUpdateState.unavailable,
        currentVersion: currentVersion,
      );
    }

    final latestVersion = release['tagName'] as String;
    final releaseUrl = release['releaseUrl'] as String;
    final isNewer = compareVersions(latestVersion, currentVersion) > 0;
    final info = AppUpdateInfo(
      state: isNewer ? AppUpdateState.available : AppUpdateState.latest,
      currentVersion: currentVersion,
      latestVersion: latestVersion,
      releaseUrl: releaseUrl,
    );

    if (info.isAvailable) {
      await MethodChannelService.instance.showAppUpdateNotification(
        version: latestVersion,
        releaseUrl: releaseUrl,
      );
    }
    return info;
  }

  Future<Map<String, dynamic>> _fetchLatestRelease() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(
        Uri.parse(AppConstants.githubLatestReleaseApiUrl),
      );
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'anchr-android');
      final response =
          await request.close().timeout(const Duration(seconds: 15));
      if (response.statusCode != HttpStatus.ok) {
        throw const HttpException('Unable to check for updates');
      }
      final body = await utf8.decoder.bind(response).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      final tagName = json['tag_name'];
      final releaseUrl = json['html_url'];
      if (tagName is! String ||
          tagName.isEmpty ||
          releaseUrl is! String ||
          releaseUrl.isEmpty) {
        throw const FormatException('Missing release metadata');
      }
      return {
        'tagName': tagName,
        'releaseUrl': releaseUrl,
        'checkedAt': DateTime.now().millisecondsSinceEpoch,
      };
    } finally {
      client.close(force: true);
    }
  }

  static bool _hasValidRelease(Map<String, dynamic> data) =>
      data['tagName'] is String &&
      (data['tagName'] as String).isNotEmpty &&
      data['releaseUrl'] is String &&
      (data['releaseUrl'] as String).isNotEmpty;

  static int compareVersions(String left, String right) {
    List<int> parts(String version) {
      final normalized = version.trim().replaceFirst(RegExp(r'^[vV]'), '');
      final core = normalized.split(RegExp(r'[-+]')).first;
      return core
          .split('.')
          .map((part) =>
              int.tryParse(RegExp(r'^\d+').stringMatch(part) ?? '') ?? 0)
          .toList();
    }

    final a = parts(left);
    final b = parts(right);
    final length = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < length; i++) {
      final difference = (i < a.length ? a[i] : 0) - (i < b.length ? b[i] : 0);
      if (difference != 0) return difference.sign;
    }
    return 0;
  }
}
