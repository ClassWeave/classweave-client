/// Bounded cache for message deduplication.
/// Tracks received msgIds to prevent processing duplicates.
class DedupCache {
  final int _maxSize;
  final _cache = <String>{};

  DedupCache({int maxSize = 200}) : _maxSize = maxSize;

  /// Returns true if this msgId has NOT been seen before (i.e., is new).
  /// Adds it to the cache.
  bool tryAdd(String msgId) {
    if (_cache.contains(msgId)) return false;
    _cache.add(msgId);
    while (_cache.length > _maxSize) {
      _cache.remove(_cache.first);
    }
    return true;
  }

  void clear() => _cache.clear();
}
