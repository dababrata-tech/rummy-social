import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class PlatformService {
  static const _channel = MethodChannel('com.rummy.app/platform');

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  static Future<void> startKeepAlive({
    required String title,
    required String text,
  }) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('startKeepAlive', {'title': title, 'text': text});
    } catch (e) {
      debugPrint('startKeepAlive error: $e');
    }
  }

  static Future<void> stopKeepAlive() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('stopKeepAlive');
    } catch (e) {
      debugPrint('stopKeepAlive error: $e');
    }
  }

  static Future<Map<String, dynamic>> getAppVersion() async {
    if (!isAndroid) return {'versionName': '1.1.0', 'versionCode': 2};
    try {
      final res = await _channel.invokeMethod('getAppVersion');
      if (res is Map) return Map<String, dynamic>.from(res);
    } catch (e) {
      debugPrint('getAppVersion error: $e');
    }
    return {'versionName': '1.1.0', 'versionCode': 2};
  }

  static Future<bool> installApk(String path) async {
    if (!isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('installApk', {'path': path});
      return ok == true;
    } catch (e) {
      debugPrint('installApk error: $e');
      return false;
    }
  }

  static Future<void> openBatterySettings() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('openBatterySettings');
    } catch (e) {
      debugPrint('openBatterySettings error: $e');
    }
  }
}
