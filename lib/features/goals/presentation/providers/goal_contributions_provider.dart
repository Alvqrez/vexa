import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/data/local_prefs_service.dart';
import '../../domain/goal_plan.dart';

const _kKey = 'goal_contributions_v1';

/// Contribution history per goal id, newest first. Kept in LocalPrefs (no
/// Isar schema change); recorded from the moment this feature exists.
class GoalContributionsNotifier
    extends StateNotifier<Map<String, List<GoalContribution>>> {
  GoalContributionsNotifier() : super(const {}) {
    _initialLoad();
  }

  /// Set once anything is written, so a slow first load never overwrites a
  /// newer state.
  bool _touched = false;

  Future<void> _initialLoad() async {
    final map = await _readStored();
    if (mounted && !_touched) state = map;
  }

  /// Reads the stored history. A corrupt value yields an empty map for
  /// display but is left untouched on disk until the next write.
  static Future<Map<String, List<GoalContribution>>> _readStored() async {
    final raw = await LocalPrefsService.getString(_kKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final map = <String, List<GoalContribution>>{};
      decoded.forEach((k, v) {
        if (v is! List) return;
        final list = <GoalContribution>[];
        for (final e in v) {
          final c = GoalContribution.fromJson(e);
          if (c != null) list.add(c);
        }
        map['$k'] = list..sort((a, b) => b.date.compareTo(a.date));
      });
      return map;
    } catch (_) {
      return {};
    }
  }

  Future<void> _save(Map<String, List<GoalContribution>> map) =>
      LocalPrefsService.setString(
        _kKey,
        jsonEncode({
          for (final e in map.entries)
            e.key: e.value.map((c) => c.toJson()).toList(),
        }),
      );

  Future<void> record(String goalId, double amount, DateTime date) async {
    _touched = true;
    final map = await _readStored();
    map[goalId] = [
      GoalContribution(date: date, amount: amount),
      ...(map[goalId] ?? const <GoalContribution>[]),
    ];
    if (mounted) state = map;
    await _save(map);
  }

  Future<void> removeGoal(String goalId) async {
    _touched = true;
    final map = await _readStored();
    if (map.remove(goalId) == null) {
      if (mounted) state = map;
      return;
    }
    if (mounted) state = map;
    await _save(map);
  }

  Future<void> clear() async {
    _touched = true;
    if (mounted) state = const {};
    await LocalPrefsService.remove(_kKey);
  }
}

final goalContributionsProvider =
    StateNotifierProvider<
      GoalContributionsNotifier,
      Map<String, List<GoalContribution>>
    >((ref) => GoalContributionsNotifier());
