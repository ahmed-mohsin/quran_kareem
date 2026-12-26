import 'package:flutter/foundation.dart';

import '../data/sample_mushaf_pages.dart';
import 'quran_reciter.dart';

/// مرجع آية قرآنية برقم السورة ورقم الآية
@immutable
class AyahRef implements Comparable<AyahRef> {
  const AyahRef({required this.surahNumber, required this.ayahNumber});

  final int surahNumber;
  final int ayahNumber;

  String get key => '$surahNumber:$ayahNumber';

  @override
  int compareTo(AyahRef other) {
    final surahCmp = surahNumber.compareTo(other.surahNumber);
    if (surahCmp != 0) return surahCmp;
    return ayahNumber.compareTo(other.ayahNumber);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AyahRef &&
            other.surahNumber == surahNumber &&
            other.ayahNumber == ayahNumber);
  }

  @override
  int get hashCode => Object.hash(surahNumber, ayahNumber);
}

/// نطاق التكرار الخاص بالحفظ والمراجعة
enum AudioRepeatScope {
  off,
  singleAyah,
  currentPage,
  currentSurah,
  customRange;

  String get labelAr => switch (this) {
    AudioRepeatScope.off => 'إيقاف',
    AudioRepeatScope.singleAyah => 'آية واحدة',
    AudioRepeatScope.currentPage => 'الصفحة الحالية',
    AudioRepeatScope.currentSurah => 'السورة الحالية',
    AudioRepeatScope.customRange => 'مدى مخصص',
  };
}

/// إعدادات تكرار الحفظ: تكرار الآية، تكرار المقطع، والسكوت بين الآيات للترديد
@immutable
class HifzRepeatConfig {
  const HifzRepeatConfig({
    this.scope = AudioRepeatScope.off,
    this.ayahRepeatCount = 1,
    this.rangeRepeatCount = 1,
    this.rangeStart,
    this.rangeEnd,
    this.pauseBetweenAyahsSeconds = 0,
  });

  const HifzRepeatConfig.off() : this();

  final AudioRepeatScope scope;

  /// عدد تكرارات الآية الواحدة (٠ تعني تكراراً لا نهائياً)
  final int ayahRepeatCount;

  /// عدد تكرارات النطاق/المقطع الكامل (٠ تعني تكراراً لا نهائياً)
  final int rangeRepeatCount;

  final AyahRef? rangeStart;
  final AyahRef? rangeEnd;

  /// مدة الانتظار بالثواني بعد كل آية لإتاحة الترديد أثناء الحفظ
  final int pauseBetweenAyahsSeconds;

  bool get isActive =>
      scope != AudioRepeatScope.off ||
      ayahRepeatCount != 1 ||
      pauseBetweenAyahsSeconds > 0;

  HifzRepeatConfig copyWith({
    AudioRepeatScope? scope,
    int? ayahRepeatCount,
    int? rangeRepeatCount,
    AyahRef? rangeStart,
    AyahRef? rangeEnd,
    bool clearRange = false,
    int? pauseBetweenAyahsSeconds,
  }) {
    return HifzRepeatConfig(
      scope: scope ?? this.scope,
      ayahRepeatCount: ayahRepeatCount ?? this.ayahRepeatCount,
      rangeRepeatCount: rangeRepeatCount ?? this.rangeRepeatCount,
      rangeStart: clearRange ? null : (rangeStart ?? this.rangeStart),
      rangeEnd: clearRange ? null : (rangeEnd ?? this.rangeEnd),
      pauseBetweenAyahsSeconds:
          pauseBetweenAyahsSeconds ?? this.pauseBetweenAyahsSeconds,
    );
  }

  String get summaryBadgeAr {
    if (!isActive) return 'تكرار';
    final parts = <String>[];
    if (scope != AudioRepeatScope.off) {
      parts.add(scope.labelAr);
    }
    if (ayahRepeatCount == 0) {
      parts.add('∞');
    } else if (ayahRepeatCount > 1) {
      parts.add('${toArabicDigits(ayahRepeatCount)}×');
    }
    if (scope != AudioRepeatScope.off &&
        scope != AudioRepeatScope.singleAyah) {
      if (rangeRepeatCount == 0) {
        parts.add('المقطع ∞');
      } else if (rangeRepeatCount > 1) {
        parts.add('المقطع ${toArabicDigits(rangeRepeatCount)}×');
      }
    }
    if (pauseBetweenAyahsSeconds > 0) {
      parts.add('سكتة ${toArabicDigits(pauseBetweenAyahsSeconds)}ث');
    }
    return parts.join(' • ');
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HifzRepeatConfig &&
            other.scope == scope &&
            other.ayahRepeatCount == ayahRepeatCount &&
            other.rangeRepeatCount == rangeRepeatCount &&
            other.rangeStart == rangeStart &&
            other.rangeEnd == rangeEnd &&
            other.pauseBetweenAyahsSeconds == pauseBetweenAyahsSeconds);
  }

  @override
  int get hashCode => Object.hash(
    scope,
    ayahRepeatCount,
    rangeRepeatCount,
    rangeStart,
    rangeEnd,
    pauseBetweenAyahsSeconds,
  );
}

/// أوضاع مؤقت الإيقاف التلقائي للتلاوة
enum SleepTimerMode {
  off,
  duration,
  afterCurrentPage,
  afterCurrentSurah,
  afterRepeats,
}

