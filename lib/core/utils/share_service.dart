import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/services.dart';

import 'share_service_io.dart'
    if (dart.library.js_interop) 'share_service_web.dart'
    as impl;

/// نتيجة تجهيز فيديو الآية قبل عرضه أو مشاركته
@immutable
class ComposedVideoResult {
  const ComposedVideoResult({required this.filePath, required this.sizeBytes});

  final String filePath;
  final int sizeBytes;
}

/// نتيجة عملية المشاركة
enum ShareOutcome {
  /// تم فتح نافذة المشاركة الأصلية للنظام أو تنزيل الصورة بنجاح
  shared,

  /// تعذر فتح المشاركة الأصلية فتم نسخ النص للحافظة كبديل فوري
  copiedFallback,
}

/// خدمة موحدة لمشاركة الآيات (نصاً أو كصورة PNG) عبر النظام في Android / iOS / macOS / Web
abstract final class ShareService {
  static const MethodChannel channel = MethodChannel(
    'com.itcorner.quran_kareem/share',
  );

  /// مشاركة نص عبر النظام مع بديل تلقائي بالنسخ للحافظة في المنصات غير الداعمة
  static Future<ShareOutcome> shareText(
    String text, {
    String? subject,
    Offset? anchorPosition,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return ShareOutcome.copiedFallback;

    final shared = await impl.platformShareText(
      trimmed,
      subject: subject,
      anchorPosition: anchorPosition,
    );
    if (shared) return ShareOutcome.shared;

    await Clipboard.setData(ClipboardData(text: trimmed));
    return ShareOutcome.copiedFallback;
  }

  /// مشاركة صورة PNG عبر النظام (أو تنزيلها في المتصفح)، مع بديل النسخ النصي عند التعذر
  static Future<ShareOutcome> shareImage(
    Uint8List pngBytes, {
    required String fileName,
    String? subject,
    String? fallbackText,
    Offset? anchorPosition,
  }) async {
    if (pngBytes.isNotEmpty) {
      final shared = await impl.platformShareImage(
        pngBytes,
        fileName: fileName,
        subject: subject,
        caption: fallbackText,
        anchorPosition: anchorPosition,
      );
      if (shared) return ShareOutcome.shared;
    }

    if (fallbackText != null && fallbackText.trim().isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: fallbackText.trim()));
    }
    return ShareOutcome.copiedFallback;
  }

  /// دمج بطاقة الآية (PNG) مع تلاوتها (MP3) في ملف فيديو MP4 محلي جاهز للعرض ثم المشاركة
  static Future<ComposedVideoResult?> composeVideo({
    required Uint8List imageBytes,
    required Uint8List audioBytes,
    required String fileName,
    int bgColor = 0xFF05221B,
    List<double>? progressRect,
  }) async {
    if (imageBytes.isEmpty || audioBytes.isEmpty) return null;
    return impl.platformComposeVideo(
      imageBytes: imageBytes,
      audioBytes: audioBytes,
      fileName: fileName,
      bgColor: bgColor,
      progressRect: progressRect,
    );
  }

  /// مشاركة ملف فيديو MP4 مُجهَّز مسبقاً عبر النظام فوراً دون إعادة ترميز
  static Future<bool> shareVideoFile({
    required String filePath,
    String? subject,
    String? caption,
    Offset? anchorPosition,
  }) async {
    if (filePath.trim().isEmpty) return false;
    return impl.platformShareFile(
      filePath: filePath,
      mimeType: 'video/mp4',
      subject: subject,
      caption: caption,
      anchorPosition: anchorPosition,
    );
  }

  /// دمج بطاقة الآية (PNG) مع تلاوتها (MP3) في فيديو MP4 أصلي ومشاركته عبر النظام
  static Future<bool> shareVideo({
    required Uint8List imageBytes,
    required Uint8List audioBytes,
    required String fileName,
    int bgColor = 0xFF05221B,
    List<double>? progressRect,
    String? subject,
    String? caption,
    Offset? anchorPosition,
  }) async {
    if (imageBytes.isEmpty || audioBytes.isEmpty) return false;
    return impl.platformShareVideo(
      imageBytes: imageBytes,
      audioBytes: audioBytes,
      fileName: fileName,
      bgColor: bgColor,
      progressRect: progressRect,
      subject: subject,
      caption: caption,
      anchorPosition: anchorPosition,
    );
  }
}
