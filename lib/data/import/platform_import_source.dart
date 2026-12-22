import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import '../../domain/contracts/import_source.dart';

/// Only this adapter sees the application-owned native inbox path.
class PlatformImportSource implements ImportSource {
  PlatformImportSource({MethodChannel? channel, EventChannel? events})
    : _channel = channel ?? const MethodChannel('dev.shiori.reader/import'),
      _events = events ?? const EventChannel('dev.shiori.reader/import_events');
  final MethodChannel _channel;
  final EventChannel _events;
  // Android and iOS return ordered lists; legacy map/null remains readable.
  // Paths stay in this adapter, bound independently to each opaque receipt id.
  final _paths = <String, String>{};
  @override
  late final Stream<ImportSourceEvent> changes = _events
      .receiveBroadcastStream()
      .map((event) {
        final value = event as Map;
        return ImportSourceEvent(
          copiedBytes: value['bytes'] as int?,
          completed: value['done'] == true,
          duplicates: switch (value) {
            {'done': true, 'added': int added, 'skipped': int skipped}
                when added >= 0 && skipped > 0 =>
              (added: added, skipped: skipped),
            _ => null,
          },
          problem: value['error'] == null
              ? null
              : _problem(value['error'] as String),
        );
      });
  Future<T?> _call<T>(String method, [Object? args]) async {
    // A foreground scan may race an extension holding flock. Bound retries
    // here so the only resume notification still has a chance to see publish.
    const delays = [100, 300, 900, 2000, 4000, 8000];
    for (var attempt = 0; ; attempt++) {
      try {
        return await _channel.invokeMethod<T>(method, args);
      } on PlatformException catch (e) {
        if (e.code != 'busy' ||
            (method != 'pending' && method != 'ack') ||
            attempt == delays.length) {
          throw ImportSourceException(_problem(e.code));
        }
        await Future<void>.delayed(Duration(milliseconds: delays[attempt]));
      }
    }
  }

  static ImportProblem _problem(String? code) =>
      ImportProblem.values.firstWhere(
        (p) => p.name == code,
        orElse: () => ImportProblem.unreadable,
      );
  @override
  Future<void> pick() => _call<void>('pick');
  Future<void> _tail = Future<void>.value();
  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Future<List<ImportCandidate>> pending() => _serialized(_pending);

  Future<List<ImportCandidate>> _pending() async {
    final response = await _call<Object?>('pending');
    final List<Object?> values = switch (response) {
      null => const [],
      Map<Object?, Object?> value => [value],
      List<Object?> values => values,
      _ => throw const ImportSourceException(ImportProblem.storage),
    };
    final nextCandidates = <ImportCandidate>[];
    final nextPaths = <String, String>{};
    final ids = <String>{};
    for (final value in values) {
      if (value is! Map<Object?, Object?>) {
        throw const ImportSourceException(ImportProblem.storage);
      }
      final id = value['id'];
      final name = value['name'];
      final size = value['size'];
      final path = value['path'];
      final error = value['error'];
      if (id is! String ||
          id.isEmpty ||
          !ids.add(id) ||
          name is! String ||
          size is! int ||
          size < 0 ||
          (error != null && error is! String) ||
          (path != null && (path is! String || path.isEmpty)) ||
          (error == null && path == null)) {
        throw const ImportSourceException(ImportProblem.storage);
      }
      if (path is String) nextPaths[id] = path;
      nextCandidates.add(
        ImportCandidate(
          id: id,
          name: name,
          size: size,
          error: error == null ? null : _problem(error as String),
          delivery: switch (value['origin']) {
            'open' => ImportDelivery.open,
            'share' => ImportDelivery.share,
            'extension' => ImportDelivery.shareExtension,
            _ => null,
          },
        ),
      );
    }
    // A malformed later item must not replace even part of the old bindings.
    _paths
      ..clear()
      ..addAll(nextPaths);
    return List.unmodifiable(nextCandidates);
  }

  @override
  Stream<List<int>> read(ImportCandidate candidate) async* {
    final path = _paths[candidate.id];
    if (path == null) {
      throw const ImportSourceException(ImportProblem.unreadable);
    }
    try {
      yield* File(path).openRead();
    } on FileSystemException {
      throw const ImportSourceException(ImportProblem.unreadable);
    }
  }

  @override
  Future<void> acknowledge(String id) => _serialized(() async {
    await _call<void>('ack', {'id': id});
    _paths.remove(id);
  });

  @override
  Future<void> cancelCopy() => _call<void>('cancel');
  @override
  Future<void> close() async {
    await cancelCopy();
  }
}
