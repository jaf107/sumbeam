/// False in the Android app, which has no Google client for Gmail yet (`docs/status.md`). Then nothing offers to
/// connect Gmail, and a stopped one asks nothing of the person. `main.dart` sets it once; tests set it too.
// ponytail: one value for the whole app, because the device never changes while it runs.
bool mayConnectGmail = true;

enum SourceKind {
  gmail('Gmail'),
  sms('SMS');

  const SourceKind(this.name);

  final String name;
}

enum SourceState {
  working,
  stopped,
  turnedOff,

  /// The person wants it, but hasn't finished setting it up.
  notSetUp;

  /// Home and the Inbox say so until it is solved. One that was never set up is on the setup list instead.
  bool get needsPerson => this == stopped;
}

/// Where entries come from by themselves.
class Source {
  const Source({
    required this.kind,
    this.state = SourceState.working,
    this.latest = '',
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

  /// Home and the Inbox say so until it is solved, unless this device can't solve it.
  bool get needsPerson => state.needsPerson && (kind != SourceKind.gmail || mayConnectGmail);

  /// The line on Home and in the Inbox when it stopped.
  String get problem => kind == SourceKind.gmail ? 'Gmail stopped working' : 'No SMS since $since';

  Source withState(SourceState state) => Source(kind: kind, state: state, latest: latest, since: since, found: found);
}
