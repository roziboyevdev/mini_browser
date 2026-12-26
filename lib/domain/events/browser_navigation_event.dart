/// Sealed hierarchy of events emitted by a [BrowserEngine] implementation.
sealed class BrowserNavigationEvent {
  const BrowserNavigationEvent();
}

final class PageStartedEvent extends BrowserNavigationEvent {
  const PageStartedEvent(this.url);
  final Uri url;
}

final class PageFinishedEvent extends BrowserNavigationEvent {
  const PageFinishedEvent({
    required this.url,
    this.title,
  });

  final Uri url;
  final String? title;
}

final class ProgressChangedEvent extends BrowserNavigationEvent {
  const ProgressChangedEvent(this.progress);
  final int progress;
}

final class TitleChangedEvent extends BrowserNavigationEvent {
  const TitleChangedEvent(this.title);
  final String title;
}

final class NavigationErrorEvent extends BrowserNavigationEvent {
  const NavigationErrorEvent(this.description);
  final String description;
}

final class NavigationHistoryStateEvent extends BrowserNavigationEvent {
  const NavigationHistoryStateEvent({
    required this.canGoBack,
    required this.canGoForward,
  });

  final bool canGoBack;
  final bool canGoForward;
}
