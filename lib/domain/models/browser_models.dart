import 'package:flutter/foundation.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';

/// Immutable domain model representing a single browser tab's state.
@immutable
class BrowserTab {
  const BrowserTab({
    required this.id,
    this.title = 'Yangi sahifa',
    this.url,
    this.status = BrowserLoadStatus.idle,
    this.progress = 0,
    this.canGoBack = false,
    this.canGoForward = false,
    this.errorMessage,
  });

  final String id;
  final String title;
  final Uri? url;
  final BrowserLoadStatus status;
  final int progress;
  final bool canGoBack;
  final bool canGoForward;
  final String? errorMessage;

  ConnectionSecurity get security => ConnectionSecurity.fromUri(url);

  bool get isHomePage => url == null && status == BrowserLoadStatus.idle;

  String get displayTitle {
    if (title.trim().isNotEmpty) return title.trim();
    if (url != null && url!.host.isNotEmpty) return url!.host;
    return 'Yangi sahifa';
  }

  String get displayAddress => url?.toString() ?? '';

  String get displayHost {
    if (url == null) return 'Qidiruv yoki manzil kiriting';
    if (url!.host.isNotEmpty) return url!.host;
    return url.toString();
  }

  BrowserTab copyWith({
    String? title,
    Uri? url,
    bool clearUrl = false,
    BrowserLoadStatus? status,
    int? progress,
    bool? canGoBack,
    bool? canGoForward,
    String? errorMessage,
    bool clearError = false,
  }) {
    return BrowserTab(
      id: id,
      title: title ?? this.title,
      url: clearUrl ? null : (url ?? this.url),
      status: status ?? this.status,
      progress: progress ?? this.progress,
      canGoBack: canGoBack ?? this.canGoBack,
      canGoForward: canGoForward ?? this.canGoForward,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BrowserTab &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          url == other.url &&
          status == other.status &&
          progress == other.progress &&
          canGoBack == other.canGoBack &&
          canGoForward == other.canGoForward &&
          errorMessage == other.errorMessage;

  @override
  int get hashCode => Object.hash(
        id,
        title,
        url,
        status,
        progress,
        canGoBack,
        canGoForward,
        errorMessage,
      );
}

/// Immutable saved bookmark model.
@immutable
class BookmarkItem {
  const BookmarkItem({
    required this.id,
    required this.title,
    required this.url,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String url;
  final DateTime createdAt;

  String get host => Uri.tryParse(url)?.host ?? url;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BookmarkItem &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          url == other.url;

  @override
  int get hashCode => Object.hash(id, title, url);
}

/// Immutable browsing history entry.
@immutable
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.title,
    required this.url,
    required this.visitedAt,
  });

  final String id;
  final String title;
  final String url;
  final DateTime visitedAt;

  String get host => Uri.tryParse(url)?.host ?? url;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HistoryEntry &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          url == other.url;

  @override
  int get hashCode => Object.hash(id, url);
}

/// Immutable browser user preferences.
@immutable
class BrowserSettings {
  const BrowserSettings({
    this.searchEngine = SearchEngine.google,
    this.javaScriptEnabled = true,
    this.privacyMode = PrivacyMode.ephemeral,
  });

  final SearchEngine searchEngine;
  final bool javaScriptEnabled;
  final PrivacyMode privacyMode;

  BrowserSettings copyWith({
    SearchEngine? searchEngine,
    bool? javaScriptEnabled,
    PrivacyMode? privacyMode,
  }) {
    return BrowserSettings(
      searchEngine: searchEngine ?? this.searchEngine,
      javaScriptEnabled: javaScriptEnabled ?? this.javaScriptEnabled,
      privacyMode: privacyMode ?? this.privacyMode,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BrowserSettings &&
          runtimeType == other.runtimeType &&
          searchEngine == other.searchEngine &&
          javaScriptEnabled == other.javaScriptEnabled &&
          privacyMode == other.privacyMode;

  @override
  int get hashCode =>
      Object.hash(searchEngine, javaScriptEnabled, privacyMode);
}
