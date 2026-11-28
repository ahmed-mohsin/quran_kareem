import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// نموذج حديث نبوي شريف من الأربعين النووية مع شرحه
@immutable
class HadithItem {
  const HadithItem({
    required this.number,
    required this.ordinal,
    required this.title,
    required this.text,
    required this.explanation,
  });

  final int number;
  final String ordinal;
  final String title;
  final String text;
  final String explanation;
}

/// مستودع قسم الحديث الشريف (الأربعون النووية كاملة دون اتصال)
class HadithRepository extends ChangeNotifier {
  HadithRepository._();

  static final HadithRepository instance = HadithRepository._();

  static const String assetPath = 'assets/hadith/nawawi_40.json';

  final List<HadithItem> _hadiths = <HadithItem>[];
  Future<void>? _loadFuture;
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;

  List<HadithItem> get nawawiHadiths =>
      _hadiths.isNotEmpty ? _hadiths : _fallbackHadiths;

  Future<void> ensureLoaded({bool force = false}) {
    if (_isLoaded) return Future.value();
    if (force) _loadFuture = null;
    return _loadFuture ??= _loadFromBundle();
  }

  Future<void> _loadFromBundle() async {
    try {
      final rawJson = await rootBundle.loadString(assetPath, cache: false);
      loadFromJsonString(rawJson);
    } catch (_) {
      _loadFuture = null;
    }
  }

  void loadFromJsonString(String rawJson) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawList = decoded['hadiths'] as List<dynamic>;

    _hadiths.clear();
    for (final raw in rawList) {
      final map = raw as Map<String, dynamic>;
      _hadiths.add(
        HadithItem(
          number: map['number'] as int,
          ordinal: map['ordinal'] as String,
          title: map['title'] as String,
          text: map['text'] as String,
          explanation: map['explanation'] as String,
        ),
      );
    }

    _isLoaded = _hadiths.isNotEmpty;
    notifyListeners();
  }

  static const List<HadithItem> _fallbackHadiths = [
    HadithItem(
      number: 1,
      ordinal: 'الحديث الأول',
      title: 'إنما الأعمال بالنيات',
      text:
          'عَنْ أَمِيرِ الْمُؤْمِنِينَ أَبِي حَفْصٍ عُمَرَ بْنِ الْخَطَّابِ رَضِيَ اللهُ عَنْهُ قَالَ: سَمِعْتُ رَسُولَ اللَّهِ صلى الله عليه وسلم يَقُولُ: "إنَّمَا الْأَعْمَالُ بِالنِّيَّاتِ، وَإِنَّمَا لِكُلِّ امْرِئٍ مَا نَوَى".',
      explanation: 'النية هي المعيار لقبول الأعمال وصلاحها عند الله تعالى.',
    ),
  ];
}
