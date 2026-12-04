package com.itcorner.quran_kareem

import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.itcorner.quran_kareem/share"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "shareText" -> {
                    val text = call.argument<String>("text")?.trim()
                    val subject = call.argument<String>("subject")?.trim()
                    if (text.isNullOrEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val sendIntent = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        putExtra(Intent.EXTRA_TEXT, text)
                        if (!subject.isNullOrEmpty()) {
                            putExtra(Intent.EXTRA_SUBJECT, subject)
                        }
                    }
                    val chooser = Intent.createChooser(sendIntent, subject ?: "مشاركة")
                    startActivity(chooser)
                    result.success(true)
                }

                "shareImage" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName")?.trim().takeUnless { it.isNullOrEmpty() }
                        ?: "ayah_share.png"
                    val subject = call.argument<String>("subject")?.trim()
                    val caption = call.argument<String>("text")?.trim()
                    if (bytes == null || bytes.isEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val dir = File(cacheDir, "shared_images").apply { mkdirs() }
                        val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
                        val outFile = File(dir, safeName)
                        outFile.writeBytes(bytes)
                        val uri = FileProvider.getUriForFile(
                            this,
                            "${packageName}.fileprovider",
                            outFile
                        )
                        val sendIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "image/png"
                            putExtra(Intent.EXTRA_STREAM, uri)
                            if (!caption.isNullOrEmpty()) {
                                putExtra(Intent.EXTRA_TEXT, caption)
                            }
                            if (!subject.isNullOrEmpty()) {
                                putExtra(Intent.EXTRA_SUBJECT, subject)
                            }
                            clipData = ClipData.newRawUri(null, uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        val chooser = Intent.createChooser(sendIntent, subject ?: "مشاركة الآية كصورة")
                        startActivity(chooser)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SHARE_IMAGE_ERROR", e.localizedMessage, null)
                    }
                }

                "composeVideo" -> {
                    val pngBytes = call.argument<ByteArray>("imageBytes")
                    val mp3Bytes = call.argument<ByteArray>("audioBytes")
                    val fileName = call.argument<String>("fileName")?.trim().takeUnless { it.isNullOrEmpty() }
                        ?: "ayah_share.mp4"
                    val bgColorNum = call.argument<Number>("bgColor")
                    val bgColorInt = bgColorNum?.toInt() ?: 0xFF05221B.toInt()
                    val progressRectList = call.argument<List<Number>>("progressRect")
                    val progressRectNorm = if (progressRectList != null && progressRectList.size == 4) {
                        FloatArray(4) { i -> progressRectList[i].toFloat() }
                    } else {
                        null
                    }
                    if (pngBytes == null || pngBytes.isEmpty() || mp3Bytes == null || mp3Bytes.isEmpty()) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            val dir = File(cacheDir, "shared_images").apply { mkdirs() }
                            val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
                            val outFile = File(dir, safeName)
                            AyahVideoComposer.compose(
                                pngBytes = pngBytes,
                                mp3Bytes = mp3Bytes,
                                cacheDir = cacheDir,
                                outputFile = outFile,
                                bgColorInt = bgColorInt,
                                progressRectNorm = progressRectNorm
                            )
                            runOnUiThread {
                                result.success(
                                    mapOf(
                                        "path" to outFile.absolutePath,
                                        "sizeBytes" to outFile.length()
                                    )
                                )
                            }
                        } catch (e: Exception) {
                            runOnUiThread {
                                result.error("COMPOSE_VIDEO_ERROR", e.localizedMessage, null)
                            }
                        }
                    }.start()
                }

                "shareFile" -> {
                    val path = call.argument<String>("path")?.trim()
                    val mimeType = call.argument<String>("mimeType")?.trim().takeUnless { it.isNullOrEmpty() }
                        ?: "video/mp4"
                    val subject = call.argument<String>("subject")?.trim()
                    val caption = call.argument<String>("text")?.trim()
                    if (path.isNullOrEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val file = File(path)
                    if (!file.exists()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val uri = FileProvider.getUriForFile(
                            this,
                            "${packageName}.fileprovider",
                            file
                        )
                        val sendIntent = Intent(Intent.ACTION_SEND).apply {
                            type = mimeType
                            putExtra(Intent.EXTRA_STREAM, uri)
                            if (!caption.isNullOrEmpty()) {
                                putExtra(Intent.EXTRA_TEXT, caption)
                            }
                            if (!subject.isNullOrEmpty()) {
                                putExtra(Intent.EXTRA_SUBJECT, subject)
                            }
                            clipData = ClipData.newRawUri(null, uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        val chooser = Intent.createChooser(
                            sendIntent,
                            subject ?: "مشاركة الفيديو"
                        )
                        startActivity(chooser)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SHARE_FILE_ERROR", e.localizedMessage, null)
                    }
                }

                "shareVideo" -> {
                    val pngBytes = call.argument<ByteArray>("imageBytes")
                    val mp3Bytes = call.argument<ByteArray>("audioBytes")
                    val fileName = call.argument<String>("fileName")?.trim().takeUnless { it.isNullOrEmpty() }
                        ?: "ayah_share.mp4"
                    val bgColorNum = call.argument<Number>("bgColor")
                    val bgColorInt = bgColorNum?.toInt() ?: 0xFF05221B.toInt()
                    val progressRectList = call.argument<List<Number>>("progressRect")
                    val progressRectNorm = if (progressRectList != null && progressRectList.size == 4) {
                        FloatArray(4) { i -> progressRectList[i].toFloat() }
                    } else {
                        null
                    }
                    val subject = call.argument<String>("subject")?.trim()
                    val caption = call.argument<String>("text")?.trim()
                    if (pngBytes == null || pngBytes.isEmpty() || mp3Bytes == null || mp3Bytes.isEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            val dir = File(cacheDir, "shared_images").apply { mkdirs() }
                            val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
                            val outFile = File(dir, safeName)
                            AyahVideoComposer.compose(
                                pngBytes = pngBytes,
                                mp3Bytes = mp3Bytes,
                                cacheDir = cacheDir,
                                outputFile = outFile,
                                bgColorInt = bgColorInt,
                                progressRectNorm = progressRectNorm
                            )
                            val uri = FileProvider.getUriForFile(
                                this,
                                "${packageName}.fileprovider",
                                outFile
                            )
                            runOnUiThread {
                                val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                    type = "video/mp4"
                                    putExtra(Intent.EXTRA_STREAM, uri)
                                    if (!caption.isNullOrEmpty()) {
                                        putExtra(Intent.EXTRA_TEXT, caption)
                                    }
                                    if (!subject.isNullOrEmpty()) {
                                        putExtra(Intent.EXTRA_SUBJECT, subject)
                                    }
                                    clipData = ClipData.newRawUri(null, uri)
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                }
                                val chooser = Intent.createChooser(
                                    sendIntent,
                                    subject ?: "مشاركة الآية كفيديو"
                                )
                                startActivity(chooser)
                                result.success(true)
                            }
                        } catch (e: Exception) {
                            runOnUiThread {
                                result.error("SHARE_VIDEO_ERROR", e.localizedMessage, null)
                            }
                        }
                    }.start()
                }

                else -> result.notImplemented()
            }
        }
    }
}
