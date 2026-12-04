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
