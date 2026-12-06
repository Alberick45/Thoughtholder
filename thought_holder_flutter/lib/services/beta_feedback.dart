import 'dart:convert';

/// Beta testers tell the team how the app feels. Pure logic only (no UI, no
/// storage, no network) so it is easy to test and to reuse in another app.
///
/// Privacy rule: feedback holds only what the tester typed plus the app
/// version and the phone/computer type. It never reads or attaches thoughts.
class BetaFeedbackConfig {
  BetaFeedbackConfig._();

  /// Where feedback is sent. Leave empty until you choose an address: the app
  /// then copies the message so the tester can paste it wherever you ask.
  /// A private inbox keeps feedback between testers and the team (a public
  /// GitHub issue would be visible to everyone).
  static const String feedbackEmail = 'albertbaidenamissah@proton.me';

  static const String subjectPrefix = '[ThoughtHolder beta]';

  /// Keeps the mail link short enough for every mail app.
  static const int maxMessageLength = 1500;

  /// How many past notes the phone keeps so nothing is lost if sending fails.
  static const int maxSaved = 50;
}

enum BetaMood {
  loved('Loved it', 'Loved it'),
  fine('Fine', 'Works fine'),
  confusing('Confusing', 'I got confused'),
  broken('Broken', 'Something broke');

  final String label;
  final String phrase;
  const BetaMood(this.label, this.phrase);
}

enum BetaArea {
  capture('Capture'),
  sort('Sort'),
  doable('Make it doable'),
  focus('Focus'),
  games('Games'),
  music('Music'),
  sync('Backup and sync'),
  updates('Updates'),
  other('Something else');

  final String label;
  const BetaArea(this.label);
}

class BetaFeedback {
  final BetaMood mood;
  final BetaArea area;
  final String message;
  final String appVersion;
  final int build;
  final String platform;
  final DateTime createdAt;

  const BetaFeedback({
    required this.mood,
    required this.area,
    required this.message,
    required this.appVersion,
    required this.build,
    required this.platform,
    required this.createdAt,
  });

  /// A note is worth sending once the tester picked how it felt. Words are
  /// optional: a single tap on "Broken" is still useful.
  static bool canSend({required BetaMood? mood}) => mood != null;

  String get subject => '${BetaFeedbackConfig.subjectPrefix} ${mood.label} - ${area.label}';

  String get cleanMessage {
    final m = message.trim();
    if (m.length <= BetaFeedbackConfig.maxMessageLength) return m;
    return m.substring(0, BetaFeedbackConfig.maxMessageLength);
  }

  /// Plain text the team reads. Same text for email and for copy.
  String toPlainText() {
    final words = cleanMessage.isEmpty ? '(no words, just the feeling)' : cleanMessage;
    return [
      'How it felt: ${mood.phrase}',
      'Where: ${area.label}',
      '',
      words,
      '',
      '---',
      'ThoughtHolder $appVersion (build $build) on $platform',
      'Sent ${createdAt.toIso8601String()}',
    ].join('\n');
  }

  /// A mail link, or null when no address is configured.
  Uri? toMailto({String? address}) {
    final to = (address ?? BetaFeedbackConfig.feedbackEmail).trim();
    if (to.isEmpty) return null;
    return Uri(
      scheme: 'mailto',
      path: to,
      // Uri encodes spaces as '+' in query maps, which mail apps show
      // literally, so build the query by hand with %20.
      query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(toPlainText())}',
    );
  }

  Map<String, dynamic> toJson() => {
        'mood': mood.name,
        'area': area.name,
        'message': message,
        'appVersion': appVersion,
        'build': build,
        'platform': platform,
        'createdAt': createdAt.toIso8601String(),
      };

  factory BetaFeedback.fromJson(Map<String, dynamic> j) => BetaFeedback(
        mood: BetaMood.values.firstWhere((m) => m.name == j['mood'], orElse: () => BetaMood.fine),
        area: BetaArea.values.firstWhere((a) => a.name == j['area'], orElse: () => BetaArea.other),
        message: j['message'] as String? ?? '',
        appVersion: j['appVersion'] as String? ?? '',
        build: (j['build'] as num?)?.toInt() ?? 0,
        platform: j['platform'] as String? ?? '',
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
      );
}

/// Reads/writes the saved list. A damaged value reads as an empty list and
/// never throws, so feedback can never break the Settings screen.
class BetaFeedbackStore {
  BetaFeedbackStore._();

  static List<BetaFeedback> decode(String json) {
    if (json.trim().isEmpty) return const [];
    try {
      final raw = jsonDecode(json);
      if (raw is! List) return const [];
      return [
        for (final e in raw)
          if (e is Map<String, dynamic>) BetaFeedback.fromJson(e),
      ];
    } catch (_) {
      return const [];
    }
  }

  static String encode(List<BetaFeedback> items) => jsonEncode([for (final i in items) i.toJson()]);

  /// Newest first, capped.
  static List<BetaFeedback> add(List<BetaFeedback> items, BetaFeedback item) {
    final next = [item, ...items];
    return next.length > BetaFeedbackConfig.maxSaved ? next.sublist(0, BetaFeedbackConfig.maxSaved) : next;
  }
}

/// Beta builds are published under tags like `v1.7.4-beta.2`.
class ReleaseChannel {
  ReleaseChannel._();

  static bool isBetaVersion(String version) => version.contains('-beta');

  /// `1.7.4-beta.2` -> `1.7.4` (what the phone and installer need as a number).
  static String baseVersion(String version) {
    final v = version.startsWith('v') ? version.substring(1) : version;
    final dash = v.indexOf('-');
    return dash < 0 ? v : v.substring(0, dash);
  }
}
