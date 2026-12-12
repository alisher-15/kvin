import 'dart:async';

/// Runs [action] at most once per [interval] for bursts of realtime events (every GPS batch updates
/// a trip row): the first event refetches at once, later ones in the window collapse into one
/// trailing refetch at the end of it. [now] skips the wait (pull to refresh, retry, a button).
class RefreshThrottle {
  RefreshThrottle(this.action, {this.interval = const Duration(seconds: 20)});

  final void Function() action;
  final Duration interval;
  DateTime? _last;
  Timer? _timer;

  /// A realtime event: refetch now if the last refetch is older than [interval], otherwise once
  /// when the window ends.
  void call() {
    if (_timer != null) return;
    final last = _last;
    final wait = last == null ? Duration.zero : interval - DateTime.now().difference(last);
    if (wait <= Duration.zero) {
      _run();
    } else {
      _timer = Timer(wait, _run);
    }
  }

  /// A manual refresh: immediately, and any pending trailing refetch is dropped.
  void now() => _run();

  void _run() {
    _timer?.cancel();
    _timer = null;
    _last = DateTime.now();
    action();
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
