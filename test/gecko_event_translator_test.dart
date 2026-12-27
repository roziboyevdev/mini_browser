import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/data/engines/gecko_browser_engine.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';

const String _a = 'https://example.com/a';
const String _b = 'https://example.org/b';

Map<Object?, Object?> _start(String url) => {'type': 'pageStart', 'url': url};
Map<Object?, Object?> _location(String url) => {'type': 'location', 'url': url};
Map<Object?, Object?> _stop({bool success = true}) => {
  'type': 'pageStop',
  'success': success,
};
Map<Object?, Object?> _progress(int value) => {
  'type': 'progress',
  'value': value,
};

void main() {
  late GeckoEventTranslator translator;

  setUp(() => translator = GeckoEventTranslator());

  /// Feeds [events] and describes everything that comes out.
  List<String> translate(List<Map<Object?, Object?>> events) => [
    for (final event in events)
      for (final out in translator.translate(event))
        switch (out) {
          PageStartedEvent(:final url) => 'started $url',
          UrlChangedEvent(:final url) => 'url $url',
          ServerRedirectEvent(:final from, :final to) => '$from -> $to',
          PageFinishedEvent(:final url, :final title) => 'finished $url $title',
          ProgressChangedEvent(:final progress) => 'progress $progress',
          TitleChangedEvent(:final title) => 'title $title',
          NavigationErrorEvent(:final description) => 'error $description',
          ExternalLinkRequestedEvent(:final url, :final pageUrl) =>
            'external $url from $pageUrl',
          NavigationHistoryStateEvent(:final canGoBack, :final canGoForward) =>
            'history $canGoBack $canGoForward',
        },
  ];

  test('the blank page of a new tab stays silent', () {
    expect(translate([_progress(10), _progress(100), _stop()]), isEmpty);
  });

  test('an ordinary load', () {
    expect(
      translate([
        _start(_a),
        _location(_a),
        {'type': 'title', 'value': 'A'},
        _progress(100),
        _stop(),
      ]),
      ['started $_a', 'url $_a', 'title A', 'progress 100', 'finished $_a A'],
    );
  });

  test('a server redirect is reported once, in-page moves are not', () {
    expect(
      translate([_start(_a), _location(_b), _stop(), _location('$_b#x')]),
      [
        'started $_a',
        '$_a -> $_b',
        'url $_b',
        'finished $_b null',
        'url $_b#x',
      ],
    );
  });

  test('the title of the previous page is not reused', () {
    translate([
      _start(_a),
      _location(_a),
      {'type': 'title', 'value': 'A'},
      _stop(),
    ]);
    expect(
      translate([_start(_b), _location(_b), _stop()]).last,
      'finished $_b null',
    );
  });

  test('a failed load stays failed until the next one', () {
    expect(
      translate([
        _start(_a),
        {'type': 'error', 'url': _a, 'reason': 'offline'},
        _progress(100),
        _stop(success: false),
        _start(_a),
        _progress(10),
      ]),
      [
        'started $_a',
        'error Internetga ulanish yo‘q.',
        'started $_a',
        'progress 10',
      ],
    );
  });

  test('an unknown failure still has a readable message', () {
    expect(
      translate([
        {'type': 'error', 'url': null, 'reason': 'brand-new'},
      ]),
      ['error Sahifani yuklab bo‘lmadi.'],
    );
  });

  test('a stopped load ends loading without finishing a page', () {
    expect(translate([_start(_a), _stop(success: false)]), [
      'started $_a',
      'progress 100',
    ]);
  });

  test('app links keep the page on screen and reveal redirects', () {
    translate([_start(_a), _location(_a), _stop()]);
    expect(
      translate([
        _start(_b),
        {
          'type': 'externalLink',
          'url': 'market://details?id=a.b',
          'isRedirect': true,
        },
      ]),
      [
        'started $_b',
        '$_b -> market://details?id=a.b',
        'external market://details?id=a.b from $_a',
      ],
    );
  });

  test('history flags arrive separately and are combined', () {
    expect(
      translate([
        {'type': 'canGoBack', 'value': true},
        {'type': 'canGoForward', 'value': true},
      ]),
      ['history true false', 'history true true'],
    );
  });

  test('malformed events are ignored', () {
    expect(
      translate([
        {},
        {'type': 'location', 'url': null},
        {'type': 'progress'},
        {'type': 'download', 'url': _a},
      ]),
      isEmpty,
    );
  });
}
