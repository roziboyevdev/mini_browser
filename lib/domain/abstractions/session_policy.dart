import 'package:mini_browser/domain/abstractions/browser_engine.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';

/// Policy abstraction defining how cookies, cache, storage, and history are handled.
abstract interface class SessionPrivacyPolicy {
  bool get shouldRecordHistory;

  Future<void> onTabCreated(BrowserEngine engine);

  Future<void> onTabResetOrClosed(BrowserEngine engine);

  /// Factory helper mapping [PrivacyMode] to its concrete policy strategy.
  static SessionPrivacyPolicy fromMode(PrivacyMode mode) {
    return switch (mode) {
      PrivacyMode.ephemeral => const EphemeralSessionPolicy(),
      PrivacyMode.standard => const StandardSessionPolicy(),
    };
  }
}

/// Non-persistent policy that clears cookies, cache, and storage and skips history.
final class EphemeralSessionPolicy implements SessionPrivacyPolicy {
  const EphemeralSessionPolicy();

  @override
  bool get shouldRecordHistory => false;

  @override
  Future<void> onTabCreated(BrowserEngine engine) => engine.clearBrowsingData();

  @override
  Future<void> onTabResetOrClosed(BrowserEngine engine) =>
      engine.clearBrowsingData();
}

/// Standard policy retaining browsing history and session cookies until cleared.
final class StandardSessionPolicy implements SessionPrivacyPolicy {
  const StandardSessionPolicy();

  @override
  bool get shouldRecordHistory => true;

  @override
  Future<void> onTabCreated(BrowserEngine engine) async {}

  @override
  Future<void> onTabResetOrClosed(BrowserEngine engine) async {}
}
