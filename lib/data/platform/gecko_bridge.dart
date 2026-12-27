import 'package:flutter/services.dart';

/// Dart side of `GeckoEngineChannel.kt`: one shared channel for all tabs.
final class GeckoBridge {
  GeckoBridge._();

  static final GeckoBridge instance = GeckoBridge._();

  static const String viewType = 'mini_browser/gecko_view';
  static const MethodChannel _channel = MethodChannel('mini_browser/gecko');

  final Map<int, ValueChanged<Map<Object?, Object?>>> _listeners = {};
  int _lastId = 0;

  /// Opens a native tab and answers its id.
  int createTab({
    required bool javaScriptEnabled,
    String? userAgent,
    Map<String, Object?>? profilePayload,
    required ValueChanged<Map<Object?, Object?>> onEvent,
  }) {
    if (_lastId == 0) _channel.setMethodCallHandler(_handleNativeCall);
    final id = ++_lastId;
    _listeners[id] = onEvent;
    call<void>(id, 'create', {
      'javaScriptEnabled': javaScriptEnabled,
      'userAgent': userAgent,
      'profilePayload': ?profilePayload,
    }).ignore();
    return id;
  }

  void closeTab(int id) {
    _listeners.remove(id);
    call<void>(id, 'close').ignore();
  }

  Future<T?> call<T>(
    int id,
    String method, [
    Map<String, Object?> arguments = const {},
  ]) =>
      _channel.invokeMethod<T>(method, {'id': id, ...arguments});

  Future<Object?> _handleNativeCall(MethodCall call) async {
    final arguments = call.arguments;
    if (call.method == 'onEvent' && arguments is Map) {
      _listeners[arguments['id']]?.call(arguments);
    }
    return null;
  }
}
