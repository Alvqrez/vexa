import 'dart:io';

import 'package:isar/isar.dart';
import 'package:vexa_finance/core/data/isar_service.dart';

bool _coreReady = false;
var _seq = 0;

/// Opens a real, empty Isar instance with the app's full schema set in a
/// temp directory. Downloads the native core on first use (cached in the
/// project root as isar.dll / libisar.*, git-ignored).
Future<Isar> openTestIsar() async {
  if (!_coreReady) {
    await Isar.initializeIsarCore(download: true);
    _coreReady = true;
  }
  final dir = await Directory.systemTemp.createTemp('vexa_isar_');
  return Isar.open(kIsarSchemas,
      directory: dir.path, name: 'test_${pid}_${_seq++}');
}

Future<void> closeTestIsar(Isar isar) => isar.close(deleteFromDisk: true);

/// Polls [condition] until true (or fails after [timeout]). Use instead of
/// fixed sleeps when a notifier loads asynchronously from Isar.
Future<void> waitFor(bool Function() condition,
    {Duration timeout = const Duration(seconds: 10)}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('waitFor: condition not met within $timeout');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}
