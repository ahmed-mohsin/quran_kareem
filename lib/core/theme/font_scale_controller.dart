import 'package:flutter/material.dart';

import 'quran_font_family.dart';

/// متحكم حجم الخط ونوع الخط القرآني للقرآن الكريم والأذكار
/// يدعم التكبير والتصغير عبر أزرار (+ / -)، عجلة الماوس، اللمس، واختيار الخط القرآني.
class FontScaleController extends ChangeNotifier {
  FontScaleController({
    double initialScale = 1.0,
    QuranFontFamily initialFont = QuranFontFamily.uthmanicHafs,
  }) : _scale = initialScale.clamp(minScale, maxScale),
       _quranFont = initialFont;

  static const double minScale = 0.72;
  static const double maxScale = 1.90;
  static const double step = 0.08;

  double _scale;
  QuranFontFamily _quranFont;

  double get scale => _scale;
  QuranFontFamily get quranFont => _quranFont;

  int get percentage => (_scale * 100).round();

  void setScale(double newScale) {
    final clamped = newScale.clamp(minScale, maxScale);
    if ((_scale - clamped).abs() < 0.002) return;
    _scale = clamped;
    notifyListeners();
  }

  void increase([double delta = step]) => setScale(_scale + delta);

  void decrease([double delta = step]) => setScale(_scale - delta);

  void reset() => setScale(1.0);

  void setQuranFont(QuranFontFamily font) {
    if (_quranFont == font) return;
    _quranFont = font;
    notifyListeners();
  }

  void cycleQuranFont() {
    final nextIndex = (_quranFont.index + 1) % QuranFontFamily.values.length;
    setQuranFont(QuranFontFamily.values[nextIndex]);
  }
}

/// مزود (InheritedNotifier) للوصول المباشر إلى حجم الخط ونوع الخط من أي مكان في الشجرة
class FontScaleScope extends InheritedNotifier<FontScaleController> {
  const FontScaleScope({
    super.key,
    required FontScaleController controller,
    required super.child,
  }) : super(notifier: controller);

  static FontScaleController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<FontScaleScope>();
    assert(scope != null, 'FontScaleScope not found in widget tree.');
    return scope!.notifier!;
  }
}
