import 'package:flutter/services.dart';

import 'share_service.dart';

/// مشاركة النص على المنصات الأصلية (Android / iOS / macOS) عبر MethodChannel
Future<bool> platformShareText(
  String text, {
  String? subject,
  Offset? anchorPosition,
}) async {
  try {
    final ok = await ShareService.channel.invokeMethod<bool>('shareText', {
      'text': text,
      'subject': subject,
      if (anchorPosition != null) 'x': anchorPosition.dx,
      if (anchorPosition != null) 'y': anchorPosition.dy,
    });
    return ok == true;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

/// مشاركة صورة PNG على المنصات الأصلية (Android / iOS / macOS) عبر MethodChannel
Future<bool> platformShareImage(
  Uint8List pngBytes, {
  required String fileName,
  String? subject,
  String? caption,
  Offset? anchorPosition,
}) async {
  try {
    final ok = await ShareService.channel.invokeMethod<bool>('shareImage', {
      'bytes': pngBytes,
      'fileName': fileName,
      'subject': subject,
      'text': caption,
      if (anchorPosition != null) 'x': anchorPosition.dx,
      if (anchorPosition != null) 'y': anchorPosition.dy,
    });
    return ok == true;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

/// دمج الصورة والصوت في ملف MP4 محلي وإرجاع مساره وحجمه للعرض قبل المشاركة
Future<ComposedVideoResult?> platformComposeVideo({
  required Uint8List imageBytes,
  required Uint8List audioBytes,
  required String fileName,
  int bgColor = 0xFF05221B,
  List<double>? progressRect,
}) async {
  try {
    final result = await ShareService.channel
        .invokeMethod<Map<Object?, Object?>>('composeVideo', {
          'imageBytes': imageBytes,
          'audioBytes': audioBytes,
          'fileName': fileName,
          'bgColor': bgColor,
          if (progressRect != null && progressRect.length == 4)
            'progressRect': progressRect,
        });
    if (result == null) return null;
    final path = result['path'] as String?;
    final sizeRaw = result['sizeBytes'];
    if (path == null || path.isEmpty) return null;
    final sizeBytes = sizeRaw is int
        ? sizeRaw
        : (sizeRaw is num ? sizeRaw.toInt() : 0);
    return ComposedVideoResult(filePath: path, sizeBytes: sizeBytes);
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// مشاركة ملف موجود مسبقاً (مثل فيديو MP4 مُجهّز) عبر نافذة النظام
Future<bool> platformShareFile({
  required String filePath,
  required String mimeType,
  String? subject,
  String? caption,
  Offset? anchorPosition,
}) async {
  try {
    final ok = await ShareService.channel.invokeMethod<bool>('shareFile', {
      'path': filePath,
      'mimeType': mimeType,
      'subject': subject,
      'text': caption,
      if (anchorPosition != null) 'x': anchorPosition.dx,
      if (anchorPosition != null) 'y': anchorPosition.dy,
    });
    return ok == true;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

/// دمج الصورة والصوت في فيديو MP4 ومشاركته على المنصات الأصلية (Android / iOS / macOS)
Future<bool> platformShareVideo({
  required Uint8List imageBytes,
  required Uint8List audioBytes,
  required String fileName,
  int bgColor = 0xFF05221B,
  List<double>? progressRect,
  String? subject,
  String? caption,
  Offset? anchorPosition,
}) async {
  try {
    final ok = await ShareService.channel.invokeMethod<bool>('shareVideo', {
      'imageBytes': imageBytes,
      'audioBytes': audioBytes,
      'fileName': fileName,
      'bgColor': bgColor,
      if (progressRect != null && progressRect.length == 4)
        'progressRect': progressRect,
      'subject': subject,
      'text': caption,
      if (anchorPosition != null) 'x': anchorPosition.dx,
      if (anchorPosition != null) 'y': anchorPosition.dy,
    });
    return ok == true;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}
