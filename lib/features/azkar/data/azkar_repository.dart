import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../quran/data/sample_mushaf_pages.dart';
import '../../quran/data/surah_index_data.dart';

@immutable
class ZikrEntry {
  const ZikrEntry({
    required this.id,
    required this.text,
    required this.reference,
    required this.targetCount,
  });

  final String id;
  final String text;
  final String reference;
  final int targetCount;
}

@immutable
class ZikrCategory {
  const ZikrCategory({
    required this.id,
    required this.title,
    required this.isDaily,
    required this.items,
  });

  final String id;
  final String title;
  final bool isDaily;
  final List<ZikrEntry> items;

  IconData get icon {
    final normalized = normalizeArabicForSearch(title);
    if (normalized.contains('الصباح')) return Icons.wb_twilight_rounded;
    if (normalized.contains('المساء')) return Icons.nights_stay_rounded;
    if (normalized.contains('الصلاه') || normalized.contains('السلام')) {
      return Icons.mosque_rounded;
    }
    if (normalized.contains('النوم') && normalized.contains('استيقاظ')) {
      return Icons.wb_sunny_outlined;
    }
    if (normalized.contains('النوم')) return Icons.bedtime_rounded;
    if (normalized.contains('السفر')) return Icons.flight_takeoff_rounded;
    if (normalized.contains('الطعام') || normalized.contains('افطر')) {
      return Icons.restaurant_rounded;
    }
    if (normalized.contains('المطر') || normalized.contains('الريح')) {
      return Icons.thunderstorm_outlined;
    }
    if (normalized.contains('المسجد')) return Icons.account_balance_rounded;
    return Icons.menu_book_rounded;
  }

  String get subtitle {
    final normalized = normalizeArabicForSearch(title);
    if (normalized.contains('الصباح')) {
      return 'حفظ وبركة وطمأنينة في مطلع اليوم (${toArabicDigits(items.length)} ذكراً)';
    }
    if (normalized.contains('المساء')) {
      return 'سكينة وحصن للمؤمن عند إقبال الليل (${toArabicDigits(items.length)} ذكراً)';
    }
    if (normalized.contains('بعد السلام')) {
      return 'التسبيح والتهليل دبر الصلوات المفروضة (${toArabicDigits(items.length)} أذكار)';
    }
    return '${toArabicDigits(items.length)} ذكراً • كتاب حصن المسلم';
  }
}

/// مستودع أذكار الصباح والمساء وكتاب حصن المسلم الكامل (١٣٣ باباً من الأصول المعتمدة)
class AzkarRepository extends ChangeNotifier {
  AzkarRepository._();

  static final AzkarRepository instance = AzkarRepository._();

  static const String assetPath = 'assets/azkar/hisn_almuslim.json';

  final List<ZikrCategory> _chapters = <ZikrCategory>[];
  Future<void>? _loadFuture;
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;

  List<ZikrCategory> get categories =>
      _chapters.isNotEmpty ? _chapters : _fallbackCategories;

  List<ZikrCategory> get dailyCategories =>
      categories.where((c) => c.isDaily).toList(growable: false);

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
    final rawChapters = decoded['chapters'] as List<dynamic>;

    _chapters.clear();
    for (final rawChapter in rawChapters) {
      final map = rawChapter as Map<String, dynamic>;
      final rawItems = map['items'] as List<dynamic>;
      final items = <ZikrEntry>[
        for (final rawItem in rawItems)
          ZikrEntry(
            id: (rawItem as Map<String, dynamic>)['id'] as String,
            text: rawItem['text'] as String,
            reference: (rawItem['reference'] as String?) ?? '',
            targetCount: (rawItem['count'] as int?) ?? 1,
          ),
      ];
      _chapters.add(
        ZikrCategory(
          id: map['id'] as String,
          title: map['title'] as String,
          isDaily: map['daily'] == true,
          items: items,
        ),
      );
    }

    _isLoaded = _chapters.isNotEmpty;
    notifyListeners();
  }

  static const List<ZikrCategory> _fallbackCategories = [
    ZikrCategory(
      id: 'hisn_0',
      title: 'أَذْكَارُ الصَّبَاحِ',
      isDaily: true,
      items: [
        ZikrEntry(
          id: 'hisn_0_0',
          text:
              'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.',
          reference: 'مسلم ٤/ ٢٠٨٨',
          targetCount: 1,
        ),
      ],
    ),
    ZikrCategory(
      id: 'hisn_1',
      title: 'أَذْكَارُ المَسَاءِ',
      isDaily: true,
      items: [
        ZikrEntry(
          id: 'hisn_1_0',
          text:
              'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.',
          reference: 'مسلم ٤/ ٢٠٨٨',
          targetCount: 1,
        ),
      ],
    ),
  ];
}
