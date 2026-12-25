import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'platform_service.dart';

class AppUpdateInfo {
  final int versionCode;
  final String versionName;
  final String apkUrl;
  final String releaseNotesBn;
  final String releaseNotesEn;
  final bool forceUpdate;

  const AppUpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    required this.releaseNotesBn,
    required this.releaseNotesEn,
    required this.forceUpdate,
  });

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    return AppUpdateInfo(
      versionCode: (json['versionCode'] as num?)?.toInt() ?? 1,
      versionName: json['versionName'] as String? ?? '1.0.0',
      apkUrl: json['apkUrl'] as String? ?? '',
      releaseNotesBn: json['releaseNotesBn'] as String? ?? '',
      releaseNotesEn: json['releaseNotesEn'] as String? ?? '',
      forceUpdate: json['forceUpdate'] == true,
    );
  }
}

class UpdateService extends ChangeNotifier {
  String currentVersionName = '1.1.0';
  int currentVersionCode = 2;
  AppUpdateInfo? availableUpdate;
  bool checking = false;
  bool downloading = false;
  double downloadProgress = 0;
  String? error;

  Future<void> loadCurrentVersion() async {
    final info = await PlatformService.getAppVersion();
    currentVersionName = info['versionName']?.toString() ?? '1.1.0';
    currentVersionCode = (info['versionCode'] as num?)?.toInt() ?? 2;
    notifyListeners();
  }

  Future<AppUpdateInfo?> checkForUpdate(String serverUrl) async {
    checking = true;
    error = null;
    notifyListeners();
    try {
      await loadCurrentVersion();
      final res = await http
          .get(Uri.parse('$serverUrl/app/version'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final remote = AppUpdateInfo.fromJson(data);
        if (remote.versionCode > currentVersionCode && remote.apkUrl.isNotEmpty) {
          availableUpdate = remote;
        } else {
          availableUpdate = null;
        }
      }
    } catch (e) {
      error = e.toString();
    } finally {
      checking = false;
      notifyListeners();
    }
    return availableUpdate;
  }

  Future<bool> downloadAndInstall(AppUpdateInfo update) async {
    if (downloading || update.apkUrl.isEmpty) return false;
    downloading = true;
    downloadProgress = 0;
    error = null;
    notifyListeners();

    try {
      final cacheDir = await getTemporaryDirectory();
      final updateDir = Directory('${cacheDir.path}/updates');
      if (!await updateDir.exists()) {
        await updateDir.create(recursive: true);
      }
      final apkFile = File('${updateDir.path}/rummy-${update.versionName}.apk');

      final req = http.Request('GET', Uri.parse(update.apkUrl));
      final streamed = await http.Client().send(req);
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        throw Exception('Download failed (HTTP ${streamed.statusCode})');
      }

      final total = streamed.contentLength ?? 0;
      var received = 0;
      final sink = apkFile.openWrite();
      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          downloadProgress = (received / total).clamp(0.0, 1.0);
          notifyListeners();
        }
      }
      await sink.flush();
      await sink.close();

      downloading = false;
      downloadProgress = 1.0;
      notifyListeners();

      final launched = await PlatformService.installApk(apkFile.path);
      if (!launched) {
        error = 'Could not launch Android installer';
        notifyListeners();
      }
      return launched;
    } catch (e) {
      downloading = false;
      error = e.toString();
      notifyListeners();
      return false;
    }
  }
}
