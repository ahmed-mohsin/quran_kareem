import 'package:flutter/foundation.dart';

/// نوع نزول السورة الكريمة
enum RevelationPlace {
  makkah,
  madinah;

  String get labelAr => switch (this) {
    RevelationPlace.makkah => 'مكية',
    RevelationPlace.madinah => 'مدنية',
  };
}

/// بيانات السورة في فهرس المصحف الشريف (مصحف المدينة النبوية - ٦٠٤ صفحة)
@immutable
class SurahMetadata {
  const SurahMetadata({
    required this.number,
    required this.nameAr,
    required this.nameEn,
    required this.versesCount,
    required this.startPage,
    required this.juzNumber,
    required this.revelationPlace,
  });

  final int number;
  final String nameAr;
  final String nameEn;
  final int versesCount;
  final int startPage;
  final int juzNumber;
  final RevelationPlace revelationPlace;

  String get fullNameAr => 'سورة $nameAr';
}

/// بيانات الجزء في المصحف الشريف
@immutable
class JuzMetadata {
  const JuzMetadata({
    required this.number,
    required this.nameAr,
    required this.startPage,
    required this.startSurahName,
  });

  final int number;
  final String nameAr;
  final int startPage;
  final String startSurahName;
}

/// تطبيع النص العربي للبحث المرن (تجاهل التشكيل وعلامات المصحف العثماني والهمزات والتاء المربوطة)
String normalizeArabicForSearch(String input) {
  return input
      .trim()
      .toLowerCase()
      .replaceAll('\u06E7', 'ي')
      .replaceAll('\u06E8', 'ن')
      .replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u0640\u06D6-\u06ED]'), '')
      .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// الفهرس الكامل لسور القرآن الكريم (١١٤ سورة) والأجزاء الثلاثين
abstract final class SurahIndexData {
  /// السور سريعة الوصول الأكثر قراءة يومياً وأسبوعياً
  static const List<int> quickAccessSurahNumbers = [18, 36, 67, 56, 55, 2];

  /// البحث الذكي بالاسم العربي (مع أو بدون "سورة" أو همزات)، الاسم الإنجليزي، أو رقم السورة
  static List<SurahMetadata> search({
    required String query,
    RevelationPlace? filterPlace,
  }) {
    final normalizedQuery = normalizeArabicForSearch(query);
    final strippedSurahPrefix = normalizedQuery.startsWith('سوره ')
        ? normalizedQuery.substring(5).trim()
        : normalizedQuery;

    // تحويل الأرقام العربية المشرقية إلى أرقام قياسية لدعم البحث برقم السورة
    final asciiDigitsQuery = query.trim().replaceAllMapped(
      RegExp(r'[٠-٩]'),
      (m) => (m.group(0)!.codeUnitAt(0) - 0x0660).toString(),
    );
    final parsedNumber = int.tryParse(asciiDigitsQuery);

    return allSurahs.where((surah) {
      if (filterPlace != null && surah.revelationPlace != filterPlace) {
        return false;
      }
      if (normalizedQuery.isEmpty) return true;

      if (parsedNumber != null) {
        return surah.number == parsedNumber || surah.startPage == parsedNumber;
      }

      final normAr = normalizeArabicForSearch(surah.nameAr);
      final normFullAr = normalizeArabicForSearch(surah.fullNameAr);
      final normEn = surah.nameEn.toLowerCase();

      return normAr.contains(strippedSurahPrefix) ||
          normFullAr.contains(normalizedQuery) ||
          normEn.contains(normalizedQuery);
    }).toList();
  }

  /// استنتاج السورة الحالية لأي صفحة من صفحات المصحف (١ - ٦٠٤)
  static SurahMetadata surahForPage(int pageNumber) {
    final clamped = pageNumber.clamp(1, 604);
    SurahMetadata current = allSurahs.first;
    for (final surah in allSurahs) {
      if (surah.startPage <= clamped) {
        current = surah;
      } else {
        break;
      }
    }
    return current;
  }

