package com.formready.formready

import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val channelName = "com.formready.formready/incoming_file"
    private var methodChannel: MethodChannel? = null
    private var pendingPayload: Map<String, String>? = null

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialIncomingFile" -> {
                    val payload = pendingPayload ?: extractIncomingFile(intent)
                    pendingPayload = null
                    result.success(payload)
                }
                else -> result.notImplemented()
            }
        }

        val initial = extractIncomingFile(intent)
        if (initial != null) {
            pendingPayload = initial
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val incoming = extractIncomingFile(intent) ?: return
        if (methodChannel != null) {
            methodChannel?.invokeMethod("onNewIncomingFile", incoming)
        } else {
            pendingPayload = incoming
        }
    }

    private fun extractIncomingFile(intent: Intent?): Map<String, String>? {
        val action = intent?.action ?: return null
        if (Intent.ACTION_VIEW != action) return null

        val uri: Uri = intent.data ?: return null
        return try {
            val displayName = resolveDisplayName(uri)
            val safeFileName = sanitizeFileName(displayName)
            val targetDir = File(cacheDir, "incoming_docs").apply {
                if (!exists()) mkdirs()
            }
            val outFile = File(targetDir, "${System.currentTimeMillis()}_$safeFileName")

            when (uri.scheme) {
                "file" -> {
                    val sourcePath = uri.path ?: return null
                    val sourceFile = File(sourcePath)
                    if (!sourceFile.exists()) return null
                    sourceFile.copyTo(outFile, overwrite = true)
                }
                "content" -> {
                    val inputStream = contentResolver.openInputStream(uri) ?: return null
                    inputStream.use { input ->
                        FileOutputStream(outFile).use { output ->
                            input.copyTo(output)
                        }
                    }
                }
                else -> return null
            }

            if (!outFile.exists() || outFile.length() == 0L) return null

            mapOf(
                "path" to outFile.absolutePath,
                "name" to safeFileName
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun resolveDisplayName(uri: Uri): String {
        if (uri.scheme == "content") {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (idx >= 0) {
                            val name = cursor.getString(idx)
                            if (!name.isNullOrBlank()) {
                                return name
                            }
                        }
                    }
                }
        }
        val lastSeg = uri.lastPathSegment
        if (!lastSeg.isNullOrBlank()) {
            return lastSeg.substringAfterLast('/')
        }
        return "opened_document.pdf"
    }

    private fun sanitizeFileName(rawName: String): String {
        val cleaned = rawName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        return if (cleaned.isBlank()) "opened_document.pdf" else cleaned
    }
}
