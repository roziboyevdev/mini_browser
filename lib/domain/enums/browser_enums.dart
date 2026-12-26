import 'package:flutter/material.dart';

/// Lifecycle states for a single browser tab's page load.
enum BrowserLoadStatus {
  idle('Tayyor'),
  loading('Yuklanmoqda'),
  loaded('Yuklandi'),
  error('Xatolik');

  const BrowserLoadStatus(this.label);

  final String label;

  bool get isBusy => this == BrowserLoadStatus.loading;
  bool get hasError => this == BrowserLoadStatus.error;
}

/// User-initiated navigation commands executed through [BrowserEngine].
enum NavigationCommand {
  back('Orqaga', Icons.arrow_back_rounded),
  forward('Oldinga', Icons.arrow_forward_rounded),
  reload('Yangilash', Icons.refresh_rounded),
  stop("To'xtatish", Icons.close_rounded),
  home('Bosh sahifa', Icons.home_rounded);

  const NavigationCommand(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Transport security classification derived from the active [Uri].
enum ConnectionSecurity {
  secure('Xavfsiz (HTTPS)', Icons.lock_rounded),
  insecure('Himoyalanmagan (HTTP)', Icons.lock_open_rounded),
  local('Mahalliy manzil', Icons.dns_rounded),
  unknown("Yangi sahifa", Icons.search_rounded);

  const ConnectionSecurity(this.label, this.icon);

  final String label;
  final IconData icon;

  bool get isSecure => this == ConnectionSecurity.secure;

  /// Resolves the security classification from [uri].
  static ConnectionSecurity fromUri(Uri? uri) {
    if (uri == null || !uri.hasScheme) {
      return ConnectionSecurity.unknown;
    }
    final host = uri.host.toLowerCase();
    if (host == 'localhost' || host == '127.0.0.1' || host == '10.0.2.2') {
      return ConnectionSecurity.local;
    }
    return switch (uri.scheme.toLowerCase()) {
      'https' => ConnectionSecurity.secure,
      'http' => ConnectionSecurity.insecure,
      _ => ConnectionSecurity.unknown,
    };
  }
}

/// Supported search providers for non-URL omnibox queries.
enum SearchEngine {
  google('Google', 'google.com', 'https://www.google.com/search'),
  duckDuckGo('DuckDuckGo', 'duckduckgo.com', 'https://duckduckgo.com/'),
  bing('Bing', 'bing.com', 'https://www.bing.com/search'),
  brave('Brave', 'search.brave.com', 'https://search.brave.com/search');

  const SearchEngine(this.displayName, this.host, this._baseUrl);

  final String displayName;
  final String host;
  final String _baseUrl;

  /// Builds a search URI for [query] using this search engine's query parameter.
  Uri buildSearchUri(String query) {
    final base = Uri.parse(_baseUrl);
    return base.replace(
      queryParameters: {
        ...base.queryParameters,
        'q': query.trim(),
      },
    );
  }
}

/// Sections displayed inside the browser library modal sheet.
enum BrowserLibrarySection {
  bookmarks("Xatcho'plar", Icons.bookmarks_outlined),
  history('Tarix', Icons.history_rounded),
  settings('Sozlamalar', Icons.tune_rounded);

  const BrowserLibrarySection(this.title, this.icon);

  final String title;
  final IconData icon;
}

/// Privacy behavior governing cookie, cache, storage, and history retention.
enum PrivacyMode {
  ephemeral(
    'Maxfiy rejim',
    'Cookie, kesh, localStorage va tarix saqlanmaydi',
    Icons.shield_outlined,
  ),
  standard(
    'Oddiy rejim',
    'Tarix va cookie maʼlumotlari sessiya davomida saqlanadi',
    Icons.public_rounded,
  );

  const PrivacyMode(this.label, this.description, this.icon);

  final String label;
  final String description;
  final IconData icon;

  bool get isEphemeral => this == PrivacyMode.ephemeral;
}

/// Overflow menu actions exposed by the browser toolbar.
enum BrowserMenuOption {
  newTab('Yangi oyna (Tab)', Icons.add_box_outlined),
  burnSession('Sessiyani tozalash', Icons.local_fire_department_outlined),
  toggleBookmark("Xatcho'pga qo'shish / olish", Icons.star_outline_rounded),
  openBookmarks("Xatcho'plar", Icons.bookmarks_outlined),
  openHistory('Tarix', Icons.history_rounded),
  clearData('Kesh va cookie tozalash', Icons.cleaning_services_outlined),
  openSettings('Sozlamalar', Icons.tune_rounded);

  const BrowserMenuOption(this.label, this.icon);

  final String label;
  final IconData icon;
}
