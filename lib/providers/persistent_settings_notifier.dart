import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/database/daos/unique_records_dao.dart';
import 'package:mindful/core/services/drift_db_service.dart';

/// Base notifier for single-row settings loaded from SQLite and persisted on change.
///
/// Registers [listenSelf] synchronously in [build] so changes are never dropped
/// during startup delays, skips no-op updates (`previous == next`), and resets
/// cleanly across Riverpod 3 rebuilds/invalidations.
abstract class PersistentSettingsNotifier<T> extends Notifier<T> {
  bool _isInitialized = false;
  late Future<T> _initFuture;

  UniqueRecordsDao get dao => DriftDbService.instance.driftDb.uniqueRecordsDao;

  T get defaultState;

  Future<T> loadFromDb();

  /// Called on every real state change after the initial database load.
  void onPersist(T next);

  /// Optional hook run once after the initial load completes (e.g. native sync).
  Future<void> onLoaded(T loaded) async {}

  /// Resolves once the initial database load completes (safe to call repeatedly).
  Future<T> init() => _initFuture;

  @override
  T build() {
    _isInitialized = false;
    listenSelf((previous, next) {
      if (!_isInitialized || previous == next) return;
      onPersist(next);
    });
    _initFuture = _load();
    return defaultState;
  }

  Future<T> _load() async {
    final loaded = await loadFromDb();
    if (!ref.mounted) return defaultState;
    state = loaded;
    _isInitialized = true;
    await onLoaded(loaded);
    return loaded;
  }
}
