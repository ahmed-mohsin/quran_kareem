package com.itcorner.quran_kareem

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.media.Image
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Build
import java.io.File
import java.nio.ByteBuffer
import kotlin.math.PI
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * مولّد فيديو MP4 عالي الدقة (Full HD H.264 + AAC) يدمج بطاقة الآية المصورة مع تلاوة الآية (MP3)
 * باستخدام COLOR_FormatYUV420Flexible مع توقيت PTS دقيق لكل إطار لضمان جودة حادة وخالية من التشويش.
 */
object AyahVideoComposer {

    private data class EncodedSample(
        val data: ByteArray,
        val ptsUs: Long,
        val flags: Int
    )

    private data class AudioTrackResult(
        val format: MediaFormat,
        val samples: List<EncodedSample>,
        val durationUs: Long
    )

    private data class VideoTrackResult(
        val format: MediaFormat,
        val samples: List<EncodedSample>
    )

    private data class YuvFrame(
        val width: Int,
        val height: Int,
        val y: ByteArray,
        val u: ByteArray,
        val v: ByteArray
    )

    private data class PreparedVideoFrame(
        val bitmap: Bitmap,
        val progressRectPx: RectF?
    )

    fun compose(
        pngBytes: ByteArray,
        mp3Bytes: ByteArray,
        cacheDir: File,
        outputFile: File,
        bgColorInt: Int = Color.rgb(0x05, 0x22, 0x1B),
        progressRectNorm: FloatArray? = null
    ) {
        val tempMp3 = File(cacheDir, "ayah_temp_${System.currentTimeMillis()}.mp3")
        try {
            tempMp3.writeBytes(mp3Bytes)

            // 1. تحويل ملف التلاوة MP3 إلى مسار AAC-LC وحساب المدة الزمنية بدقة
            val audioTrack = transcodeMp3ToAac(tempMp3)

            // 2. تجهيز صورة البطاقة بأبعاد عالية الدقة (مضاعفات ١٦) وتشفيرها إلى H.264 مع تحريك شريط التقدّم الإسلامي
            val prepared = prepareVideoBitmap(pngBytes, bgColorInt, progressRectNorm)
            val videoTrack = try {
                encodeBitmapToH264HighQuality(
                    bitmap = prepared.bitmap,
                    durationUs = audioTrack.durationUs,
                    progressRectPx = prepared.progressRectPx
                )
            } finally {
                prepared.bitmap.recycle()
            }

            // 3. دمج مساري الفيديو والصوت داخل ملف MP4 قياسي
            if (outputFile.exists()) {
                outputFile.delete()
            }
            outputFile.parentFile?.mkdirs()

            val muxer = MediaMuxer(
                outputFile.absolutePath,
                MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4
            )
            try {
                val videoTrackIdx = muxer.addTrack(videoTrack.format)
                val audioTrackIdx = muxer.addTrack(audioTrack.format)
                muxer.start()

                val info = MediaCodec.BufferInfo()
                for (sample in videoTrack.samples) {
                    info.set(0, sample.data.size, sample.ptsUs, sample.flags)
                    muxer.writeSampleData(videoTrackIdx, ByteBuffer.wrap(sample.data), info)
                }
                for (sample in audioTrack.samples) {
                    info.set(0, sample.data.size, sample.ptsUs, sample.flags)
                    muxer.writeSampleData(audioTrackIdx, ByteBuffer.wrap(sample.data), info)
                }
                muxer.stop()
            } finally {
                muxer.release()
            }
        } finally {
            tempMp3.delete()
        }
    }

