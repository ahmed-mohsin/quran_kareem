import 'package:flutter/foundation.dart';

/// أسلوب التلاوة القرآنية للقارئ
enum ReciterStyle {
  murattal,
  muallim,
  mujawwad;

  String get labelAr => switch (this) {
    ReciterStyle.murattal => 'مرتل',
    ReciterStyle.muallim => 'مصحف معلم',
    ReciterStyle.mujawwad => 'مجود',
  };
}

/// بيانات قارئ للقرآن الكريم على شبكة EveryAyah (تلاوة آية بآية)
@immutable
class QuranReciter {
  const QuranReciter({
    required this.id,
    required this.nameAr,
    required this.shortNameAr,
    required this.style,
    required this.countryAr,
    required this.everyAyahFolder,
    required this.bitrateKbps,
  });

  final String id;
  final String nameAr;
  final String shortNameAr;
  final ReciterStyle style;
  final String countryAr;
  final String everyAyahFolder;
  final int bitrateKbps;

  /// رابط ملف MP3 الخاص بآية محددة بصيغة `SSSAAA.mp3`
  String ayahUrl(int surahNumber, int ayahNumber) {
    final sss = surahNumber.toString().padLeft(3, '0');
    final aaa = ayahNumber.toString().padLeft(3, '0');
    return 'https://everyayah.com/data/$everyAyahFolder/$sss$aaa.mp3';
  }

  /// رابط ملف البسملة (آية ١ من سورة الفاتحة `001001.mp3` المتوفرة لكل القراء)
  String get basmalahUrl => ayahUrl(1, 1);
}

/// فهرس القراء المعتمدين (١٨ قارئاً: مرتل، مصحف معلم، مجود)
abstract final class QuranReciters {
  static const QuranReciter defaultReciter = QuranReciter(
    id: 'minshawi_mujawwad',
    nameAr: 'المنشاوي (مجود)',
    shortNameAr: 'المنشاوي مجود',
    style: ReciterStyle.mujawwad,
    countryAr: 'مصر',
    everyAyahFolder: 'Minshawy_Mujawwad_192kbps',
    bitrateKbps: 192,
  );

