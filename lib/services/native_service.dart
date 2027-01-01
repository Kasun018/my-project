import 'package:flutter/services.dart';

class OpenUrlResult {
  final bool opened;
  final bool usedChrome;
  final String? error;

  const OpenUrlResult({
    required this.opened,
    required this.usedChrome,
    this.error,
  });
}

class IncomingPayload {
  final String type; // 'shared_text' | 'quick_save_clipboard'
  final String text;
  final String title;

  const IncomingPayload({
    required this.type,
    this.text = '',
    this.title = '',
  });

  factory IncomingPayload.fromMap(Map<dynamic, dynamic> map) {
    return IncomingPayload(
      type: (map['type'] ?? '').toString(),
      text: (map['text'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
    );
  }
}

class NativeService {
  NativeService._();
  static final NativeService instance = NativeService._();

  static const MethodChannel _channel =
      MethodChannel('com.kasun.linkvault/native');

  void setIncomingHandler(void Function(IncomingPayload payload) onIncoming) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onIncomingAction' && call.arguments is Map) {
        final payload = IncomingPayload.fromMap(call.arguments as Map);
        onIncoming(payload);
      }
    });
  }

  Future<IncomingPayload?> getInitialIncoming() async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getInitialIncoming',
      );
      if (result == null) return null;
      return IncomingPayload.fromMap(result);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<OpenUrlResult> openUrl(String url, {bool preferChrome = true}) async {
    try {
      final method = preferChrome ? 'openInChrome' : 'openInDefaultBrowser';
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        method,
        {'url': url},
      );
      if (result == null) {
        return const OpenUrlResult(
          opened: false,
          usedChrome: false,
          error: 'Could not launch browser',
        );
      }
      return OpenUrlResult(
        opened: result['opened'] == true,
        usedChrome: result['usedChrome'] == true,
        error: result['error'] as String?,
      );
    } on PlatformException catch (e) {
      return OpenUrlResult(
        opened: false,
        usedChrome: false,
        error: e.message ?? 'Unable to open link',
      );
    } on MissingPluginException {
      return const OpenUrlResult(
        opened: false,
        usedChrome: false,
        error: 'Browser launcher is only available on Android',
      );
    }
  }

  Future<void> shareText(String text, {String? subject}) async {
    try {
      await _channel.invokeMethod('shareText', {
        'text': text,
        'subject': subject,
      });
    } on PlatformException {
      // Ignored gracefully
    } on MissingPluginException {
      // Ignored gracefully in tests/non-Android
    }
  }

  Future<bool> exportJsonFile({
    required String fileName,
    required String content,
  }) async {
    final result = await _channel.invokeMethod<bool>('exportJsonFile', {
      'fileName': fileName,
      'content': content,
    });
    return result == true;
  }

  Future<String?> importJsonFile() async {
    return _channel.invokeMethod<String>('importJsonFile');
  }
}