    private fun prepareVideoBitmap(
        pngBytes: ByteArray,
        bgColorInt: Int,
        progressRectNorm: FloatArray?
    ): PreparedVideoFrame {
        val raw = BitmapFactory.decodeByteArray(pngBytes, 0, pngBytes.size)
            ?: throw IllegalArgumentException("Failed to decode PNG image bytes")

        // أبعاد Full HD مضاعفة لـ ١٦ لضمان أعلى وضوح وتوافق كامل مع جميع معالجات الفيديو
        val targetWidth = 1088
        val horizontalMargin = 20f
        val verticalMargin = 20f
        val maxContentWidth = targetWidth - horizontalMargin * 2
        val scale = maxContentWidth / raw.width.toFloat()
        val scaledHeight = raw.height * scale

        val rawTargetHeight = max(1088, (scaledHeight + verticalMargin * 2).toInt())
        val targetHeight = ((rawTargetHeight + 15) / 16) * 16

        val outBitmap = Bitmap.createBitmap(targetWidth, targetHeight, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(outBitmap)
        canvas.drawColor(bgColorInt)

        val left = (targetWidth - raw.width * scale) / 2f
        val top = (targetHeight - scaledHeight) / 2f
        val dst = RectF(left, top, left + raw.width * scale, top + scaledHeight)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG or Paint.DITHER_FLAG)
        canvas.drawBitmap(raw, null, dst, paint)
        raw.recycle()

        val progressRectPx = if (progressRectNorm != null && progressRectNorm.size == 4) {
            val l = dst.left + progressRectNorm[0].coerceIn(0f, 1f) * dst.width()
            val t = dst.top + progressRectNorm[1].coerceIn(0f, 1f) * dst.height()
            val w = progressRectNorm[2].coerceIn(0f, 1f) * dst.width()
            val h = progressRectNorm[3].coerceIn(0f, 1f) * dst.height()
            if (w > 24f && h > 10f) RectF(l, t, l + w, t + h) else null
        } else {
            null
        }
        return PreparedVideoFrame(outBitmap, progressRectPx)
    }

    /**
     * تحويل الصورة إلى YUV420 بمعيار BT.709 عالي الدقة مع متوسط 2×2 لقنوات اللون
     * لتجنب أي تشوه لوني حول حواف الخط العربي الأخضر.
     */
    private fun bitmapToYuv420Bt709(bitmap: Bitmap): YuvFrame {
        val width = bitmap.width
        val height = bitmap.height
        val pixels = IntArray(width * height)
        bitmap.getPixels(pixels, 0, width, 0, 0, width, height)

        val yPlane = ByteArray(width * height)
        val chromaW = width / 2
        val chromaH = height / 2
        val uPlane = ByteArray(chromaW * chromaH)
        val vPlane = ByteArray(chromaW * chromaH)

        var yIdx = 0
        for (row in 0 until height) {
            val rowOffset = row * width
            for (col in 0 until width) {
                val p = pixels[rowOffset + col]
                val r = (p shr 16) and 0xFF
                val g = (p shr 8) and 0xFF
                val b = p and 0xFF
                val yVal = (((47 * r + 157 * g + 16 * b + 128) shr 8) + 16).coerceIn(16, 235)
                yPlane[yIdx++] = yVal.toByte()
            }
        }

        var uvIdx = 0
        for (row in 0 until height step 2) {
            val r0 = row * width
            val r1 = (row + 1) * width
            for (col in 0 until width step 2) {
                var rSum = 0
                var gSum = 0
                var bSum = 0
                val p00 = pixels[r0 + col]
                val p01 = pixels[r0 + col + 1]
                val p10 = pixels[r1 + col]
                val p11 = pixels[r1 + col + 1]

                rSum += ((p00 shr 16) and 0xFF) + ((p01 shr 16) and 0xFF) +
                    ((p10 shr 16) and 0xFF) + ((p11 shr 16) and 0xFF)
                gSum += ((p00 shr 8) and 0xFF) + ((p01 shr 8) and 0xFF) +
                    ((p10 shr 8) and 0xFF) + ((p11 shr 8) and 0xFF)
                bSum += (p00 and 0xFF) + (p01 and 0xFF) +
                    (p10 and 0xFF) + (p11 and 0xFF)

                val r = (rSum + 2) shr 2
                val g = (gSum + 2) shr 2
                val b = (bSum + 2) shr 2

                val uVal = (((-26 * r - 87 * g + 112 * b + 128) shr 8) + 128).coerceIn(16, 240)
                val vVal = (((112 * r - 102 * g - 10 * b + 128) shr 8) + 128).coerceIn(16, 240)
                uPlane[uvIdx] = uVal.toByte()
                vPlane[uvIdx] = vVal.toByte()
                uvIdx++
            }
        }

        return YuvFrame(width, height, yPlane, uPlane, vPlane)
    }

    private fun writeYuvToMediaImage(image: Image, frame: YuvFrame) {
        val planes = image.planes
        // قناة الإضاءة Y
        copyPlane(
            src = frame.y,
            srcWidth = frame.width,
            srcHeight = frame.height,
            dst = planes[0].buffer,
            rowStride = planes[0].rowStride,
            pixelStride = planes[0].pixelStride
        )
        // قناتا اللون U و V (يدعم I420 و NV12 و NV21 تلقائياً عبر rowStride و pixelStride)
        val chromaW = frame.width / 2
        val chromaH = frame.height / 2
        copyPlane(
            src = frame.u,
            srcWidth = chromaW,
            srcHeight = chromaH,
            dst = planes[1].buffer,
            rowStride = planes[1].rowStride,
            pixelStride = planes[1].pixelStride
        )
        copyPlane(
            src = frame.v,
            srcWidth = chromaW,
            srcHeight = chromaH,
            dst = planes[2].buffer,
            rowStride = planes[2].rowStride,
            pixelStride = planes[2].pixelStride
        )
    }

