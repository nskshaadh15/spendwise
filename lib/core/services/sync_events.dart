import 'dart:async';

class SyncEvents {
  SyncEvents._();

  static final StreamController<void> _controller =
      StreamController<void>.broadcast();

  static Stream<void> get onSyncCompleted => _controller.stream;

  static void notifySyncCompleted() {
    _controller.add(null);
  }
}
