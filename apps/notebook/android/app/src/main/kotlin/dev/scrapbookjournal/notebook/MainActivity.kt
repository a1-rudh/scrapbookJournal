package dev.scrapbookjournal.notebook

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val backupFiles = BackupFiles(this)
    private val pictureFiles = PictureFiles(this)

    @Deprecated("The newer way needs another kind of activity than Flutter's.")
    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!backupFiles.onActivityResult(requestCode, resultCode, data) &&
            !pictureFiles.onActivityResult(requestCode, resultCode, data)
        ) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mindscribe/backup_files")
            .setMethodCallHandler(backupFiles)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mindscribe/picture_files")
            .setMethodCallHandler(pictureFiles)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mindscribe/device_lock")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "folder" -> result.success(filesDir.path)
                        "lock" -> result.success(DeviceLock.lock(call.arguments()!!))
                        "unlock" -> result.success(DeviceLock.unlock(call.arguments()!!))
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    // Only the kind of error: its message could hold details
                    // that don't belong in a log (PN-SEC-020).
                    result.error("device_lock", error.javaClass.simpleName, null)
                }
            }
    }
}
