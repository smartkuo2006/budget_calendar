import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// GitHub Release 版本資訊模型
class AppReleaseInfo {
  const AppReleaseInfo({
    required this.version,
    required this.tagName,
    required this.releaseNotes,
    required this.htmlUrl,
    this.apkDownloadUrl,
    this.apkSizeBytes = 0,
  });

  final String version;
  final String tagName;
  final String releaseNotes;
  final String htmlUrl;
  final String? apkDownloadUrl;
  final int apkSizeBytes;
}

/// 透過 GitHub Releases 公開 API 檢查並下載更新（免伺服器、完全免費）
class AppUpdateService {
  AppUpdateService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// 目前 App 版本（與 pubspec.yaml 同步）
  static const String currentVersion = '3.0.0';
  static const String repoOwner = 'smartkuo2006';
  static const String repoName = 'budget_calendar';

  /// 僅允許從 GitHub 官方 HTTPS 網域下載更新檔，防止釣魚或降級劫持
  static bool isTrustedUpdateUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    final host = uri.host.toLowerCase();
    return host == 'github.com' ||
        host == 'objects.githubusercontent.com' ||
        host == 'release-assets.githubusercontent.com' ||
        host.endsWith('.githubusercontent.com');
  }

  static final Uri _latestReleaseUri = Uri.parse(
    'https://api.github.com/repos/$repoOwner/$repoName/releases/latest',
  );

  static const MethodChannel _channel = MethodChannel(
    'budget_calendar/updater',
  );

  /// 檢查 GitHub Releases 是否有比目前更新的版本；若無新版則回傳 null
  Future<AppReleaseInfo?> checkForUpdate({
    String installedVersion = currentVersion,
  }) async {
    final response = await _client
        .get(
          _latestReleaseUri,
          headers: const {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'budget_calendar_app',
          },
        )
        .timeout(const Duration(seconds: 8));

    if (response.statusCode == 404) {
      // 尚未建立任何 GitHub Release 時視為已是最新版
      return null;
    }
    if (response.statusCode != 200) {
      throw Exception('檢查更新失敗 (HTTP ${response.statusCode})');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('GitHub Release 回傳格式錯誤');
    }

    final tagName = decoded['tag_name']?.toString().trim() ?? '';
    final normalizedVersion = normalizeVersion(tagName);
    if (normalizedVersion.isEmpty ||
        !isNewerVersion(normalizedVersion, installedVersion)) {
      return null;
    }

    String? apkUrl;
    var apkSize = 0;
    final rawAssets = decoded['assets'];
    if (rawAssets is List) {
      for (final item in rawAssets) {
        if (item is Map) {
          final name = item['name']?.toString().toLowerCase() ?? '';
          if (name.endsWith('.apk')) {
            final candidateUrl = item['browser_download_url']?.toString();
            if (candidateUrl != null && isTrustedUpdateUrl(candidateUrl)) {
              apkUrl = candidateUrl;
              apkSize = (item['size'] as num?)?.toInt() ?? 0;
              break;
            }
          }
        }
      }
    }

    return AppReleaseInfo(
      version: normalizedVersion,
      tagName: tagName,
      releaseNotes: decoded['body']?.toString().trim() ?? '',
      htmlUrl:
          decoded['html_url']?.toString() ??
          'https://github.com/$repoOwner/$repoName/releases',
      apkDownloadUrl: apkUrl,
      apkSizeBytes: apkSize,
    );
  }

  /// 串流下載新版 APK 至本機快取目錄並即時回報進度（僅限 Android / IO 平台）
  Future<String> downloadApk(
    String downloadUrl, {
    required void Function(double progress, int received, int total) onProgress,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError('Web 環境不支援本機 APK 下載安裝');
    }
    if (!isTrustedUpdateUrl(downloadUrl)) {
      throw const FormatException('拒絕下載：更新連結非受信任的 GitHub HTTPS 來源');
    }
    final tempDir = await getTemporaryDirectory();
    final savePath = p.join(tempDir.path, 'budget_calendar_update.apk');
    final file = File(savePath);
    if (await file.exists()) {
      await file.delete();
    }

    final request = http.Request('GET', Uri.parse(downloadUrl));
    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 60));
    final finalUrl = streamed.request?.url.toString() ?? downloadUrl;
    if (!isTrustedUpdateUrl(finalUrl)) {
      throw const FormatException('拒絕下載：重導向目標非受信任的 GitHub HTTPS 來源');
    }
    if (streamed.statusCode != 200) {
      throw Exception('下載 APK 失敗 (HTTP ${streamed.statusCode})');
    }

    final total = streamed.contentLength ?? 0;
    var received = 0;
    final sink = file.openWrite();
    try {
      await for (final chunk in streamed.stream.timeout(
        const Duration(seconds: 60),
      )) {
        sink.add(chunk);
        received += chunk.length;
        final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
        onProgress(progress, received, total);
      }
      await sink.flush();
    } catch (_) {
      await sink.close();
      if (await file.exists()) {
        await file.delete();
      }
      rethrow;
    }
    await sink.close();
    return savePath;
  }

  /// 呼叫 Android 原生 FileProvider 啟動系統安裝畫面
  Future<void> installApk(String filePath) async {
    if (kIsWeb) return;
    await _channel.invokeMethod<void>('installApk', {'path': filePath});
  }

  /// 移除前綴 `v` 與 `+build`（例如 `v2.7.0+10` -> `2.7.0`）
  static String normalizeVersion(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    final plusIdx = cleaned.indexOf('+');
    if (plusIdx >= 0) {
      cleaned = cleaned.substring(0, plusIdx);
    }
    return cleaned.trim();
  }

  /// 比較語意化版本：若 [latest] 嚴格大於 [current] 回傳 true
  static bool isNewerVersion(String latest, String current) {
    final lParts = normalizeVersion(
      latest,
    ).split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final cParts = normalizeVersion(
      current,
    ).split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final maxLen = lParts.length > cParts.length
        ? lParts.length
        : cParts.length;
    for (var i = 0; i < maxLen; i++) {
      final l = i < lParts.length ? lParts[i] : 0;
      final c = i < cParts.length ? cParts[i] : 0;
      if (l != c) return l > c;
    }
    return false;
  }
}