    private fun copyPlane(
        src: ByteArray,
        srcWidth: Int,
        srcHeight: Int,
        dst: ByteBuffer,
        rowStride: Int,
        pixelStride: Int
    ) {
        if (pixelStride == 1 && rowStride == srcWidth) {
            dst.position(0)
            dst.put(src, 0, srcWidth * srcHeight)
            return
        }
        for (row in 0 until srcHeight) {
            val srcRowOffset = row * srcWidth
            val dstRowOffset = row * rowStride
            if (pixelStride == 1) {
                dst.position(dstRowOffset)
                dst.put(src, srcRowOffset, srcWidth)
            } else {
                var dstPos = dstRowOffset
                for (col in 0 until srcWidth) {
                    dst.put(dstPos, src[srcRowOffset + col])
                    dstPos += pixelStride
                }
            }
        }
    }

    /**
     * تحديث شريط أفقي ضيق فقط داخل مخزن YUV420 (بمحاذاة زوجية) لكل إطار فيديو،
     * مما يتيح تحريك شريط التقدّم الإسلامي بسرعة فائقة (< 0.5ms للإطار) ودون إعادة تحويل كامل الصورة.
     */
    private fun updateYuvBandBt709(
        bandBitmap: Bitmap,
        pixels: IntArray,
        frame: YuvFrame,
        bandTop: Int
    ) {
        val width = bandBitmap.width
        val bandHeight = bandBitmap.height
        bandBitmap.getPixels(pixels, 0, width, 0, 0, width, bandHeight)

        for (row in 0 until bandHeight) {
            val srcRow = row * width
            val dstRow = (bandTop + row) * width
            for (col in 0 until width) {
                val p = pixels[srcRow + col]
                val r = (p shr 16) and 0xFF
                val g = (p shr 8) and 0xFF
                val b = p and 0xFF
                val yVal = (((47 * r + 157 * g + 16 * b + 128) shr 8) + 16).coerceIn(16, 235)
                frame.y[dstRow + col] = yVal.toByte()
            }
        }

        val chromaW = width / 2
        for (row in 0 until bandHeight step 2) {
            val r0 = row * width
            val r1 = (row + 1) * width
            val dstChromaRow = ((bandTop + row) / 2) * chromaW
            for (col in 0 until width step 2) {
                val p00 = pixels[r0 + col]
                val p01 = pixels[r0 + col + 1]
                val p10 = pixels[r1 + col]
                val p11 = pixels[r1 + col + 1]

                val r = ((((p00 shr 16) and 0xFF) + ((p01 shr 16) and 0xFF) +
                    ((p10 shr 16) and 0xFF) + ((p11 shr 16) and 0xFF)) + 2) shr 2
                val g = ((((p00 shr 8) and 0xFF) + ((p01 shr 8) and 0xFF) +
                    ((p10 shr 8) and 0xFF) + ((p11 shr 8) and 0xFF)) + 2) shr 2
                val b = (((p00 and 0xFF) + (p01 and 0xFF) +
                    (p10 and 0xFF) + (p11 and 0xFF)) + 2) shr 2

                val uVal = (((-26 * r - 87 * g + 112 * b + 128) shr 8) + 128).coerceIn(16, 240)
                val vVal = (((112 * r - 102 * g - 10 * b + 128) shr 8) + 128).coerceIn(16, 240)
                val uvIdx = dstChromaRow + (col / 2)
                frame.u[uvIdx] = uVal.toByte()
                frame.v[uvIdx] = vVal.toByte()
            }
        }
    }

