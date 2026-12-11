import 'dart:async';

import 'performance_config.dart';

class SearchDebouncer {
  SearchDebouncer({this.delay = PerformanceConfig.searchDebounce});

  final Duration delay;

  Timer? _timer;
  bool _disposed = false;

  void run(void Function() action) {
    if (_disposed) return;

    _timer?.cancel();

    _timer = Timer(delay, () {
      if (!_disposed) {
        action();
      }
    });
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    _disposed = true;
    cancel();
  }
}
