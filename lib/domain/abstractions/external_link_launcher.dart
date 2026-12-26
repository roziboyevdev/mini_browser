/// Result of handing a non-web link (`intent:`, `market:`, `tel:` …) to the OS.
sealed class ExternalLinkOutcome {
  const ExternalLinkOutcome();
}

/// Another app took over the link.
final class ExternalLinkLaunched extends ExternalLinkOutcome {
  const ExternalLinkLaunched();
}

/// No app could open the link, but it named a web page to show instead.
final class ExternalLinkFallback extends ExternalLinkOutcome {
  const ExternalLinkFallback(this.url);
  final Uri url;
}

/// No app is installed for the link and it offers no web fallback.
final class ExternalLinkNotFound extends ExternalLinkOutcome {
  const ExternalLinkNotFound();
}

/// Opens links the browser engine cannot render in the app that owns them.
abstract interface class ExternalLinkLauncher {
  /// [url] is passed verbatim, exactly as the page requested it.
  Future<ExternalLinkOutcome> open(String url);
}
