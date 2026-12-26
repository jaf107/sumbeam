enum SourceKind {
  gmail('Gmail'),
  sms('SMS');

  const SourceKind(this.name);

  final String name;
}

enum SourceState { working, stopped, turnedOff }

/// Where entries come from by themselves.
class Source {
  const Source({
    required this.kind,
    this.state = SourceState.working,
    required this.latest,
    this.since = '',
    this.found = const [],
  });

  final SourceKind kind;
  final SourceState state;

  /// When the last message came, such as "today at 2:14 pm".
  final String latest;

  /// Since when nothing arrives, such as "23 December". Only when it stopped.
  final String since;

  /// Each bank, and how many of its messages came in the last 90 days.
  final List<(String, int)> found;

  bool get isWorking => state == SourceState.working;

  /// The line on Home and in the Inbox when it stopped.
  String get problem => kind == SourceKind.gmail ? 'Gmail stopped working' : 'No SMS since $since';

  Source withState(SourceState state) => Source(kind: kind, state: state, latest: latest, since: since, found: found);
}
