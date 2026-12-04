import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'share_service.dart';

/// مشاركة النص على المتصفح عبر Web Share API (`navigator.share`) عند دعمها
Future<bool> platformShareText(
  String text, {
  String? subject,
  Offset? anchorPosition,
}) async {
  try {
    final navigator = globalContext.getProperty<JSObject?>('navigator'.toJS);
    if (navigator == null || !navigator.has('share')) {
      return false;
    }

    final payload = JSObject();
    payload.setProperty('text'.toJS, text.toJS);
    if (subject != null && subject.isNotEmpty) {
      payload.setProperty('title'.toJS, subject.toJS);
    }

    final promise = navigator.callMethod<JSPromise<JSAny?>>(
      'share'.toJS,
      payload,
    );
    await promise.toDart;
    return true;
  } catch (_) {
    return false;
  }
}

/// مشاركة صورة PNG عبر Web Share API للملفات، أو تنزيلها تلقائياً على متصفحات سطح المكتب
Future<bool> platformShareImage(
  Uint8List pngBytes, {
  required String fileName,
  String? subject,
  String? caption,
  Offset? anchorPosition,
}) async {
  try {
    final blobCtor = globalContext.getProperty<JSFunction?>('Blob'.toJS);
    if (blobCtor == null) return false;

    final blobParts = <JSAny>[pngBytes.toJS].toJS;
    final blobOpts = JSObject()..setProperty('type'.toJS, 'image/png'.toJS);
    final blob = blobCtor.callAsConstructor<JSObject>(blobParts, blobOpts);

    // 1. محاولة المشاركة الأصلية بالملفات في المتصفحات الداعمة (Safari / Chrome Mobile)
    final navigator = globalContext.getProperty<JSObject?>('navigator'.toJS);
    final fileCtor = globalContext.getProperty<JSFunction?>('File'.toJS);
    if (navigator != null &&
        fileCtor != null &&
        navigator.has('share') &&
        navigator.has('canShare')) {
      final file = fileCtor.callAsConstructor<JSObject>(
        blobParts,
        fileName.toJS,
        blobOpts,
      );
      final filesArr = <JSAny>[file].toJS;
      final sharePayload = JSObject()..setProperty('files'.toJS, filesArr);
      if (subject != null && subject.isNotEmpty) {
        sharePayload.setProperty('title'.toJS, subject.toJS);
      }
      final canShare = navigator
          .callMethod<JSBoolean>('canShare'.toJS, sharePayload)
          .toDart;
      if (canShare) {
        final promise = navigator.callMethod<JSPromise<JSAny?>>(
          'share'.toJS,
          sharePayload,
        );
        await promise.toDart;
        return true;
      }
    }

    // 2. بديل مباشر على متصفحات سطح المكتب: تنزيل الصورة كملف PNG جاهز للإرسال
    final urlObj = globalContext.getProperty<JSObject?>('URL'.toJS);
    final document = globalContext.getProperty<JSObject?>('document'.toJS);
    if (urlObj == null || document == null) return false;

    final objectUrl = urlObj.callMethod<JSString>(
      'createObjectURL'.toJS,
      blob,
    );
    final link = document.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
    link.setProperty('href'.toJS, objectUrl);
    link.setProperty('download'.toJS, fileName.toJS);
    link.callMethod<JSAny?>('click'.toJS);
    urlObj.callMethod<JSAny?>('revokeObjectURL'.toJS, objectUrl);
    return true;
  } catch (_) {
    return false;
  }
}

/// دمج MP4 غير مدعوم أصلياً في المتصفح دون FFmpeg
Future<ComposedVideoResult?> platformComposeVideo({
  required Uint8List imageBytes,
  required Uint8List audioBytes,
  required String fileName,
  int bgColor = 0xFF05221B,
  List<double>? progressRect,
}) async {
  return null;
}

/// مشاركة ملف محلي غير مدعومة في المتصفح
Future<bool> platformShareFile({
  required String filePath,
  required String mimeType,
  String? subject,
  String? caption,
  Offset? anchorPosition,
}) async {
  return false;
}

/// دمج MP4 غير مدعوم أصلياً في المتصفح دون FFmpeg، فنُرجع false للعودة لبديل مشاركة الصورة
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
  return false;
}
