// Explicit, test-only Android profile entry point. One stage per process.
import 'dart:async';
import 'dart:convert';
import 'dart:developer' show Timeline;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shiori/data/local/files/app_paths.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'completion_probe.dart';
import 'fold.dart';
import 'measurement.dart';
import 'pagination.dart';
import 'probe.dart' show runOfflineImages;
import 'resume.dart';

Future<void> main() async {
  final start = Timeline.now;
  WidgetsFlutterBinding.ensureInitialized();
  final dir = (await getExternalStorageDirectory())!;
  const plan = String.fromEnvironment('SHIORI_PLAN');
  check(
    kProfileMode &&
        plan.isNotEmpty &&
        dir.path.endsWith('/dev.shiori.reader.benchmark/files'),
    'Isolated profile APK required',
  );
  final stages = plan.split(',');
  File file(int i) => File('${dir.path}/stage-$i.json');
  var index = 0;
  while (file(index).existsSync()) {
    index++;
  }
  if (index == stages.length) return;
  final stage = stages[index];
  Json previous(String name) =>
      (jsonDecode(file(stages.indexOf(name)).readAsStringSync())
              as Json)['checks']
          as Json;
  final log = Measurements();
  final checks = <String, Object?>{};
  final result = <String, Object?>{
    'stage': stage,
    'samples': log.samples,
    'checks': checks,
  };
  final errors = <String>[];
  final old = FlutterError.onError;
  FlutterError.onError = (details) {
    errors.add(details.exceptionAsString());
    old?.call(details);
  };
  final pending = File('${dir.path}/pending.json');
  Future<void> checkpoint() =>
      pending.writeAsString(jsonEncode(result), flush: true);
  try {
    await WakelockPlus.enable();
    final paths = await AppPaths.resolve(StorageEnvironment.development);
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    result['display'] = {
      'hz': view.display.refreshRate,
      'dpr': view.devicePixelRatio,
      'viewport': [
        view.physicalSize.width / view.devicePixelRatio,
        view.physicalSize.height / view.devicePixelRatio,
      ],
      'scale': view.platformDispatcher.textScaleFactor,
      'locale': view.platformDispatcher.locale.toString(),
    };
    check(
      view.display.refreshRate > 0 &&
          view.physicalSize.height > view.physicalSize.width,
      'Portrait display required',
    );
    await checkpoint();
    log.start();
    switch (stage) {
      case 'core':
        await runCore(log, checks, checkpoint);
      case 'fold':
        await runFold(log, checks, checkpoint);
      case 'stress':
        await runStress(log, checkpoint);
      case 'completion':
        checks['completion'] = await runReaderProfileProbe();
      case 'seed':
        await seed(paths, checks);
      case 'images':
        final data = await runOfflineImages(paths);
        checks['images'] = data;
        check(data['status'] == 'PASS', 'image memory: ${data["error"]}');
      default:
        final kind = stage.split('.').first;
        final saved = stage.endsWith('.saved')
            ? previous('$kind.delayed')['afterTurn']
            : null;
        await resume(
          paths,
          log,
          checks,
          stage,
          previous('seed')[kind] as Json,
          saved,
          start,
        );
    }
    await log.finish();
    check(errors.isEmpty, 'framework errors: $errors');
    result['status'] = 'pass';
  } catch (e, s) {
    result.addAll({
      'status': 'failed',
      'error': '$e',
      'stack': '$s',
      'framework': errors.take(3).toList(),
    });
  } finally {
    FlutterError.onError = old;
    await checkpoint();
    await pending.rename(file(index).path);
  }
}
