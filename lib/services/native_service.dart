import 'package:flutter/services.dart';

class OpenUrlResult {
  final bool opened;
  final bool usedChrome;
  final bool usedNativeApp;
  final String? appName;
  final String? error;

  const OpenUrlResult({
    required this.opened,
    required this.usedChrome,
    this.usedNativeApp = false,
    this.appName,
    this.error,
  });
}

class InstalledAppStatus {
  final String id;
  final String name;
  final bool installed;
  final bool isMedia;

  const InstalledAppStatus({
    required this.id,
    required this.name,
    required this.installed,
    required this.isMedia,
  });

  factory InstalledAppStatus.fromMap(Map<dynamic, dynamic> map) {
    return InstalledAppStatus(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      installed: map['installed'] == true,
      isMedia: map['isMedia'] == true,
    );
  }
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
  final String openMode;
  final bool autoOpen;

  const IncomingPayload({
    required this.type,
    this.text = '',
    this.title = '',
    this.linkId = '',
    this.isPrivate = false,
    this.openMode = 'smart',
    this.autoOpen = false,
  });

  factory IncomingPayload.fromMap(Map<dynamic, dynamic> map) {
    return IncomingPayload(
      type: (map['type'] ?? '').toString(),
      text: (map['text'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      linkId: (map['linkId'] ?? '').toString(),
      isPrivate: (map['isPrivate'] ?? '').toString() == 'true',
      openMode: (map['openMode'] ?? 'smart').toString(),
      autoOpen: (map['autoOpen'] ?? '').toString() == 'true',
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

  Future<OpenUrlResult> openUrl(
    String url, {
    bool preferChrome = true,
    String openMode = 'browser',
    bool autoPlay = true,
  }) async {
    try {
      final method = openMode != 'browser'
          ? 'openSmart'
          : (preferChrome ? 'openInChrome' : 'openInDefaultBrowser');
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        method,
        {
          'url': url,
          'openMode': openMode,
          'preferChrome': preferChrome,
          'autoPlay': autoPlay,
        },
      );
      if (result == null) {
        return const OpenUrlResult(
          opened: false,
          usedChrome: false,
          error: 'Could not launch link',
        );
      }
      return OpenUrlResult(
        opened: result['opened'] == true,
        usedChrome: result['usedChrome'] == true,
        usedNativeApp: result['usedNativeApp'] == true,
        appName: result['appName'] as String?,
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
        error: 'App launcher is only available on Android',
      );
    }
  }

  Future<List<InstalledAppStatus>> getInstalledApps() async {
    try {
      final list = await _channel.invokeMethod<List<dynamic>>('getInstalledApps');
      if (list == null) return const [];
      return list
          .whereType<Map<dynamic, dynamic>>()
          .map(InstalledAppStatus.fromMap)
          .toList();
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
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
    bool autoOpen = false,
    String openMode = 'smart',
    String repeatRule = 'none',
  }) async {
    try {
      await _channel.invokeMethod('scheduleReminder', {
        'id': id,
        'title': title,
        'url': url,
        'triggerAtMs': triggerAt.millisecondsSinceEpoch,
        'isPrivate': isPrivate,
        'autoOpen': autoOpen,
        'openMode': openMode,
        'repeatRule': repeatRule,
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

  Future<ReminderPermissionStatus?> getReminderPermissionStatus() async {
    try {
      final map = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getReminderPermissionStatus',
      );
      if (map == null) return null;
      return ReminderPermissionStatus.fromMap(map);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> openExactAlarmSettings() async {
    try {
      await _channel.invokeMethod('openExactAlarmSettings');
    } on MissingPluginException {
      // Ignored in tests
    } on PlatformException {
      // Ignored
    }
  }

  Future<void> openOverlaySettings() async {
    try {
      await _channel.invokeMethod('openOverlaySettings');
    } on MissingPluginException {
      // Ignored in tests
    } on PlatformException {
      // Ignored
    }
  }

  Future<void> openFullScreenIntentSettings() async {
    try {
      await _channel.invokeMethod('openFullScreenIntentSettings');
    } on MissingPluginException {
      // Ignored in tests
    } on PlatformException {
      // Ignored
    }
  }

  Future<void> openBatteryOptimizationSettings() async {
    try {
      await _channel.invokeMethod('openBatteryOptimizationSettings');
    } on MissingPluginException {
      // Ignored in tests
    } on PlatformException {
      // Ignored
    }
  }
}

class ReminderPermissionStatus {
  final bool notifications;
  final bool exactAlarms;
  final bool drawOverlays;
  final bool fullScreenIntent;
  final bool ignoringBatteryOptimizations;

  const ReminderPermissionStatus({
    required this.notifications,
    required this.exactAlarms,
    required this.drawOverlays,
    required this.fullScreenIntent,
    required this.ignoringBatteryOptimizations,
  });

  bool get allReady =>
      notifications &&
      exactAlarms &&
      drawOverlays &&
      fullScreenIntent &&
      ignoringBatteryOptimizations;

  factory ReminderPermissionStatus.fromMap(Map<dynamic, dynamic> map) {
    return ReminderPermissionStatus(
      notifications: map['notifications'] == true,
      exactAlarms: map['exactAlarms'] == true,
      drawOverlays: map['drawOverlays'] == true,
      fullScreenIntent: map['fullScreenIntent'] == true,
      ignoringBatteryOptimizations:
          map['ignoringBatteryOptimizations'] == true,
    );
  }
}