    /**
     * رسم شريط التقدّم الإسلامي الذهبي (كبسولة مدببة الأطراف + معينان طرفيان + حبيبات ذهبية
     * + تعبئة ذهبية متوهجة + نجمة ثمانية تنساب بسلاسة مع التلاوة) بمطابقة تامة لتصميم Flutter.
     */
    private fun drawIslamicProgressBar(canvas: Canvas, rect: RectF, rawProgress: Float) {
        val progress = rawProgress.coerceIn(0f, 1f)
        val w = rect.width()
        val h = rect.height()
        if (w <= 16f || h <= 6f) return
        val cy = rect.centerY()

        val capsuleFill = Color.rgb(0x04, 0x1C, 0x16)
        val trackBg = Color.rgb(0x0B, 0x35, 0x2A)
        val goldDark = Color.rgb(0x8F, 0x70, 0x35)
        val goldMid = Color.rgb(0xD8, 0xB5, 0x68)
        val goldBright = Color.rgb(0xFF, 0xF0, 0xC2)

        // 1. كبسولة إسلامية مدببة الأطراف بخلفية زمردية داكنة وإطار ذهبي رقيق
        val capsuleRect = RectF(rect.left + 1f, rect.top + 1f, rect.right - 1f, rect.bottom - 1f)
        val capsulePath = buildCartouchePath(capsuleRect, h * 0.44f)
        canvas.drawPath(
            capsulePath,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = capsuleFill
                style = Paint.Style.FILL
            }
        )
        canvas.drawPath(
            capsulePath,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(108, 0xD8, 0xB5, 0x68)
                style = Paint.Style.STROKE
                strokeWidth = max(1.6f, h * 0.036f)
            }
        )

        // 2. أبعاد المسار والحلْيتان المعينيتان في الطرفين
        val padX = max(h * 0.72f, 24f)
        val trackLeft = rect.left + padX
        val trackRight = max(trackLeft + 8f, rect.right - padX)
        val trackWidth = trackRight - trackLeft
        val trackHeight = max(6f, h * 0.17f)
        val trackRadius = trackHeight / 2f
        val trackRect = RectF(trackLeft, cy - trackRadius, trackRight, cy + trackRadius)

        drawEndDiamond(canvas, trackLeft - h * 0.30f, cy, h * 0.17f, filled = progress > 0.01f, goldMid, trackBg)
        drawEndDiamond(canvas, trackRight + h * 0.30f, cy, h * 0.17f, filled = progress >= 0.99f, goldMid, trackBg)

        // 3. مسار الخلفية المحفور + الحبيبات الذهبية الدقيقة
        canvas.drawRoundRect(
            trackRect,
            trackRadius,
            trackRadius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = trackBg
                style = Paint.Style.FILL
            }
        )
        canvas.drawRoundRect(
            trackRect,
            trackRadius,
            trackRadius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(98, 0xD8, 0xB5, 0x68)
                style = Paint.Style.STROKE
                strokeWidth = max(1.2f, h * 0.028f)
            }
        )

        val headX = trackLeft + trackWidth * progress
        val beadCount = 13
        val beadRadius = max(1.6f, h * 0.038f)
        val beadPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(90, 0xD8, 0xB5, 0x68)
            style = Paint.Style.FILL
        }
        for (i in 1 until beadCount) {
            val bx = trackLeft + trackWidth * (i.toFloat() / beadCount.toFloat())
            if (bx > headX + h * 0.24f) {
                canvas.drawCircle(bx, cy, beadRadius, beadPaint)
            }
        }

        // 4. التعبئة الذهبية المتدرجة مع التوهج
        if (headX > trackLeft + 2f) {
            val fillRect = RectF(trackLeft, cy - trackRadius, headX, cy + trackRadius)
            val glowRect = RectF(
                fillRect.left - trackRadius * 0.4f,
                fillRect.top - trackRadius * 0.5f,
                fillRect.right + trackRadius * 0.4f,
                fillRect.bottom + trackRadius * 0.5f
            )
            canvas.drawRoundRect(
                glowRect,
                trackHeight,
                trackHeight,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.argb(72, 0xD8, 0xB5, 0x68)
                    maskFilter = BlurMaskFilter(max(4f, h * 0.14f), BlurMaskFilter.Blur.NORMAL)
                }
            )
            canvas.drawRoundRect(
                fillRect,
                trackRadius,
                trackRadius,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    shader = LinearGradient(
                        fillRect.left,
                        cy,
                        fillRect.right,
                        cy,
                        intArrayOf(goldDark, goldMid, goldBright),
                        floatArrayOf(0f, 0.65f, 1f),
                        Shader.TileMode.CLAMP
                    )
                }
            )
        }

        // 5. النجمة الثمانية الذهبية المنسابة عند رأس التقدّم
        val starOuterR = h * 0.33f
        val starInnerR = h * 0.165f
        canvas.drawCircle(
            headX,
            cy,
            starOuterR * 1.15f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(78, 0xFF, 0xF0, 0xC2)
                maskFilter = BlurMaskFilter(max(4f, h * 0.15f), BlurMaskFilter.Blur.NORMAL)
            }
        )
        val starPath = buildStarPath(headX, cy, 8, starOuterR, starInnerR)
        canvas.drawPath(
            starPath,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = capsuleFill
                style = Paint.Style.FILL
            }
        )
        canvas.drawPath(
            starPath,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(92, 0xD8, 0xB5, 0x68)
                style = Paint.Style.FILL
            }
        )
        canvas.drawPath(
            starPath,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = goldBright
                style = Paint.Style.STROKE
                strokeWidth = max(2.0f, h * 0.045f)
            }
        )
        canvas.drawCircle(
            headX,
            cy,
            h * 0.085f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = goldBright
                style = Paint.Style.FILL
            }
        )
    }

    private fun drawEndDiamond(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        radius: Float,
        filled: Boolean,
        goldMid: Int,
        trackBg: Int
    ) {
        val path = Path().apply {
            moveTo(cx, cy - radius)
            lineTo(cx + radius * 1.15f, cy)
            lineTo(cx, cy + radius)
            lineTo(cx - radius * 1.15f, cy)
            close()
        }
        canvas.drawPath(
            path,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (filled) Color.argb(220, 0xD8, 0xB5, 0x68) else trackBg
                style = Paint.Style.FILL
            }
        )
        canvas.drawPath(
            path,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(220, 0xD8, 0xB5, 0x68)
                style = Paint.Style.STROKE
                strokeWidth = max(1.4f, radius * 0.22f)
            }
        )
    }

    private fun buildCartouchePath(r: RectF, tip: Float): Path {
        val midY = r.centerY()
        val t = min(tip, r.width() * 0.22f)
        return Path().apply {
            moveTo(r.left, midY)
            quadTo(r.left + t * 0.45f, r.top, r.left + t, r.top)
            lineTo(r.right - t, r.top)
            quadTo(r.right - t * 0.45f, r.top, r.right, midY)
            quadTo(r.right - t * 0.45f, r.bottom, r.right - t, r.bottom)
            lineTo(r.left + t, r.bottom)
            quadTo(r.left + t * 0.45f, r.bottom, r.left, midY)
            close()
        }
    }

    private fun buildStarPath(
        cx: Float,
        cy: Float,
        points: Int,
        outerR: Float,
        innerR: Float
    ): Path {
        val path = Path()
        val total = points * 2
        val step = PI / points
        for (i in 0 until total) {
            val angle = -PI / 2.0 + i * step
            val r = if (i % 2 == 0) outerR else innerR
            val x = cx + (r * cos(angle)).toFloat()
            val y = cy + (r * sin(angle)).toFloat()
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        path.close()
        return path
    }

    private fun encodeBitmapToH264HighQuality(
        bitmap: Bitmap,
        durationUs: Long,
        progressRectPx: RectF?
    ): VideoTrackResult {
        val width = bitmap.width
        val height = bitmap.height
        val fps = if (progressRectPx != null) 15 else 10
        val frameStepUs = 1_000_000L / fps
        val frameCount = max(fps, ((durationUs + frameStepUs - 1) / frameStepUs).toInt() + 1)
        val yuvFrame = bitmapToYuv420Bt709(bitmap)

        // تجهيز شريط تحديث ضيق لتحريك شريط التقدّم الإسلامي بسرعة فائقة في كل إطار
        val bandTop: Int
        val localBarRect: RectF?
        val baseBandBitmap: Bitmap?
        val workBandBitmap: Bitmap?
        val workBandCanvas: Canvas?
        val bandPixels: IntArray?
        if (progressRectPx != null) {
            val topEven = (floor(progressRectPx.top.toDouble()).toInt() - 10).coerceAtLeast(0) and 1.inv()
            val bottomEven = (((ceil(progressRectPx.bottom.toDouble()).toInt() + 10).coerceAtMost(height) + 1) and 1.inv())
                .coerceAtMost(height)
            val bandH = bottomEven - topEven
            if (bandH >= 4) {
                bandTop = topEven
                localBarRect = RectF(
                    progressRectPx.left,
                    progressRectPx.top - bandTop,
                    progressRectPx.right,
                    progressRectPx.bottom - bandTop
                )
                baseBandBitmap = Bitmap.createBitmap(bitmap, 0, bandTop, width, bandH)
                workBandBitmap = Bitmap.createBitmap(width, bandH, Bitmap.Config.ARGB_8888)
                workBandCanvas = Canvas(workBandBitmap)
                bandPixels = IntArray(width * bandH)
            } else {
                bandTop = 0
                localBarRect = null
                baseBandBitmap = null
                workBandBitmap = null
                workBandCanvas = null
                bandPixels = null
            }
        } else {
            bandTop = 0
            localBarRect = null
            baseBandBitmap = null
            workBandBitmap = null
            workBandCanvas = null
            bandPixels = null
        }

        val encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        val videoFormat = createHighQualityVideoFormat(width, height, fps, useHighProfile = true)

        try {
            encoder.configure(videoFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        } catch (_: Exception) {
            // بعض الأجهزة القديمة لا تدعم AVCProfileHigh فنعود للإعداد القياسي مع نفس الدقة والبت ريت العالي
            val fallbackFormat = createHighQualityVideoFormat(width, height, fps, useHighProfile = false)
            encoder.configure(fallbackFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        }

        encoder.start()

        var outputFormat: MediaFormat? = null
        val samples = mutableListOf<EncodedSample>()
        val outInfo = MediaCodec.BufferInfo()

        fun drain(endOfStream: Boolean) {
            while (true) {
                val outIdx = encoder.dequeueOutputBuffer(outInfo, if (endOfStream) 10_000L else 0L)
                when {
                    outIdx == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                        if (!endOfStream) return
                    }
                    outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        outputFormat = encoder.outputFormat
                    }
                    outIdx >= 0 -> {
                        val outBuf = encoder.getOutputBuffer(outIdx)
                        if (outBuf != null &&
                            outInfo.size > 0 &&
                            (outInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0
                        ) {
                            outBuf.position(outInfo.offset)
                            outBuf.limit(outInfo.offset + outInfo.size)
                            val chunk = ByteArray(outInfo.size)
                            outBuf.get(chunk)
                            val cleanFlags =
                                outInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM.inv()
                            samples.add(
                                EncodedSample(
                                    data = chunk,
                                    ptsUs = max(0L, outInfo.presentationTimeUs),
                                    flags = cleanFlags
                                )
                            )
                        }
                        val eos = (outInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                        encoder.releaseOutputBuffer(outIdx, false)
                        if (eos) return
                    }
                }
            }
        }

        try {
            val yuvByteSize = width * height * 3 / 2
            var frameIdx = 0
            while (frameIdx < frameCount) {
                val inIdx = encoder.dequeueInputBuffer(10_000L)
                if (inIdx >= 0) {
                    val ptsUs = min(durationUs, frameIdx * frameStepUs)
                    if (localBarRect != null &&
                        baseBandBitmap != null &&
                        workBandBitmap != null &&
                        workBandCanvas != null &&
                        bandPixels != null
                    ) {
                        val progress = if (frameCount <= 1) 1f else frameIdx.toFloat() / (frameCount - 1).toFloat()
                        workBandCanvas.drawBitmap(baseBandBitmap, 0f, 0f, null)
                        drawIslamicProgressBar(workBandCanvas, localBarRect, progress)
                        updateYuvBandBt709(workBandBitmap, bandPixels, yuvFrame, bandTop)
                    }
                    val inputImage = encoder.getInputImage(inIdx)
                    if (inputImage != null) {
                        try {
                            writeYuvToMediaImage(inputImage, yuvFrame)
                        } finally {
                            inputImage.close()
                        }
                        val bufCap = encoder.getInputBuffer(inIdx)?.capacity() ?: yuvByteSize
                        encoder.queueInputBuffer(
                            inIdx,
                            0,
                            min(yuvByteSize, bufCap),
                            ptsUs,
                            0
                        )
                    } else {
                        // احتياطي لنسخ YUV420 مباشرة في Buffer إن لم يرجع getInputImage صورة
                        val inBuf = encoder.getInputBuffer(inIdx)!!
                        inBuf.clear()
                        inBuf.put(yuvFrame.y)
                        inBuf.put(yuvFrame.u)
                        inBuf.put(yuvFrame.v)
                        encoder.queueInputBuffer(inIdx, 0, yuvByteSize, ptsUs, 0)
                    }
                    frameIdx++
                }
                drain(endOfStream = false)
            }

            // إرسال علامة نهاية الإطارات
            var eosQueued = false
            while (!eosQueued) {
                val inIdx = encoder.dequeueInputBuffer(10_000L)
                if (inIdx >= 0) {
                    encoder.queueInputBuffer(
                        inIdx,
                        0,
                        0,
                        durationUs,
                        MediaCodec.BUFFER_FLAG_END_OF_STREAM
                    )
                    eosQueued = true
                } else {
                    drain(endOfStream = false)
                }
            }
            drain(endOfStream = true)
        } finally {
            encoder.stop()
            encoder.release()
            baseBandBitmap?.recycle()
            workBandBitmap?.recycle()
        }

        val finalFormat = outputFormat
            ?: throw IllegalStateException("H.264 encoder did not produce output format")
        return VideoTrackResult(format = finalFormat, samples = samples)
    }

    private fun createHighQualityVideoFormat(
        width: Int,
        height: Int,
        fps: Int,
        useHighProfile: Boolean
    ): MediaFormat {
        return MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(
                MediaFormat.KEY_COLOR_FORMAT,
                MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible
            )
            // 8 Mbps مع 10fps يعطي ضغطاً شبه غير فاقد للخطوط الدقيقة والنقوش
            setInteger(MediaFormat.KEY_BIT_RATE, 8_000_000)
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            setInteger(
                MediaFormat.KEY_BITRATE_MODE,
                MediaCodecInfo.EncoderCapabilities.BITRATE_MODE_VBR
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                setInteger(MediaFormat.KEY_COLOR_STANDARD, MediaFormat.COLOR_STANDARD_BT709)
                setInteger(MediaFormat.KEY_COLOR_RANGE, MediaFormat.COLOR_RANGE_LIMITED)
                setInteger(MediaFormat.KEY_COLOR_TRANSFER, MediaFormat.COLOR_TRANSFER_SDR_VIDEO)
            }
            if (useHighProfile) {
                setInteger(
                    MediaFormat.KEY_PROFILE,
                    MediaCodecInfo.CodecProfileLevel.AVCProfileHigh
                )
                setInteger(
                    MediaFormat.KEY_LEVEL,
                    MediaCodecInfo.CodecProfileLevel.AVCLevel4
                )
            }
        }
    }

    private fun transcodeMp3ToAac(mp3File: File): AudioTrackResult {
        val extractor = MediaExtractor()
        extractor.setDataSource(mp3File.absolutePath)

        var audioTrackIndex = -1
        var inputFormat: MediaFormat? = null
        for (i in 0 until extractor.trackCount) {
            val fmt = extractor.getTrackFormat(i)
            val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("audio/")) {
                audioTrackIndex = i
                inputFormat = fmt
                break
            }
        }
        if (audioTrackIndex < 0 || inputFormat == null) {
            extractor.release()
            throw IllegalStateException("No audio track found in ayah MP3")
        }
        extractor.selectTrack(audioTrackIndex)

        val inputMime = inputFormat.getString(MediaFormat.KEY_MIME)!!
        var sampleRate = if (inputFormat.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
            inputFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        } else {
            44100
        }
        var channelCount = if (inputFormat.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
            inputFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        } else {
            1
        }
        val headerDurationUs = if (inputFormat.containsKey(MediaFormat.KEY_DURATION)) {
            inputFormat.getLong(MediaFormat.KEY_DURATION)
        } else {
            0L
        }

        val decoder = MediaCodec.createDecoderByType(inputMime)
        decoder.configure(inputFormat, null, null, 0)
        decoder.start()

        var encoder: MediaCodec? = null
        var outputFormat: MediaFormat? = null
        val aacSamples = mutableListOf<EncodedSample>()
        var totalPcmFrames = 0L

        fun ensureEncoderStarted(): MediaCodec {
            encoder?.let { return it }
            val aacFormat = MediaFormat.createAudioFormat(
                MediaFormat.MIMETYPE_AUDIO_AAC,
                sampleRate,
                channelCount
            ).apply {
                setInteger(
                    MediaFormat.KEY_AAC_PROFILE,
                    MediaCodecInfo.CodecProfileLevel.AACObjectLC
                )
                setInteger(MediaFormat.KEY_BIT_RATE, 160_000)
                setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16_384)
            }
            val created = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
            created.configure(aacFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            created.start()
            encoder = created
            return created
        }

        fun drainEncoder(enc: MediaCodec, endOfStream: Boolean): Boolean {
            val outInfo = MediaCodec.BufferInfo()
            while (true) {
                val outIdx = enc.dequeueOutputBuffer(outInfo, if (endOfStream) 10_000L else 0L)
                when {
                    outIdx == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                        if (!endOfStream) return false
                    }
                    outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        outputFormat = enc.outputFormat
                    }
                    outIdx >= 0 -> {
                        val outBuf = enc.getOutputBuffer(outIdx)
                        if (outBuf != null &&
                            outInfo.size > 0 &&
                            (outInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0
                        ) {
                            outBuf.position(outInfo.offset)
                            outBuf.limit(outInfo.offset + outInfo.size)
                            val chunk = ByteArray(outInfo.size)
                            outBuf.get(chunk)
                            aacSamples.add(
                                EncodedSample(
                                    data = chunk,
                                    ptsUs = max(0L, outInfo.presentationTimeUs),
                                    flags = outInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM.inv()
                                )
                            )
                        }
                        val eos = (outInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                        enc.releaseOutputBuffer(outIdx, false)
                        if (eos) return true
                    }
                }
            }
        }

        fun feedPcmToEncoder(pcmBytes: ByteArray) {
            val enc = ensureEncoderStarted()
            val bytesPerFrame = max(2, channelCount * 2)
            var offset = 0
            while (offset < pcmBytes.size) {
                val inIdx = enc.dequeueInputBuffer(10_000L)
                if (inIdx >= 0) {
                    val inBuf = enc.getInputBuffer(inIdx)!!
                    inBuf.clear()
                    val toCopy = min(inBuf.remaining(), pcmBytes.size - offset)
                    inBuf.put(pcmBytes, offset, toCopy)
                    val ptsUs = (totalPcmFrames * 1_000_000L) / sampleRate
                    enc.queueInputBuffer(inIdx, 0, toCopy, ptsUs, 0)
                    totalPcmFrames += (toCopy / bytesPerFrame)
                    offset += toCopy
                }
                drainEncoder(enc, endOfStream = false)
            }
        }

        val decodeInfo = MediaCodec.BufferInfo()
        var extractorDone = false
        var decoderDone = false

        try {
            while (!decoderDone) {
                if (!extractorDone) {
                    val inIdx = decoder.dequeueInputBuffer(10_000L)
                    if (inIdx >= 0) {
                        val inBuf = decoder.getInputBuffer(inIdx)!!
                        val sampleSize = extractor.readSampleData(inBuf, 0)
                        if (sampleSize < 0) {
                            decoder.queueInputBuffer(
                                inIdx,
                                0,
                                0,
                                0L,
                                MediaCodec.BUFFER_FLAG_END_OF_STREAM
                            )
                            extractorDone = true
                        } else {
                            decoder.queueInputBuffer(
                                inIdx,
                                0,
                                sampleSize,
                                extractor.sampleTime,
                                0
                            )
                            extractor.advance()
                        }
                    }
                }

                val outIdx = decoder.dequeueOutputBuffer(decodeInfo, 10_000L)
                when {
                    outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        val decFmt = decoder.outputFormat
                        if (decFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                            sampleRate = decFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                        }
                        if (decFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                            channelCount = decFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                        }
                    }
                    outIdx >= 0 -> {
                        val outBuf = decoder.getOutputBuffer(outIdx)
                        if (outBuf != null && decodeInfo.size > 0) {
                            outBuf.position(decodeInfo.offset)
                            outBuf.limit(decodeInfo.offset + decodeInfo.size)
                            val pcm = ByteArray(decodeInfo.size)
                            outBuf.get(pcm)
                            feedPcmToEncoder(pcm)
                        }
                        val eos = (decodeInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                        decoder.releaseOutputBuffer(outIdx, false)
                        if (eos) {
                            decoderDone = true
                        }
                    }
                }
            }

            val enc = ensureEncoderStarted()
            var eosQueued = false
            while (!eosQueued) {
                val inIdx = enc.dequeueInputBuffer(10_000L)
                if (inIdx >= 0) {
                    val ptsUs = (totalPcmFrames * 1_000_000L) / sampleRate
                    enc.queueInputBuffer(
                        inIdx,
                        0,
                        0,
                        ptsUs,
                        MediaCodec.BUFFER_FLAG_END_OF_STREAM
                    )
                    eosQueued = true
                } else {
                    drainEncoder(enc, endOfStream = false)
                }
            }
            drainEncoder(enc, endOfStream = true)
        } finally {
            decoder.stop()
            decoder.release()
            encoder?.stop()
            encoder?.release()
            extractor.release()
        }

        val finalFormat = outputFormat
            ?: throw IllegalStateException("AAC encoder did not produce output format")
        val computedDurationUs = (totalPcmFrames * 1_000_000L) / sampleRate
        val finalDurationUs = max(1_000_000L, max(computedDurationUs, headerDurationUs))
        return AudioTrackResult(
            format = finalFormat,
            samples = aacSamples,
            durationUs = finalDurationUs
        )
    }
}
