package com.example.vexa_finance

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

/**
 * Hosts a minimal document picker channel ("vexa/document_picker") used by
 * the CSV importer. It uses the Storage Access Framework
 * (ACTION_OPEN_DOCUMENT): the user picks one file in the system UI and the
 * app gets a one-time read grant for it. No storage permission is
 * requested, nothing is uploaded, and the bytes stay in memory.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "vexa/document_picker"
    private val requestCode = 0x5643 // "VC"
    private val maxBytes = 5 * 1024 * 1024
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "pickText") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pending != null) {
                    result.error("busy", "A picker is already open", null)
                    return@setMethodCallHandler
                }
                pending = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(
                        Intent.EXTRA_MIME_TYPES,
                        arrayOf(
                            "text/csv", "text/comma-separated-values",
                            "text/plain", "text/tab-separated-values",
                            "application/csv", "application/vnd.ms-excel"
                        )
                    )
                }
                try {
                    startActivityForResult(intent, requestCode)
                } catch (e: Exception) {
                    pending = null
                    result.error("unavailable", "No document picker available", null)
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(code: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(code, resultCode, data)
        if (code != requestCode) return
        val result = pending ?: return
        pending = null
        val uri: Uri? = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null) // cancelled
            return
        }
        try {
            var name = "archivo.csv"
            var size = -1L
            contentResolver.query(uri, null, null, null, null)?.use { c ->
                val ni = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                val si = c.getColumnIndex(OpenableColumns.SIZE)
                if (c.moveToFirst()) {
                    if (ni >= 0) name = c.getString(ni) ?: name
                    if (si >= 0 && !c.isNull(si)) size = c.getLong(si)
                }
            }
            if (size > maxBytes) {
                result.error("too_large", "File exceeds 5 MB", null)
                return
            }
            val out = ByteArrayOutputStream()
            contentResolver.openInputStream(uri)?.use { input ->
                val buf = ByteArray(64 * 1024)
                var total = 0
                while (true) {
                    val n = input.read(buf)
                    if (n < 0) break
                    total += n
                    if (total > maxBytes) {
                        result.error("too_large", "File exceeds 5 MB", null)
                        return
                    }
                    out.write(buf, 0, n)
                }
            } ?: run {
                result.error("unreadable", "Could not open the file", null)
                return
            }
            result.success(mapOf("name" to name, "bytes" to out.toByteArray()))
        } catch (e: SecurityException) {
            result.error("denied", "Permission denied for this file", null)
        } catch (e: Exception) {
            result.error("unreadable", "Could not read the file", null)
        }
    }
}
