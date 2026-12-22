import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/app_update_service.dart';
import '../../../providers/app_providers.dart';

/// 顯示發現新版本的更新對話框，支援 Android 內建串流下載並啟動安裝
Future<void> showAppUpdateDialog(BuildContext context, AppReleaseInfo release) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _AppUpdateDialog(release: release),
  );
}

class _AppUpdateDialog extends ConsumerStatefulWidget {
  const _AppUpdateDialog({required this.release});

  final AppReleaseInfo release;

  @override
  ConsumerState<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends ConsumerState<_AppUpdateDialog> {
  bool _downloading = false;
  double _progress = 0;
  int _received = 0;
  int _total = 0;
  String? _errorText;

  String _formatMb(int bytes) {
    if (bytes <= 0) return '0 MB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _startDownloadAndInstall() async {
    final apkUrl = widget.release.apkDownloadUrl;
    if (kIsWeb || apkUrl == null || apkUrl.isEmpty) {
      await Clipboard.setData(ClipboardData(text: widget.release.htmlUrl));
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已複製下載頁面連結，請用瀏覽器開啟下載')));
        Navigator.of(context).pop();
      }
      return;
    }

    setState(() {
      _downloading = true;
      _errorText = null;
      _progress = 0;
      _received = 0;
      _total = widget.release.apkSizeBytes;
    });

    try {
      final service = ref.read(appUpdateServiceProvider);
      final apkPath = await service.downloadApk(
        apkUrl,
        onProgress: (p, rec, tot) {
          if (!mounted) return;
          setState(() {
            _progress = p;
            _received = rec;
            if (tot > 0) _total = tot;
          });
        },
      );
      await service.installApk(apkPath);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _errorText = '下載或安裝失敗：$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final release = widget.release;
    final notes = release.releaseNotes.isEmpty
        ? '包含功能優化與問題修正。'
        : release.releaseNotes;

    return AlertDialog(
      title: Text(
        '發現新版本 v${release.version}',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '目前版本：v${AppUpdateService.currentVersion} → 最新版本：v${release.version}',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: context.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 160),
            child: SingleChildScrollView(
              child: Text(
                notes,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: context.textPrimaryColor,
                ),
              ),
            ),
          ),
          if (_downloading) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: _total > 0 ? _progress : null,
                minHeight: 7,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _total > 0
                  ? '下載中 ${(_progress * 100).round()}%（${_formatMb(_received)} / ${_formatMb(_total)}）'
                  : '下載更新檔中...',
              style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
            ),
          ],
          if (_errorText != null) ...[
            const SizedBox(height: 10),
            Text(
              _errorText!,
              style: const TextStyle(fontSize: 12, color: AppColors.expense),
            ),
          ],
        ],
      ),
      actions: [
        if (!_downloading) ...[
          TextButton(
            onPressed: () async {
              await ref
                  .read(autoUpdateSettingsProvider.notifier)
                  .skipVersion(release.version);
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('略過此版'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('稍後'),
          ),
          FilledButton(
            onPressed: _startDownloadAndInstall,
            child: Text(
              (!kIsWeb && release.apkDownloadUrl != null) ? '立即更新' : '複製下載連結',
            ),
          ),
        ],
      ],
    );
  }
}