  static const List<QuranReciter> all = <QuranReciter>[
    defaultReciter,
    QuranReciter(
      id: 'husary_murattal',
      nameAr: 'الشيخ محمود خليل الحصري',
      shortNameAr: 'الحصري',
      style: ReciterStyle.murattal,
      countryAr: 'مصر',
      everyAyahFolder: 'Husary_128kbps',
      bitrateKbps: 128,
    ),
    QuranReciter(
      id: 'minshawi_murattal',
      nameAr: 'الشيخ محمد صديق المنشاوي',
      shortNameAr: 'المنشاوي',
      style: ReciterStyle.murattal,
      countryAr: 'مصر',
      everyAyahFolder: 'Minshawy_Murattal_128kbps',
      bitrateKbps: 128,
    ),
    QuranReciter(
      id: 'abdulbasit_murattal',
      nameAr: 'الشيخ عبد الباسط عبد الصمد',
      shortNameAr: 'عبد الباسط',
      style: ReciterStyle.murattal,
      countryAr: 'مصر',
      everyAyahFolder: 'Abdul_Basit_Murattal_192kbps',
      bitrateKbps: 192,
    ),
    QuranReciter(
      id: 'alafasy',
      nameAr: 'الشيخ مشاري راشد العفاسي',
      shortNameAr: 'العفاسي',
      style: ReciterStyle.murattal,
      countryAr: 'الكويت',
      everyAyahFolder: 'Alafasy_128kbps',
      bitrateKbps: 128,
    ),
    QuranReciter(
      id: 'muaiqly',
      nameAr: 'الشيخ ماهر المعيقلي',
      shortNameAr: 'المعيقلي',
      style: ReciterStyle.murattal,
      countryAr: 'السعودية',
      everyAyahFolder: 'MaherAlMuaiqly128kbps',
      bitrateKbps: 128,
    ),
    QuranReciter(
      id: 'sudais',
      nameAr: 'الشيخ عبد الرحمن السديس',
      shortNameAr: 'السديس',
      style: ReciterStyle.murattal,
      countryAr: 'السعودية',
      everyAyahFolder: 'Abdurrahmaan_As-Sudais_192kbps',
      bitrateKbps: 192,
    ),
    QuranReciter(
      id: 'dosari',
      nameAr: 'الشيخ ياسر الدوسري',
      shortNameAr: 'الدوسري',
      style: ReciterStyle.murattal,
      countryAr: 'السعودية',
      everyAyahFolder: 'Yasser_Ad-Dussary_128kbps',
      bitrateKbps: 128,
    ),
    QuranReciter(
      id: 'qatami',
      nameAr: 'الشيخ ناصر القطامي',
      shortNameAr: 'القطامي',
      style: ReciterStyle.murattal,
      countryAr: 'السعودية',
      everyAyahFolder: 'Nasser_Alqatami_128kbps',
      bitrateKbps: 128,
    ),
    QuranReciter(
      id: 'shuraym',
      nameAr: 'الشيخ سعود الشريم',
      shortNameAr: 'الشريم',
      style: ReciterStyle.murattal,
      countryAr: 'السعودية',
      everyAyahFolder: 'Saood_ash-Shuraym_128kbps',
      bitrateKbps: 128,
    ),
    QuranReciter(
      id: 'ghamadi',
      nameAr: 'الشيخ سعد الغامدي',
      shortNameAr: 'الغامدي',
      style: ReciterStyle.murattal,
      countryAr: 'السعودية',
      everyAyahFolder: 'Ghamadi_40kbps',
      bitrateKbps: 40,
    ),
    QuranReciter(
      id: 'jibreel',
      nameAr: 'الشيخ محمد جبريل',
      shortNameAr: 'محمد جبريل',
      style: ReciterStyle.murattal,
      countryAr: 'مصر',
      everyAyahFolder: 'Muhammad_Jibreel_128kbps',
      bitrateKbps: 128,
    ),
    // المصاحف المعلمة
    QuranReciter(
      id: 'husary_muallim',
      nameAr: 'الحصري (المصحف المعلم)',
      shortNameAr: 'الحصري المعلم',
      style: ReciterStyle.muallim,
      countryAr: 'مصر',
      everyAyahFolder: 'Husary_Muallim_128kbps',
      bitrateKbps: 128,
    ),
    QuranReciter(
      id: 'minshawi_teacher',
      nameAr: 'المنشاوي (المصحف المعلم)',
      shortNameAr: 'المنشاوي المعلم',
      style: ReciterStyle.muallim,
      countryAr: 'مصر',
      everyAyahFolder: 'Minshawy_Teacher_128kbps',
      bitrateKbps: 128,
    ),
    QuranReciter(
      id: 'ayman_sowaid',
      nameAr: 'د. أيمن رشدي سويد',
      shortNameAr: 'أيمن سويد',
      style: ReciterStyle.muallim,
      countryAr: 'سوريا',
      everyAyahFolder: 'Ayman_Sowaid_64kbps',
      bitrateKbps: 64,
    ),
    // المصاحف المجودة
    QuranReciter(
      id: 'husary_mujawwad',
      nameAr: 'الحصري (مجود)',
      shortNameAr: 'الحصري مجود',
      style: ReciterStyle.mujawwad,
      countryAr: 'مصر',
      everyAyahFolder: 'Husary_128kbps_Mujawwad',
      bitrateKbps: 128,
    ),
    QuranReciter(
      id: 'abdulbasit_mujawwad',
      nameAr: 'عبد الباسط (مجود)',
      shortNameAr: 'عبد الباسط مجود',
      style: ReciterStyle.mujawwad,
      countryAr: 'مصر',
      everyAyahFolder: 'Abdul_Basit_Mujawwad_128kbps',
      bitrateKbps: 128,
    ),
    QuranReciter(
      id: 'mustafa_ismail',
      nameAr: 'الشيخ مصطفى إسماعيل',
      shortNameAr: 'مصطفى إسماعيل',
      style: ReciterStyle.mujawwad,
      countryAr: 'مصر',
      everyAyahFolder: 'Mustafa_Ismail_48kbps',
      bitrateKbps: 48,
    ),
  ];

  static QuranReciter byId(String? id) {
    if (id == null || id.isEmpty) return defaultReciter;
    for (final reciter in all) {
      if (reciter.id == id) return reciter;
    }
    return defaultReciter;
  }
}
