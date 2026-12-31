package com.example.budget_calendar

import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "budget_calendar/updater",
        ).setMethodCallHandler { call, result ->
            if (call.method == "installApk") {
                val path = call.argument<String>("path")
                if (path.isNullOrBlank()) {
                    result.error("INVALID_PATH", "APK path is empty", null)
                    return@setMethodCallHandler
                }
                try {
                    // 僅允許安裝位於本 App 私有快取目錄下的更新 APK，防止路徑穿越或任意檔案安裝
                    val expectedFile = File(cacheDir, "budget_calendar_update.apk").canonicalFile
                    val requestedFile = File(path).canonicalFile
                    if (requestedFile != expectedFile || !requestedFile.isFile) {
                        result.error(
                            "UNTRUSTED_PATH",
                            "Only the verified cached update APK can be installed",
                            null,
                        )
                        return@setMethodCallHandler
                    }
                    val contentUri = FileProvider.getUriForFile(
                        this,
                        "$packageName.fileprovider",
                        requestedFile,
                    )
                    val intent = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(
                            contentUri,
                            "application/vnd.android.package-archive",
                        )
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("INSTALL_FAILED", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
