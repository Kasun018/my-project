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

class AuthResult {
  final bool success;
  final String? error;

  const AuthResult({
    required this.success,
    this.error,
  });
}

class IncomingPayload {
  final String type; // 'shared_text' | 'quick_save_clipboard' | 'open_reminder'
  final String text;
  final String title;
  final String linkId;
  final bool isPrivate;

  const IncomingPayload({
    required this.type,
    this.text = '',
    this.title = '',
    this.linkId = '',
    this.isPrivate = false,
  });

  factory IncomingPayload.fromMap(Map<dynamic, dynamic> map) {
    return IncomingPayload(
      type: (map['type'] ?? '').toString(),
      text: (map['text'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      linkId: (map['linkId'] ?? '').toString(),
      isPrivate: (map['isPrivate'] ?? '').toString() == 'true',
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

  Future<void> setPrivacyScreen(bool enabled) async {
    try {
      await _channel.invokeMethod('setPrivacyScreen', {'enabled': enabled});
    } on PlatformException {
      // Ignored
    } on MissingPluginException {
      // Ignored in tests
    }
  }

  Future<bool> canAuthenticate() async {
    try {
      final result = await _channel.invokeMethod<bool>('canAuthenticate');
      return result == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<AuthResult> authenticate({
    String title = 'Unlock LinkVault',
    String subtitle = 'Verify your identity to continue',
  }) async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'authenticate',
        {'title': title, 'subtitle': subtitle},
      );
      if (result == null) {
        return const AuthResult(success: false, error: 'Authentication failed');
      }
      return AuthResult(
        success: result['success'] == true,
        error: result['error'] as String?,
      );
    } on PlatformException catch (e) {
      return AuthResult(success: false, error: e.message);
    } on MissingPluginException {
      return const AuthResult(success: true);
    }
  }

  Future<String?> encryptLocal(String plainText) async {
    try {
      return await _channel.invokeMethod<String>('encryptLocal', {
        'plainText': plainText,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<String?> decryptLocal(String cipherText) async {
    try {
      return await _channel.invokeMethod<String>('decryptLocal', {
        'cipherText': cipherText,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<String> encryptBackup(String plainText, String passphrase) async {
    final result = await _channel.invokeMethod<String>('encryptBackup', {
      'plainText': plainText,
      'passphrase': passphrase,
    });
    if (result == null) {
      throw Exception('Failed to encrypt backup');
    }
    return result;
  }

  Future<String> decryptBackup(String cipherText, String passphrase) async {
    final result = await _channel.invokeMethod<String>('decryptBackup', {
      'cipherText': cipherText,
      'passphrase': passphrase,
    });
    if (result == null) {
      throw Exception('Failed to decrypt backup');
    }
    return result;
  }

  Future<bool> requestNotificationPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>(
        'requestNotificationPermission',
      );
      return granted == true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  Future<void> scheduleReminder({
    required String id,
    required String title,
    required String url,
    required DateTime triggerAt,
    bool isPrivate = false,
  }) async {
    try {
      await _channel.invokeMethod('scheduleReminder', {
        'id': id,
        'title': title,
        'url': url,
        'triggerAtMs': triggerAt.millisecondsSinceEpoch,
        'isPrivate': isPrivate,
      });
    } on MissingPluginException {
      // Ignored in tests
    } on PlatformException {
      // Ignored
    }
  }

  Future<void> cancelReminder(String id) async {
    try {
      await _channel.invokeMethod('cancelReminder', {'id': id});
    } on MissingPluginException {
      // Ignored in tests
    } on PlatformException {
      // Ignored
    }
  }
}