/// حالة مؤقت الإيقاف (بمدة زمنية أو بنهاية الصفحة/السورة أو بعد عدد تلاوات)
@immutable
class SleepTimerState {
  const SleepTimerState({
    this.mode = SleepTimerMode.off,
    this.remainingDuration,
    this.remainingRepeats,
  });

  const SleepTimerState.off() : this();

  final SleepTimerMode mode;
  final Duration? remainingDuration;
  final int? remainingRepeats;

  bool get isActive => mode != SleepTimerMode.off;

  String get shortLabelAr {
    switch (mode) {
      case SleepTimerMode.off:
        return 'إيقاف';
      case SleepTimerMode.duration:
        final d = remainingDuration ?? Duration.zero;
        final totalSeconds = d.inSeconds.clamp(0, 86400);
        final hours = totalSeconds ~/ 3600;
        final minutes = (totalSeconds % 3600) ~/ 60;
        final seconds = totalSeconds % 60;
        final mm = toArabicDigits(minutes).padLeft(2, '٠');
        final ss = toArabicDigits(seconds).padLeft(2, '٠');
        if (hours > 0) {
          return '${toArabicDigits(hours)}:$mm:$ss';
        }
        return '$mm:$ss';
      case SleepTimerMode.afterCurrentPage:
        return 'نهاية الصفحة';
      case SleepTimerMode.afterCurrentSurah:
        return 'نهاية السورة';
      case SleepTimerMode.afterRepeats:
        return 'بعد ${toArabicDigits(remainingRepeats ?? 0)}';
    }
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SleepTimerState &&
            other.mode == mode &&
            other.remainingDuration == remainingDuration &&
            other.remainingRepeats == remainingRepeats);
  }

  @override
  int get hashCode => Object.hash(mode, remainingDuration, remainingRepeats);
}

/// بيانات التعريف الصوتية المعروضة في إشعار النظام وشاشة القفل
@immutable
class QuranAudioMediaMetadata {
  const QuranAudioMediaMetadata({
    required this.id,
    required this.title,
    required this.artist,
    this.album = 'القرآن الكريم • مؤمن',
    this.duration,
  });

  factory QuranAudioMediaMetadata.forAyah({
    required QuranReciter reciter,
    required int surahNumber,
    required String surahName,
    required int ayahNumber,
    Duration? duration,
  }) {
    return QuranAudioMediaMetadata(
      id: '${reciter.id}:$surahNumber:$ayahNumber',
      title: '$surahName • آية ${toArabicDigits(ayahNumber)}',
      artist: reciter.nameAr,
      duration: duration,
    );
  }

  factory QuranAudioMediaMetadata.forBasmalah({
    required QuranReciter reciter,
    required int surahNumber,
    required String surahName,
    Duration? duration,
  }) {
    return QuranAudioMediaMetadata(
      id: '${reciter.id}:$surahNumber:0',
      title: '$surahName • البسملة',
      artist: reciter.nameAr,
      duration: duration,
    );
  }

  final String id;
  final String title;
  final String artist;
  final String album;
  final Duration? duration;
}

/// عنصر واحد في قائمة التشغيل الصوتية (سورة + عدد تكرارات مستقل + قارئ مخصص اختياري)
@immutable
class QuranPlaylistItem {
  const QuranPlaylistItem({
    required this.id,
    required this.surahNumber,
    this.repeatCount = 1,
    this.reciterId,
  });

  final String id;
  final int surahNumber;
  final int repeatCount;

  /// معرف القارئ المخصص لهذه السورة؛ إذا كان `null` تُستخدم تلاوة القارئ الأساسي
  final String? reciterId;

  QuranPlaylistItem copyWith({
    String? id,
    int? surahNumber,
    int? repeatCount,
    String? reciterId,
    bool clearReciter = false,
  }) {
    return QuranPlaylistItem(
      id: id ?? this.id,
      surahNumber: surahNumber ?? this.surahNumber,
      repeatCount: repeatCount ?? this.repeatCount,
      reciterId: clearReciter ? null : (reciterId ?? this.reciterId),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      's': surahNumber,
      'r': repeatCount,
      if (reciterId != null) 'q': reciterId,
    };
  }

  static QuranPlaylistItem? fromJson(Map<String, dynamic> map) {
    final rawSurah = map['s'];
    if (rawSurah is! int || rawSurah < 1 || rawSurah > 114) return null;
    final rawId = map['id'];
    final id = (rawId is String && rawId.isNotEmpty)
        ? rawId
        : 'pl_restored_$rawSurah';
    final rawRepeat = map['r'];
    final repeat = (rawRepeat is int ? rawRepeat : 1).clamp(1, 99);
    final rawReciter = map['q'];
    final reciterId = (rawReciter is String && rawReciter.trim().isNotEmpty)
        ? rawReciter.trim()
        : null;
    return QuranPlaylistItem(
      id: id,
      surahNumber: rawSurah,
      repeatCount: repeat,
      reciterId: reciterId,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is QuranPlaylistItem &&
            other.id == id &&
            other.surahNumber == surahNumber &&
            other.repeatCount == repeatCount &&
            other.reciterId == reciterId);
  }

  @override
  int get hashCode => Object.hash(id, surahNumber, repeatCount, reciterId);
}
