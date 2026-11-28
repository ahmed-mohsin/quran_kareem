import 'package:flutter/foundation.dart';

import 'quran_repository.dart';
import 'surah_index_data.dart';

/// نموذج آية قرآنية
@immutable
class AyahItem {
  const AyahItem({
    this.surahNumber = 1,
    required this.number,
    required this.text,
    this.isSajda = false,
  });

  final int surahNumber;
  final int number;
  final String text;
  final bool isSajda;
}

/// قسم سورة داخل صفحة واحدة من المصحف (قد تحتوي الصفحة الواحدة على أكثر من سورة مثل صفحة ٦٠٤)
@immutable
class MushafPageSection {
  const MushafPageSection({
    required this.surahNumber,
    required this.surahName,
    this.showSurahHeader = false,
    this.showBasmalah = false,
    required this.verses,
  });

  final int surahNumber;
  final String surahName;
  final bool showSurahHeader;
  final bool showBasmalah;
  final List<AyahItem> verses;
}

/// بيانات الصفحة الواحدة في المصحف الشريف (١ - ٦٠٤)
@immutable
class MushafPageData {
  const MushafPageData({
    required this.pageNumber,
    required this.juzNumber,
    required this.hizbNumber,
    required this.sections,
  });

  final int pageNumber;
  final int juzNumber;
  final int hizbNumber;
  final List<MushafPageSection> sections;

  int get primarySurahNumber => sections.first.surahNumber;

  String get surahName => sections.first.surahName;

  /// عنوان مختصر لجميع السور الظاهرة في الصفحة في حال تعددت السور
  String get headerSurahsLabel {
    if (sections.length <= 1) return surahName;
    return sections
        .map((s) => s.surahName.replaceFirst('سورة ', ''))
        .join(' • ');
  }

  List<AyahItem> get verses => [
    for (final section in sections) ...section.verses,
  ];

  int get totalTextLength => sections.fold<int>(
    0,
    (sum, s) => sum + s.verses.fold<int>(0, (vSum, v) => vSum + v.text.length),
  );
}

/// تحويل الأرقام الإنجليزية إلى أرقام عربية مشرقية (١٢٣٤٥٦٧٨٩٠)
String toArabicDigits(int number) {
  const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return number.toString().split('').map((char) {
    final digit = int.tryParse(char);
    return digit != null ? arabicDigits[digit] : char;
  }).join();
}

/// بوابة الوصول الموحدة لصفحات المصحف الشريف (٦٠٤ صفحة من `fawazahmed0/quran-api` مع احتياطي فوري)
abstract final class SampleMushafRepository {
  static const int totalMushafPages = 604;

  static MushafPageData getPage(int pageNumber) {
    return QuranRepository.instance.getPage(pageNumber);
  }

  static MushafPageData fallbackPage(int pageNumber) {
    final clamped = pageNumber.clamp(1, totalMushafPages);
    final sample = _seedPages[clamped];
    if (sample != null) return sample;

    final surah = SurahIndexData.surahForPage(clamped);
    final startingHere = SurahIndexData.surahsStartingOnPage(clamped);
    final headerSurah = startingHere.isNotEmpty ? startingHere.first : surah;
    final isStartOfSurah = startingHere.isNotEmpty;
    final showBasmalah =
        isStartOfSurah && headerSurah.number != 1 && headerSurah.number != 9;

    final juz = SurahIndexData.juzForPage(clamped);
    final hizb = ((clamped - 1) ~/ 10 + 1).clamp(1, 60);

    return MushafPageData(
      pageNumber: clamped,
      juzNumber: juz,
      hizbNumber: hizb,
      sections: [
        MushafPageSection(
          surahNumber: headerSurah.number,
          surahName: headerSurah.fullNameAr,
          showSurahHeader: isStartOfSurah,
          showBasmalah: showBasmalah,
          verses: [
            AyahItem(
              surahNumber: headerSurah.number,
              number: 1,
              text: 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ',
            ),
          ],
        ),
      ],
    );
  }

  static const Map<int, MushafPageData> _seedPages = {
    1: MushafPageData(
      pageNumber: 1,
      juzNumber: 1,
      hizbNumber: 1,
      sections: [
        MushafPageSection(
          surahNumber: 1,
          surahName: 'سورة الفاتحة',
          showSurahHeader: true,
          showBasmalah: false,
          verses: [
            AyahItem(
              surahNumber: 1,
              number: 1,
              text: 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ',
            ),
            AyahItem(
              surahNumber: 1,
              number: 2,
              text: 'ٱلۡحَمۡدُ لِلَّهِ رَبِّ ٱلۡعَٰلَمِينَ',
            ),
            AyahItem(
              surahNumber: 1,
              number: 3,
              text: 'ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ',
            ),
            AyahItem(
              surahNumber: 1,
              number: 4,
              text: 'مَٰلِكِ يَوۡمِ ٱلدِّينِ',
            ),
            AyahItem(
              surahNumber: 1,
              number: 5,
              text: 'إِيَّاكَ نَعۡبُدُ وَإِيَّاكَ نَسۡتَعِينُ',
            ),
            AyahItem(
              surahNumber: 1,
              number: 6,
              text: 'ٱهۡدِنَا ٱلصِّرَٰطَ ٱلۡمُسۡتَقِيمَ',
            ),
            AyahItem(
              surahNumber: 1,
              number: 7,
              text:
                  'صِرَٰطَ ٱلَّذِينَ أَنۡعَمۡتَ عَلَيۡهِمۡ غَيۡرِ ٱلۡمَغۡضُوبِ عَلَيۡهِمۡ وَلَا ٱلضَّآلِّينَ',
            ),
          ],
        ),
      ],
    ),
    2: MushafPageData(
      pageNumber: 2,
      juzNumber: 1,
      hizbNumber: 1,
      sections: [
        MushafPageSection(
          surahNumber: 2,
          surahName: 'سورة البقرة',
          showSurahHeader: true,
          showBasmalah: true,
          verses: [
            AyahItem(surahNumber: 2, number: 1, text: 'الٓمٓ'),
            AyahItem(
              surahNumber: 2,
              number: 2,
              text:
                  'ذَٰلِكَ ٱلۡكِتَٰبُ لَا رَيۡبَۛ فِيهِۛ هُدًى لِّلۡمُتَّقِينَ',
            ),
            AyahItem(
              surahNumber: 2,
              number: 3,
              text:
                  'ٱلَّذِينَ يُؤۡمِنُونَ بِٱلۡغَيۡبِ وَيُقِيمُونَ ٱلصَّلَوٰةَ وَمِمَّا رَزَقۡنَٰهُمۡ يُنفِقُونَ',
            ),
            AyahItem(
              surahNumber: 2,
              number: 4,
              text:
                  'وَٱلَّذِينَ يُؤۡمِنُونَ بِمَآ أُنزِلَ إِلَيۡكَ وَمَآ أُنزِلَ مِن قَبۡلِكَ وَبِٱلۡءَاخِرَةِ هُمۡ يُوقِنُونَ',
            ),
            AyahItem(
              surahNumber: 2,
              number: 5,
              text:
                  'أُو۟لَٰٓئِكَ عَلَىٰ هُدًى مِّن رَّبِّهِمۡۖ وَأُو۟لَٰٓئِكَ هُمُ ٱلۡمُفۡلِحُونَ',
            ),
          ],
        ),
      ],
    ),
  };
}
