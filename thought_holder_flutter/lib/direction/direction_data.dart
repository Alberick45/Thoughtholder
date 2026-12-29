/// The long-term answers as they travel between devices. The other side is
/// untrusted input, so only two short strings and a time are ever accepted.
const _maxLength = 2000;

Map<String, Object>? readDirection(Object? raw) {
  if (raw is! Map) return null;
  final want = raw['want'], future = raw['future'], at = raw['at'];
  if (want is! String || future is! String || at is! int || at <= 0) return null;
  if (want.length > _maxLength || future.length > _maxLength) return null;
  return {'want': want, 'future': future, 'at': at};
}

/// Whichever was written last. A missing side never erases the other.
Map<String, Object>? newerDirection(Object? a, Object? b) {
  final x = readDirection(a), y = readDirection(b);
  if (x == null || y == null) return x ?? y;
  return (y['at'] as int) > (x['at'] as int) ? y : x;
}