  /// السور التي تبدأ في صفحة معينة (قد تبدأ أكثر من سورة قصيرة في نفس الصفحة بالجزء الثلاثين)
  static List<SurahMetadata> surahsStartingOnPage(int pageNumber) {
    return allSurahs.where((s) => s.startPage == pageNumber).toList();
  }

  /// استنتاج رقم الجزء الفعلي لأي صفحة
  static int juzForPage(int pageNumber) {
    final clamped = pageNumber.clamp(1, 604);
    int currentJuz = 1;
    for (final juz in allJuzs) {
      if (juz.startPage <= clamped) {
        currentJuz = juz.number;
      } else {
        break;
      }
    }
    return currentJuz;
  }

  static const List<JuzMetadata> allJuzs = [
    JuzMetadata(
      number: 1,
      nameAr: 'الجزء الأول',
      startPage: 1,
      startSurahName: 'الفاتحة',
    ),
    JuzMetadata(
      number: 2,
      nameAr: 'الجزء الثاني',
      startPage: 22,
      startSurahName: 'البقرة',
    ),
    JuzMetadata(
      number: 3,
      nameAr: 'الجزء الثالث',
      startPage: 42,
      startSurahName: 'البقرة',
    ),
    JuzMetadata(
      number: 4,
      nameAr: 'الجزء الرابع',
      startPage: 62,
      startSurahName: 'آل عمران',
    ),
    JuzMetadata(
      number: 5,
      nameAr: 'الجزء الخامس',
      startPage: 82,
      startSurahName: 'النساء',
    ),
    JuzMetadata(
      number: 6,
      nameAr: 'الجزء السادس',
      startPage: 102,
      startSurahName: 'النساء',
    ),
    JuzMetadata(
      number: 7,
      nameAr: 'الجزء السابع',
      startPage: 121,
      startSurahName: 'المائدة',
    ),
    JuzMetadata(
      number: 8,
      nameAr: 'الجزء الثامن',
      startPage: 142,
      startSurahName: 'الأنعام',
    ),
    JuzMetadata(
      number: 9,
      nameAr: 'الجزء التاسع',
      startPage: 162,
      startSurahName: 'الأعراف',
    ),
    JuzMetadata(
      number: 10,
      nameAr: 'الجزء العاشر',
      startPage: 182,
      startSurahName: 'الأنفال',
    ),
    JuzMetadata(
      number: 11,
      nameAr: 'الجزء الحادي عشر',
      startPage: 201,
      startSurahName: 'التوبة',
    ),
    JuzMetadata(
      number: 12,
      nameAr: 'الجزء الثاني عشر',
      startPage: 222,
      startSurahName: 'هود',
    ),
    JuzMetadata(
      number: 13,
      nameAr: 'الجزء الثالث عشر',
      startPage: 242,
      startSurahName: 'يوسف',
    ),
    JuzMetadata(
      number: 14,
      nameAr: 'الجزء الرابع عشر',
      startPage: 262,
      startSurahName: 'الحجر',
    ),
    JuzMetadata(
      number: 15,
      nameAr: 'الجزء الخامس عشر',
      startPage: 282,
      startSurahName: 'الإسراء',
    ),
    JuzMetadata(
      number: 16,
      nameAr: 'الجزء السادس عشر',
      startPage: 302,
      startSurahName: 'الكهف',
    ),
    JuzMetadata(
      number: 17,
      nameAr: 'الجزء السابع عشر',
      startPage: 322,
      startSurahName: 'الأنبياء',
    ),
    JuzMetadata(
      number: 18,
      nameAr: 'الجزء الثامن عشر',
      startPage: 342,
      startSurahName: 'المؤمنون',
    ),
    JuzMetadata(
      number: 19,
      nameAr: 'الجزء التاسع عشر',
      startPage: 362,
      startSurahName: 'الفرقان',
    ),
    JuzMetadata(
      number: 20,
      nameAr: 'الجزء العشرون',
      startPage: 382,
      startSurahName: 'النمل',
    ),
    JuzMetadata(
      number: 21,
      nameAr: 'الجزء الحادي والعشرون',
      startPage: 402,
      startSurahName: 'العنكبوت',
    ),
    JuzMetadata(
      number: 22,
      nameAr: 'الجزء الثاني والعشرون',
      startPage: 422,
      startSurahName: 'الأحزاب',
    ),
    JuzMetadata(
      number: 23,
      nameAr: 'الجزء الثالث والعشرون',
      startPage: 442,
      startSurahName: 'يس',
    ),
    JuzMetadata(
      number: 24,
      nameAr: 'الجزء الرابع والعشرون',
      startPage: 462,
      startSurahName: 'الزمر',
    ),
    JuzMetadata(
      number: 25,
      nameAr: 'الجزء الخامس والعشرون',
      startPage: 482,
      startSurahName: 'فصلت',
    ),
    JuzMetadata(
      number: 26,
      nameAr: 'الجزء السادس والعشرون',
      startPage: 502,
      startSurahName: 'الأحقاف',
    ),
    JuzMetadata(
      number: 27,
      nameAr: 'الجزء السابع والعشرون',
      startPage: 522,
      startSurahName: 'الذاريات',
    ),
    JuzMetadata(
      number: 28,
      nameAr: 'الجزء الثامن والعشرون',
      startPage: 542,
      startSurahName: 'المجادلة',
    ),
    JuzMetadata(
      number: 29,
      nameAr: 'الجزء التاسع والعشرون',
      startPage: 562,
      startSurahName: 'الملك',
    ),
    JuzMetadata(
      number: 30,
      nameAr: 'الجزء الثلاثون (عمّ)',
      startPage: 582,
      startSurahName: 'النبأ',
    ),
  ];

