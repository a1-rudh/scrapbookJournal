package dev.scrapbookjournal.notebook

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.ext.SdkExtensions
import android.provider.MediaStore
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/**
 * Shows Android's photo picker, or on older phones its file chooser for
 * pictures. The app needs no permission for this: it only gets the picture
 * the user picks.
 */
class PictureFiles(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val worker = Executors.newSingleThreadExecutor()
    private var waiting: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "choose") return result.notImplemented()
        if (waiting != null) return result.error(NAME, "Busy", null)
        val intent = if (hasPhotoPicker()) {
            Intent(MediaStore.ACTION_PICK_IMAGES)
        } else {
            Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .setType("image/*")
        }
        waiting = result
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQUEST)
        } catch (error: Exception) {
            waiting = null
            result.error(NAME, error.javaClass.simpleName, null)
        }
    }

    /** Returns false if the answer belongs to something else. */
    fun onActivityResult(request: Int, code: Int, data: Intent?): Boolean {
        if (request != REQUEST) return false
        // Nothing waits if Android closed the app in the meantime.
        val result = waiting ?: return true
        waiting = null
        val uri = if (code == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            result.success(null)
            return true
        }
        worker.execute {
            try {
                val files = activity.contentResolver
                val type = files.getType(uri)
                val bytes = checkNotNull(files.openInputStream(uri)).use { input ->
                    val output = ByteArrayOutputStream()
                    val buffer = ByteArray(1 shl 16)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        output.write(buffer, 0, count)
                        // Stop reading a file that is too big for a picture.
                        if (output.size() > MAX_BYTES) throw TooBig()
                    }
                    output.toByteArray()
                }
                activity.runOnUiThread {
                    result.success(mapOf("bytes" to bytes, "type" to type))
                }
            } catch (error: Exception) {
                // Only the kind of error: its message could hold a file name
                // (PN-SEC-020).
                activity.runOnUiThread {
                    result.error(NAME, error.javaClass.simpleName, null)
                }
            }
        }
        return true
    }

    private fun hasPhotoPicker(): Boolean =
        Build.VERSION.SDK_INT >= 33 ||
            (Build.VERSION.SDK_INT >= 30 &&
                SdkExtensions.getExtensionVersion(Build.VERSION_CODES.R) >= 2)

    private class TooBig : Exception()

    private companion object {
        const val NAME = "picture_files"
        const val REQUEST = 4202

        /** The same as PageRepository.maxPictureBytes. */
        const val MAX_BYTES = 50 shl 20
    }
}
