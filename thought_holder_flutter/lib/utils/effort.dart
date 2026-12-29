/// How long an idea takes and how much energy it needs. Both can be unknown.
///
/// Time lives in `time_val`. `Medium` is what every new idea is given without
/// anyone choosing it, so it reads as "don't know"; an explicit 20 minutes is
/// stored as `Twenty`. Energy is a `#energy-...` marker in the `tags` field.
class Effort {
  static const quick = 'Quick';
  static const twenty = 'Twenty';
  static const long = 'Long';
  static const unknown = 'Medium';
  static const unknownLabel = "Don't know";

  static const times = [quick, twenty, long];
  static const energies = {'low': 'Low', 'high': 'High'};

  static int? minutes(Object? timeVal) =>
      const {'quick': 5, 'twenty': 20, 'long': 60}[(timeVal ?? '').toString().trim().toLowerCase()];

  static String timeLabel(Object? timeVal) {
    final m = minutes(timeVal);
    return m == null ? unknownLabel : (m == 60 ? '1 hour' : '$m min');
  }

  static String? energyOf(Object? tags) {
    final parts = (tags ?? '').toString().split(',');
    for (final key in energies.keys) {
      if (parts.contains('#energy-$key')) return key;
    }
    return null;
  }

  static String withEnergy(Object? tags, String? energy) => [
        for (final p in (tags ?? '').toString().split(','))
          if (p.isNotEmpty && !p.startsWith('#energy-')) p,
        if (energies.containsKey(energy)) '#energy-$energy',
      ].join(',');
}