  static const List<SurahMetadata> allSurahs = [
    SurahMetadata(
      number: 1,
      nameAr: 'الفاتحة',
      nameEn: 'Al-Fatihah',
      versesCount: 7,
      startPage: 1,
      juzNumber: 1,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 2,
      nameAr: 'البقرة',
      nameEn: 'Al-Baqarah',
      versesCount: 286,
      startPage: 2,
      juzNumber: 1,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 3,
      nameAr: 'آل عمران',
      nameEn: "Ali 'Imran",
      versesCount: 200,
      startPage: 50,
      juzNumber: 3,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 4,
      nameAr: 'النساء',
      nameEn: 'An-Nisa',
      versesCount: 176,
      startPage: 77,
      juzNumber: 4,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 5,
      nameAr: 'المائدة',
      nameEn: "Al-Ma'idah",
      versesCount: 120,
      startPage: 106,
      juzNumber: 6,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 6,
      nameAr: 'الأنعام',
      nameEn: "Al-An'am",
      versesCount: 165,
      startPage: 128,
      juzNumber: 7,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 7,
      nameAr: 'الأعراف',
      nameEn: "Al-A'raf",
      versesCount: 206,
      startPage: 151,
      juzNumber: 8,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 8,
      nameAr: 'الأنفال',
      nameEn: 'Al-Anfal',
      versesCount: 75,
      startPage: 177,
      juzNumber: 9,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 9,
      nameAr: 'التوبة',
      nameEn: 'At-Tawbah',
      versesCount: 129,
      startPage: 187,
      juzNumber: 10,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 10,
      nameAr: 'يونس',
      nameEn: 'Yunus',
      versesCount: 109,
      startPage: 208,
      juzNumber: 11,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 11,
      nameAr: 'هود',
      nameEn: 'Hud',
      versesCount: 123,
      startPage: 221,
      juzNumber: 11,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 12,
      nameAr: 'يوسف',
      nameEn: 'Yusuf',
      versesCount: 111,
      startPage: 235,
      juzNumber: 12,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 13,
      nameAr: 'الرعد',
      nameEn: "Ar-Ra'd",
      versesCount: 43,
      startPage: 249,
      juzNumber: 13,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 14,
      nameAr: 'إبراهيم',
      nameEn: 'Ibrahim',
      versesCount: 52,
      startPage: 255,
      juzNumber: 13,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 15,
      nameAr: 'الحجر',
      nameEn: 'Al-Hijr',
      versesCount: 99,
      startPage: 262,
      juzNumber: 14,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 16,
      nameAr: 'النحل',
      nameEn: 'An-Nahl',
      versesCount: 128,
      startPage: 267,
      juzNumber: 14,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 17,
      nameAr: 'الإسراء',
      nameEn: 'Al-Isra',
      versesCount: 111,
      startPage: 282,
      juzNumber: 15,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 18,
      nameAr: 'الكهف',
      nameEn: 'Al-Kahf',
      versesCount: 110,
      startPage: 293,
      juzNumber: 15,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 19,
      nameAr: 'مريم',
      nameEn: 'Maryam',
      versesCount: 98,
      startPage: 305,
      juzNumber: 16,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 20,
      nameAr: 'طه',
      nameEn: 'Taha',
      versesCount: 135,
      startPage: 312,
      juzNumber: 16,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 21,
      nameAr: 'الأنبياء',
      nameEn: 'Al-Anbiya',
      versesCount: 112,
      startPage: 322,
      juzNumber: 17,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 22,
      nameAr: 'الحج',
      nameEn: 'Al-Hajj',
      versesCount: 78,
      startPage: 332,
      juzNumber: 17,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 23,
      nameAr: 'المؤمنون',
      nameEn: "Al-Mu'minun",
      versesCount: 118,
      startPage: 342,
      juzNumber: 18,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 24,
      nameAr: 'النور',
      nameEn: 'An-Nur',
      versesCount: 64,
      startPage: 350,
      juzNumber: 18,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 25,
      nameAr: 'الفرقان',
      nameEn: 'Al-Furqan',
      versesCount: 77,
      startPage: 359,
      juzNumber: 18,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 26,
      nameAr: 'الشعراء',
      nameEn: "Ash-Shu'ara",
      versesCount: 227,
      startPage: 367,
      juzNumber: 19,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 27,
      nameAr: 'النمل',
      nameEn: 'An-Naml',
      versesCount: 93,
      startPage: 377,
      juzNumber: 19,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 28,
      nameAr: 'القصص',
      nameEn: 'Al-Qasas',
      versesCount: 88,
      startPage: 385,
      juzNumber: 20,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 29,
      nameAr: 'العنكبوت',
      nameEn: "Al-'Ankabut",
      versesCount: 69,
      startPage: 396,
      juzNumber: 20,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 30,
      nameAr: 'الروم',
      nameEn: 'Ar-Rum',
      versesCount: 60,
      startPage: 404,
      juzNumber: 21,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 31,
      nameAr: 'لقمان',
      nameEn: 'Luqman',
      versesCount: 34,
      startPage: 411,
      juzNumber: 21,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 32,
      nameAr: 'السجدة',
      nameEn: 'As-Sajdah',
      versesCount: 30,
      startPage: 415,
      juzNumber: 21,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 33,
      nameAr: 'الأحزاب',
      nameEn: 'Al-Ahzab',
      versesCount: 73,
      startPage: 418,
      juzNumber: 21,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 34,
      nameAr: 'سبأ',
      nameEn: 'Saba',
      versesCount: 54,
      startPage: 428,
      juzNumber: 22,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 35,
      nameAr: 'فاطر',
      nameEn: 'Fatir',
      versesCount: 45,
      startPage: 434,
      juzNumber: 22,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 36,
      nameAr: 'يس',
      nameEn: 'Ya-Sin',
      versesCount: 83,
      startPage: 440,
      juzNumber: 22,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 37,
      nameAr: 'الصافات',
      nameEn: 'As-Saffat',
      versesCount: 182,
      startPage: 446,
      juzNumber: 23,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 38,
      nameAr: 'ص',
      nameEn: 'Sad',
      versesCount: 88,
      startPage: 453,
      juzNumber: 23,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 39,
      nameAr: 'الزمر',
      nameEn: 'Az-Zumar',
      versesCount: 75,
      startPage: 458,
      juzNumber: 23,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 40,
      nameAr: 'غافر',
      nameEn: 'Ghafir',
      versesCount: 85,
      startPage: 467,
      juzNumber: 24,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 41,
      nameAr: 'فصلت',
      nameEn: 'Fussilat',
      versesCount: 54,
      startPage: 477,
      juzNumber: 24,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 42,
      nameAr: 'الشورى',
      nameEn: 'Ash-Shuraa',
      versesCount: 53,
      startPage: 483,
      juzNumber: 25,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 43,
      nameAr: 'الزخرف',
      nameEn: 'Az-Zukhruf',
      versesCount: 89,
      startPage: 489,
      juzNumber: 25,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 44,
      nameAr: 'الدخان',
      nameEn: 'Ad-Dukhan',
      versesCount: 59,
      startPage: 496,
      juzNumber: 25,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 45,
      nameAr: 'الجاثية',
      nameEn: 'Al-Jathiyah',
      versesCount: 37,
      startPage: 499,
      juzNumber: 25,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 46,
      nameAr: 'الأحقاف',
      nameEn: 'Al-Ahqaf',
      versesCount: 35,
      startPage: 502,
      juzNumber: 26,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 47,
      nameAr: 'محمد',
      nameEn: 'Muhammad',
      versesCount: 38,
      startPage: 507,
      juzNumber: 26,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 48,
      nameAr: 'الفتح',
      nameEn: 'Al-Fath',
      versesCount: 29,
      startPage: 511,
      juzNumber: 26,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 49,
      nameAr: 'الحجرات',
      nameEn: 'Al-Hujurat',
      versesCount: 18,
      startPage: 515,
      juzNumber: 26,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 50,
      nameAr: 'ق',
      nameEn: 'Qaf',
      versesCount: 45,
      startPage: 518,
      juzNumber: 26,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 51,
      nameAr: 'الذاريات',
      nameEn: 'Adh-Dhariyat',
      versesCount: 60,
      startPage: 520,
      juzNumber: 26,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 52,
      nameAr: 'الطور',
      nameEn: 'At-Tur',
      versesCount: 49,
      startPage: 523,
      juzNumber: 27,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 53,
      nameAr: 'النجم',
      nameEn: 'An-Najm',
      versesCount: 62,
      startPage: 526,
      juzNumber: 27,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 54,
      nameAr: 'القمر',
      nameEn: 'Al-Qamar',
      versesCount: 55,
      startPage: 528,
      juzNumber: 27,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 55,
      nameAr: 'الرحمن',
      nameEn: 'Ar-Rahman',
      versesCount: 78,
      startPage: 531,
      juzNumber: 27,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 56,
      nameAr: 'الواقعة',
      nameEn: "Al-Waqi'ah",
      versesCount: 96,
      startPage: 534,
      juzNumber: 27,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 57,
      nameAr: 'الحديد',
      nameEn: 'Al-Hadid',
      versesCount: 29,
      startPage: 537,
      juzNumber: 27,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 58,
      nameAr: 'المجادلة',
      nameEn: 'Al-Mujadila',
      versesCount: 22,
      startPage: 542,
      juzNumber: 28,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 59,
      nameAr: 'الحشر',
      nameEn: 'Al-Hashr',
      versesCount: 24,
      startPage: 545,
      juzNumber: 28,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 60,
      nameAr: 'الممتحنة',
      nameEn: 'Al-Mumtahanah',
      versesCount: 13,
      startPage: 549,
      juzNumber: 28,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 61,
      nameAr: 'الصف',
      nameEn: 'As-Saff',
      versesCount: 14,
      startPage: 551,
      juzNumber: 28,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 62,
      nameAr: 'الجمعة',
      nameEn: "Al-Jumu'ah",
      versesCount: 11,
      startPage: 553,
      juzNumber: 28,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 63,
      nameAr: 'المنافقون',
      nameEn: 'Al-Munafiqun',
      versesCount: 11,
      startPage: 554,
      juzNumber: 28,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 64,
      nameAr: 'التغابن',
      nameEn: 'At-Taghabun',
      versesCount: 18,
      startPage: 556,
      juzNumber: 28,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 65,
      nameAr: 'الطلاق',
      nameEn: 'At-Talaq',
      versesCount: 12,
      startPage: 558,
      juzNumber: 28,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 66,
      nameAr: 'التحريم',
      nameEn: 'At-Tahrim',
      versesCount: 12,
      startPage: 560,
      juzNumber: 28,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 67,
      nameAr: 'الملك',
      nameEn: 'Al-Mulk',
      versesCount: 30,
      startPage: 562,
      juzNumber: 29,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 68,
      nameAr: 'القلم',
      nameEn: 'Al-Qalam',
      versesCount: 52,
      startPage: 564,
      juzNumber: 29,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 69,
      nameAr: 'الحاقة',
      nameEn: 'Al-Haqqah',
      versesCount: 52,
      startPage: 566,
      juzNumber: 29,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 70,
      nameAr: 'المعارج',
      nameEn: "Al-Ma'arij",
      versesCount: 44,
      startPage: 568,
      juzNumber: 29,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 71,
      nameAr: 'نوح',
      nameEn: 'Nuh',
      versesCount: 28,
      startPage: 570,
      juzNumber: 29,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 72,
      nameAr: 'الجن',
      nameEn: 'Al-Jinn',
      versesCount: 28,
      startPage: 572,
      juzNumber: 29,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 73,
      nameAr: 'المزمل',
      nameEn: 'Al-Muzzammil',
      versesCount: 20,
      startPage: 574,
      juzNumber: 29,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 74,
      nameAr: 'المدثر',
      nameEn: 'Al-Muddaththir',
      versesCount: 56,
      startPage: 575,
      juzNumber: 29,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 75,
      nameAr: 'القيامة',
      nameEn: 'Al-Qiyamah',
      versesCount: 40,
      startPage: 577,
      juzNumber: 29,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 76,
      nameAr: 'الإنسان',
      nameEn: 'Al-Insan',
      versesCount: 31,
      startPage: 578,
      juzNumber: 29,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 77,
      nameAr: 'المرسلات',
      nameEn: 'Al-Mursalat',
      versesCount: 50,
      startPage: 580,
      juzNumber: 29,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 78,
      nameAr: 'النبأ',
      nameEn: 'An-Naba',
      versesCount: 40,
      startPage: 582,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 79,
      nameAr: 'النازعات',
      nameEn: "An-Nazi'at",
      versesCount: 46,
      startPage: 583,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 80,
      nameAr: 'عبس',
      nameEn: "'Abasa",
      versesCount: 42,
      startPage: 585,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 81,
      nameAr: 'التكوير',
      nameEn: 'At-Takwir',
      versesCount: 29,
      startPage: 586,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 82,
      nameAr: 'الانفطار',
      nameEn: 'Al-Infitar',
      versesCount: 19,
      startPage: 587,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 83,
      nameAr: 'المطففين',
      nameEn: 'Al-Mutaffifin',
      versesCount: 36,
      startPage: 587,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 84,
      nameAr: 'الانشقاق',
      nameEn: 'Al-Inshiqaq',
      versesCount: 25,
      startPage: 589,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 85,
      nameAr: 'البروج',
      nameEn: 'Al-Buruj',
      versesCount: 22,
      startPage: 590,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 86,
      nameAr: 'الطارق',
      nameEn: 'At-Tariq',
      versesCount: 17,
      startPage: 591,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 87,
      nameAr: 'الأعلى',
      nameEn: "Al-A'la",
      versesCount: 19,
      startPage: 591,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 88,
      nameAr: 'الغاشية',
      nameEn: 'Al-Ghashiyah',
      versesCount: 26,
      startPage: 592,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 89,
      nameAr: 'الفجر',
      nameEn: 'Al-Fajr',
      versesCount: 30,
      startPage: 593,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 90,
      nameAr: 'البلد',
      nameEn: 'Al-Balad',
      versesCount: 20,
      startPage: 594,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 91,
      nameAr: 'الشمس',
      nameEn: 'Ash-Shams',
      versesCount: 15,
      startPage: 595,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 92,
      nameAr: 'الليل',
      nameEn: 'Al-Layl',
      versesCount: 21,
      startPage: 595,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 93,
      nameAr: 'الضحى',
      nameEn: 'Ad-Duhaa',
      versesCount: 11,
      startPage: 596,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 94,
      nameAr: 'الشرح',
      nameEn: 'Ash-Sharh',
      versesCount: 8,
      startPage: 596,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 95,
      nameAr: 'التين',
      nameEn: 'At-Tin',
      versesCount: 8,
      startPage: 597,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 96,
      nameAr: 'العلق',
      nameEn: "Al-'Alaq",
      versesCount: 19,
      startPage: 597,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 97,
      nameAr: 'القدر',
      nameEn: 'Al-Qadr',
      versesCount: 5,
      startPage: 598,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 98,
      nameAr: 'البينة',
      nameEn: 'Al-Bayyinah',
      versesCount: 8,
      startPage: 598,
      juzNumber: 30,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 99,
      nameAr: 'الزلزلة',
      nameEn: 'Az-Zalzalah',
      versesCount: 8,
      startPage: 599,
      juzNumber: 30,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 100,
      nameAr: 'العاديات',
      nameEn: "Al-'Adiyat",
      versesCount: 11,
      startPage: 599,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 101,
      nameAr: 'القارعة',
      nameEn: "Al-Qari'ah",
      versesCount: 11,
      startPage: 600,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 102,
      nameAr: 'التكاثر',
      nameEn: 'At-Takathur',
      versesCount: 8,
      startPage: 600,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 103,
      nameAr: 'العصر',
      nameEn: "Al-'Asr",
      versesCount: 3,
      startPage: 601,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 104,
      nameAr: 'الهمزة',
      nameEn: 'Al-Humazah',
      versesCount: 9,
      startPage: 601,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 105,
      nameAr: 'الفيل',
      nameEn: 'Al-Fil',
      versesCount: 5,
      startPage: 601,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 106,
      nameAr: 'قريش',
      nameEn: 'Quraysh',
      versesCount: 4,
      startPage: 602,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 107,
      nameAr: 'الماعون',
      nameEn: "Al-Ma'un",
      versesCount: 7,
      startPage: 602,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 108,
      nameAr: 'الكوثر',
      nameEn: 'Al-Kawthar',
      versesCount: 3,
      startPage: 602,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 109,
      nameAr: 'الكافرون',
      nameEn: 'Al-Kafirun',
      versesCount: 6,
      startPage: 603,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 110,
      nameAr: 'النصر',
      nameEn: 'An-Nasr',
      versesCount: 3,
      startPage: 603,
      juzNumber: 30,
      revelationPlace: RevelationPlace.madinah,
    ),
    SurahMetadata(
      number: 111,
      nameAr: 'المسد',
      nameEn: 'Al-Masad',
      versesCount: 5,
      startPage: 603,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 112,
      nameAr: 'الإخلاص',
      nameEn: 'Al-Ikhlas',
      versesCount: 4,
      startPage: 604,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 113,
      nameAr: 'الفلق',
      nameEn: 'Al-Falaq',
      versesCount: 5,
      startPage: 604,
      juzNumber: 30,
      revelationPlace: RevelationPlace.makkah,
    ),
    SurahMetadata(
      number: 114,
      nameAr: 'الناس',
      nameEn: 'An-Nas',
      versesCount: 6,
      startPage: 604,
      juzNumber: 30,
      revelationPlace: RevelationPlace.madinah,
    ),
  ];
}
