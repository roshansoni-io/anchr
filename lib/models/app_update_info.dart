enum AppUpdateState { latest, available, unavailable }

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.state,
    required this.currentVersion,
    this.latestVersion,
    this.releaseUrl,
  });

  final AppUpdateState state;
  final String currentVersion;
  final String? latestVersion;
  final String? releaseUrl;

  bool get isAvailable => state == AppUpdateState.available;
}
