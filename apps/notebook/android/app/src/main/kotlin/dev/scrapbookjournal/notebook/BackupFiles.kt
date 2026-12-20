package dev.scrapbookjournal.notebook

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.InputStream
import java.util.concurrent.Executors

/**
 * Shows Android's own screens for choosing where a backup goes and which one
 * to restore. The app needs no permission for this: it can only reach the
 * file the user picks.
 */
class BackupFiles(private val activity: Activity) : MethodChannel.MethodCallHandler {
    /** A call from the app that waits for the user to choose a file. */
    private class Waiting(val isSaving: Boolean, val file: File, val result: MethodChannel.Result)

    private val worker = Executors.newSingleThreadExecutor()
    private var waiting: Waiting? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val isSaving = call.method == "save"
        if (!isSaving && call.method != "choose") return result.notImplemented()
        if (waiting != null) return result.error(NAME, "Busy", null)
        val action = if (isSaving) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT
        val intent = Intent(action)
            .addCategory(Intent.CATEGORY_OPENABLE)
            // Other apps don't know this kind of file, so offer all of them.
            .setType(if (isSaving) "application/octet-stream" else "*/*")
        if (isSaving) intent.putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
        waiting = Waiting(isSaving, File(call.argument<String>("path")!!), result)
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
        val job = waiting ?: return true
        waiting = null
        val uri = if (code == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            job.result.success(null)
            return true
        }
        worker.execute {
            try {
                val answer = if (job.isSaving) save(job.file, uri) else choose(uri, job.file)
                activity.runOnUiThread { job.result.success(answer) }
            } catch (error: Exception) {
                // Only the kind of error: its message could hold a file name
                // (PN-SEC-020).
                activity.runOnUiThread { job.result.error(NAME, error.javaClass.simpleName, null) }
            }
        }
        return true
    }

    /** Returns whether the copy could be read back and is the same. */
    private fun save(file: File, uri: Uri): Boolean {
        val files = activity.contentResolver
        try {
            // "wt" also empties a longer file that was there before.
            checkNotNull(files.openOutputStream(uri, "wt")).use { output ->
                file.inputStream().use { it.copyTo(output) }
            }
        } catch (error: Exception) {
            // Don't leave half a backup that looks like a whole one.
            try {
                DocumentsContract.deleteDocument(files, uri)
            } catch (ignored: Exception) {
            }
            throw error
        }
        return try {
            checkNotNull(files.openInputStream(uri)).use { copy ->
                file.inputStream().use { haveSameBytes(it, copy) }
            }
        } catch (error: Exception) {
            false
        }
    }

    private fun choose(uri: Uri, file: File): Boolean {
        checkNotNull(activity.contentResolver.openInputStream(uri)).use { input ->
            file.outputStream().use { input.copyTo(it) }
        }
        return true
    }

    private fun haveSameBytes(first: InputStream, second: InputStream): Boolean {
        val a = first.buffered()
        val b = second.buffered()
        while (true) {
            val byte = a.read()
            if (byte != b.read()) return false
            if (byte == -1) return true
        }
    }

    private companion object {
        const val NAME = "backup_files"
        const val REQUEST = 4201
    }
}
