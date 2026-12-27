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

/// The tab's address changed: the page was committed, possibly after a
/// redirect, or it moved within itself (`history.pushState`, `#fragment`).
final class UrlChangedEvent extends BrowserNavigationEvent {
  const UrlChangedEvent(this.url);
  final Uri url;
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

/// The page tried to open a link the engine cannot render (`intent:`,
/// `market:`, `tel:` …). The navigation was cancelled; [url] is the raw link.
final class ExternalLinkRequestedEvent extends BrowserNavigationEvent {
  const ExternalLinkRequestedEvent(this.url, {this.pageUrl});
  final String url;

  /// Page that is still displayed after the cancellation, when known. It
  /// differs from the last started page if a redirect led to the link.
  final Uri? pageUrl;
}

/// The server answered the page requested as [from] with an HTTP redirect to
/// [to]. The engine follows it on its own; other events report the outcome.
final class ServerRedirectEvent extends BrowserNavigationEvent {
  const ServerRedirectEvent({required this.from, required this.to});

  /// First URL of the redirect chain.
  final Uri from;
  final Uri to;
}
