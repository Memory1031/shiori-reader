import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/contracts/contracts.dart';
import '../../shared/app_logger.dart';
import 'files/app_paths.dart';
import 'local_guard.dart';

/// Simple preferences only; never stores bookshelf, progress or sessions.
abstract class JsonPreferences<T> {
  JsonPreferences({
    required this.preferences,
    required this.paths,
    required this.logger,
  });
  final SharedPreferencesAsync preferences;
  final AppPaths paths;
  final AppLogger logger;
  Future<void> _tail = Future.value();
  String get key;
  T defaults();
  T decode(Map<String, dynamic> json);

  T _invalid() {
    logger.local(
      AppFailure(
        kind: FailureKind.database,
        operation: Operation.settingsRead,
        context: FailureContext.invalidContent,
      ),
    );
    return defaults();
  }

  Future<Result<T>> load({required CancellationToken cancellation}) =>
      localRead(Operation.settingsRead, cancellation, () async {
        await _tail;
        checkLocalCancellation(cancellation);
        String? value;
        try {
          value = await preferences.getString(key);
        } on TypeError {
          return _invalid();
        }
        if (value == null) return defaults();
        try {
          return decode(jsonDecode(value) as Map<String, dynamic>);
        } catch (_) {
          return _invalid(); // Never overwrite unknown versions on read.
        }
      });
  Future<Result<void>> save(
    T settings, {
    required CancellationToken cancellation,
  }) {
    final result = _tail.then((_) async {
      try {
        checkLocalCancellation(cancellation);
        await preferences.setString(key, jsonEncode(settings));
        return const Success<void>(null);
      } catch (error) {
        final failure = localFailure(Operation.settingsWrite, error);
        logger.local(failure);
        return Failure<void>(failure);
      }
    });
    _tail = result.then<void>((_) {});
    return result;
  }
}
