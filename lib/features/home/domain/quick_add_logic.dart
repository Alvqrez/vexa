/// Orders category ids by how often they appear in [uses] (most used first).
/// Ties, and categories never used, keep their place in [ordered], so the
/// list is stable and every category stays reachable.
List<String> orderByUse(List<String> ordered, Iterable<String> uses) {
  final counts = <String, int>{};
  for (final id in uses) {
    counts[id] = (counts[id] ?? 0) + 1;
  }
  final index = {for (var i = 0; i < ordered.length; i++) ordered[i]: i};
  return [...ordered]..sort((a, b) {
    final byUse = (counts[b] ?? 0).compareTo(counts[a] ?? 0);
    return byUse != 0 ? byUse : index[a]!.compareTo(index[b]!);
  });
}
