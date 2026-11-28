import 'package:flutter/foundation.dart';

/// تمثيل التاريخ الهجري وحسابه بدقة من التاريخ الميلادي دون اتصال (مع دعم التعديل الشرعي ±٢ يوم)
@immutable
class HijriDate {
  const HijriDate({
    required this.year,
    required this.month,
    required this.day,
    required this.gregorian,
  });

  final int year;
  final int month;
  final int day;
  final DateTime gregorian;

  static const List<String> _monthNamesAr = [
    '',
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  static const List<String> _weekdayNamesAr = [
    '',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static const List<String> _gregorianMonthsAr = [
    '',
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  /// حساب التاريخ الهجري من التاريخ الميلادي (خوارزمية التقويم المدني / الكويتي بالـ Julian Day)
  factory HijriDate.fromGregorian(DateTime date, {int dayOffset = 0}) {
    final normalizedGregorian = DateTime(date.year, date.month, date.day);
    final adjusted = DateTime(date.year, date.month, date.day + dayOffset);

    final m14 = (adjusted.month - 14) ~/ 12;
    final jd =
        (1461 * (adjusted.year + 4800 + m14)) ~/ 4 +
        (367 * (adjusted.month - 2 - 12 * m14)) ~/ 12 -
        (3 * ((adjusted.year + 4900 + m14) ~/ 100)) ~/ 4 +
        adjusted.day -
        32075;

    var l = jd - 1948440 + 10632;
    final n = (l - 1) ~/ 10631;
    l = l - 10631 * n + 354;
    final j =
        ((10985 - l) ~/ 5316) * ((50 * l) ~/ 17719) +
        (l ~/ 5670) * ((43 * l) ~/ 15238);
    l =
        l -
        ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
        (j ~/ 16) * ((15238 * j) ~/ 43) +
        29;
    final hMonth = (24 * l) ~/ 709;
    final hDay = l - (709 * hMonth) ~/ 24;
    final hYear = 30 * n + j - 30;

    return HijriDate(
      year: hYear,
      month: hMonth.clamp(1, 12),
      day: hDay.clamp(1, 30),
      gregorian: normalizedGregorian,
    );
  }

  factory HijriDate.today({int dayOffset = 0}) =>
      HijriDate.fromGregorian(DateTime.now(), dayOffset: dayOffset);

  String get monthNameAr => _monthNamesAr[month.clamp(1, 12)];

  String get weekdayNameAr => _weekdayNamesAr[gregorian.weekday.clamp(1, 7)];

  String get formattedAr =>
      '${_arabicDigits(day)} $monthNameAr ${_arabicDigits(year)} هـ';

  String get fullFormattedAr => '$weekdayNameAr • $formattedAr';

  String get gregorianFormattedAr =>
      '${_arabicDigits(gregorian.day)} ${_gregorianMonthsAr[gregorian.month.clamp(1, 12)]} ${_arabicDigits(gregorian.year)} م';

  static String _arabicDigits(int number) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number.toString().split('').map((c) {
      final code = c.codeUnitAt(0) - 48;
      return (code >= 0 && code <= 9) ? digits[code] : c;
    }).join();
  }
}
