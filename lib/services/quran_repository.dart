import 'dart:convert';

import 'package:flutter/services.dart';

class QuranSurah {
  const QuranSurah({
    required this.number,
    required this.name,
    required this.start,
    required this.verseCount,
    this.type = 'Meccan',
  });

  final int number;
  final String name;
  final int start;
  final int verseCount;
  final String type;

  bool get isMakki => type == 'Meccan';
  String get revelationLabel => isMakki ? 'مكية' : 'مدنية';
}

class QuranAyah {
  const QuranAyah({
    required this.surahNumber,
    required this.number,
    required this.text,
  });

  final int surahNumber;
  final int number;
  final String text;

  String get reference => '$surahNumber:$number';
}

class QuranPage {
  const QuranPage({
    required this.number,
    required this.startIndex,
    required this.endIndex,
  });

  final int number;
  final int startIndex;
  final int endIndex;
}

class QuranJuz {
  const QuranJuz({
    required this.number,
    required this.surahNumber,
    required this.ayahNumber,
    required this.startIndex,
  });

  final int number;
  final int surahNumber;
  final int ayahNumber;
  final int startIndex;
}

class QuranHizb {
  const QuranHizb({
    required this.number,
    required this.surahNumber,
    required this.ayahNumber,
    required this.startIndex,
  });

  final int number;
  final int surahNumber;
  final int ayahNumber;
  final int startIndex;

  int get juzNumber => ((number - 1) ~/ 2) + 1;
}

class QuranHizbQuarter {
  const QuranHizbQuarter({
    required this.index,
    required this.hizbNumber,
    required this.quarterInHizb,
    required this.surahNumber,
    required this.ayahNumber,
    required this.startIndex,
  });

  final int index;
  final int hizbNumber;
  final int quarterInHizb;
  final int surahNumber;
  final int ayahNumber;
  final int startIndex;

  int get juzNumber => ((hizbNumber - 1) ~/ 2) + 1;

  String get quarterLabel => switch (quarterInHizb) {
    0 => 'بداية الحزب',
    1 => 'ربع الحزب',
    2 => 'نصف الحزب',
    3 => 'ثلاثة أرباع الحزب',
    _ => '',
  };
}

class QuranSajdah {
  const QuranSajdah({
    required this.number,
    required this.surahNumber,
    required this.ayahNumber,
    required this.startIndex,
    required this.isObligatory,
  });

  final int number;
  final int surahNumber;
  final int ayahNumber;
  final int startIndex;
  final bool isObligatory;

  String get typeLabel => isObligatory ? 'سجدة واجبة' : 'سجدة مستحبة';
}

class QuranRepository {
  QuranRepository._({
    required this.surahs,
    required this.ayahs,
    required this.allAyahs,
    required this.pages,
    required this.juzs,
    required this.hizbs,
    required this.quarters,
    required this.sajdas,
  }) : sajdahByIndex = Map.unmodifiable({
         for (final sajdah in sajdas) sajdah.startIndex: sajdah,
       });

  static const _surahsAsset = 'assets/data/quran-surahs.json';
  static const _textAsset = 'assets/data/quran-uthmani.txt';
  static const _layoutAsset = 'assets/data/quran-mushaf-layout.json';
  static const expectedAyahCount = 6236;
  static const expectedPageCount = 604;
  static const expectedJuzCount = 30;
  static const expectedHizbCount = 60;
  static const expectedQuarterCount = 240;
  static const expectedSajdahCount = 15;
  static Future<QuranRepository>? _cachedLoad;

  static String normalizeSearchText(String value) {
    final normalizedRunes = value.runes.where((rune) {
      final isArabicMark =
          (rune >= 0x0610 && rune <= 0x061A) ||
          (rune >= 0x064B && rune <= 0x065F) ||
          rune == 0x0670 ||
          (rune >= 0x06D6 && rune <= 0x06ED);
      return !isArabicMark && rune != 0x0640;
    });

    return String.fromCharCodes(normalizedRunes)
        .replaceAll('ٱ', 'ا')
        .replaceAll(RegExp('[أإآ]'), 'ا')
        .toLowerCase();
  }

  final List<QuranSurah> surahs;
  final Map<int, List<QuranAyah>> ayahs;
  final List<QuranAyah> allAyahs;
  final List<QuranPage> pages;
  final List<QuranJuz> juzs;
  final List<QuranHizb> hizbs;
  final List<QuranHizbQuarter> quarters;
  final List<QuranSajdah> sajdas;
  final Map<int, QuranSajdah> sajdahByIndex;

  int globalIndexForAyah(QuranAyah ayah) =>
      surahs[ayah.surahNumber - 1].start + ayah.number - 1;

  QuranAyah? ayahForReference(String reference) {
    final parts = reference.split(':');
    if (parts.length != 2) return null;
    final surahNumber = int.tryParse(parts[0]);
    final ayahNumber = int.tryParse(parts[1]);
    if (surahNumber == null ||
        ayahNumber == null ||
        surahNumber < 1 ||
        surahNumber > surahs.length ||
        ayahNumber < 1) {
      return null;
    }

    final surahAyahs = ayahs[surahNumber];
    if (surahAyahs == null || ayahNumber > surahAyahs.length) return null;
    return surahAyahs[ayahNumber - 1];
  }

  QuranJuz juzForIndex(int globalIndex) {
    var low = 0;
    var high = juzs.length - 1;
    while (low <= high) {
      final middle = (low + high) ~/ 2;
      if (juzs[middle].startIndex <= globalIndex) {
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return juzs[high.clamp(0, juzs.length - 1)];
  }

  QuranHizb hizbForIndex(int globalIndex) {
    var low = 0;
    var high = hizbs.length - 1;
    while (low <= high) {
      final middle = (low + high) ~/ 2;
      if (hizbs[middle].startIndex <= globalIndex) {
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return hizbs[high.clamp(0, hizbs.length - 1)];
  }

  QuranHizbQuarter quarterForIndex(int globalIndex) {
    var low = 0;
    var high = quarters.length - 1;
    while (low <= high) {
      final middle = (low + high) ~/ 2;
      if (quarters[middle].startIndex <= globalIndex) {
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return quarters[high.clamp(0, quarters.length - 1)];
  }

  int pageIndexForAyah(QuranAyah ayah) {
    final globalIndex = surahs[ayah.surahNumber - 1].start + ayah.number - 1;
    var low = 0;
    var high = pages.length - 1;
    while (low <= high) {
      final middle = (low + high) ~/ 2;
      if (pages[middle].startIndex <= globalIndex) {
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return high;
  }

  static Future<QuranRepository> load() {
    final cachedLoad = _cachedLoad;
    if (cachedLoad != null) return cachedLoad;

    final load = _load();
    _cachedLoad = load;
    return load.catchError((Object error, StackTrace stackTrace) {
      if (identical(_cachedLoad, load)) _cachedLoad = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  static Future<QuranRepository> _load() async {
    final metadataJson = jsonDecode(await rootBundle.loadString(_surahsAsset));
    if (metadataJson is! List) {
      throw const FormatException('Quran surah metadata must be a list');
    }

    final surahs = <QuranSurah>[];
    var expectedStart = 0;
    for (var index = 0; index < metadataJson.length; index++) {
      final row = metadataJson[index];
      if (row is! Map<String, dynamic>) {
        throw const FormatException('Invalid Quran surah metadata');
      }

      final number = row['number'];
      final name = row['name'];
      final start = row['start'];
      final verseCount = row['verses'];
      final type = row['type'];
      if (number is! int ||
          number != index + 1 ||
          name is! String ||
          name.isEmpty ||
          start is! int ||
          start != expectedStart ||
          verseCount is! int ||
          verseCount < 1) {
        throw FormatException('Invalid metadata for surah ${index + 1}');
      }

      surahs.add(
        QuranSurah(
          number: number,
          name: name,
          start: start,
          verseCount: verseCount,
          type: type is String && (type == 'Meccan' || type == 'Medinan')
              ? type
              : 'Meccan',
        ),
      );
      expectedStart += verseCount;
    }

    if (surahs.length != 114 || expectedStart != expectedAyahCount) {
      throw FormatException(
        'Expected 114 surahs and $expectedAyahCount ayahs, '
        'found ${surahs.length} surahs and $expectedStart ayahs',
      );
    }

    final ayahsBySurah = <int, List<QuranAyah>>{
      for (final surah in surahs) surah.number: <QuranAyah>[],
    };
    final text = await rootBundle.loadString(_textAsset);
    var totalAyahs = 0;
    for (final line in const LineSplitter().convert(text)) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final fields = line.split('|');
      if (fields.length != 3) {
        throw FormatException('Invalid Quran text row ${totalAyahs + 1}');
      }

      final surahNumber = int.tryParse(fields[0]);
      final ayahNumber = int.tryParse(fields[1]);
      if (surahNumber == null || ayahNumber == null) {
        throw FormatException('Invalid Quran text row ${totalAyahs + 1}');
      }
      final surahAyahs = ayahsBySurah[surahNumber];
      if (surahAyahs == null ||
          fields[2].isEmpty ||
          ayahNumber != surahAyahs.length + 1 ||
          ayahNumber > surahs[surahNumber - 1].verseCount) {
        throw FormatException('Invalid Quran text row ${totalAyahs + 1}');
      }

      surahAyahs.add(
        QuranAyah(
          surahNumber: surahNumber,
          number: ayahNumber,
          text: fields[2],
        ),
      );
      totalAyahs++;
    }

    if (totalAyahs != expectedAyahCount ||
        surahs.any(
          (surah) => ayahsBySurah[surah.number]!.length != surah.verseCount,
        )) {
      throw FormatException(
        'Quran text integrity check failed: expected $expectedAyahCount '
        'ayahs, found $totalAyahs',
      );
    }

    final allAyahs = [
      for (final surah in surahs) ...ayahsBySurah[surah.number]!,
    ];
    final layoutJson = jsonDecode(await rootBundle.loadString(_layoutAsset));
    if (layoutJson is! Map<String, dynamic> ||
        layoutJson['pages'] is! List ||
        layoutJson['juz'] is! List) {
      throw const FormatException('Invalid Quran page layout data');
    }

    final pageStarts = layoutJson['pages'] as List;
    if (pageStarts.length != expectedPageCount ||
        pageStarts.first != 0 ||
        pageStarts.any((index) => index is! int) ||
        pageStarts.toSet().length != expectedPageCount ||
        pageStarts.last >= expectedAyahCount) {
      throw const FormatException('Invalid Quran page boundaries');
    }
    final pages = List<QuranPage>.generate(expectedPageCount, (index) {
      final startIndex = pageStarts[index] as int;
      if (index > 0 && startIndex <= (pageStarts[index - 1] as int)) {
        throw FormatException('Invalid Quran page boundary ${index + 1}');
      }
      return QuranPage(
        number: index + 1,
        startIndex: startIndex,
        endIndex: index + 1 < pageStarts.length
            ? pageStarts[index + 1] as int
            : expectedAyahCount,
      );
    }, growable: false);

    final juzJson = layoutJson['juz'] as List;
    if (juzJson.length != expectedJuzCount) {
      throw const FormatException('Expected 30 Quran juz');
    }
    final juzs = <QuranJuz>[];
    for (var index = 0; index < juzJson.length; index++) {
      final row = juzJson[index];
      if (row is! Map<String, dynamic>) {
        throw FormatException('Invalid Quran juz ${index + 1}');
      }
      final number = row['number'];
      final surahNumber = row['surah'];
      final ayahNumber = row['ayah'];
      final startIndex = row['start'];
      if (number is! int ||
          number != index + 1 ||
          surahNumber is! int ||
          surahNumber < 1 ||
          surahNumber > surahs.length ||
          ayahNumber is! int ||
          ayahNumber < 1 ||
          ayahNumber > surahs[surahNumber - 1].verseCount ||
          startIndex is! int ||
          startIndex != surahs[surahNumber - 1].start + ayahNumber - 1 ||
          (index > 0 && startIndex <= juzs.last.startIndex)) {
        throw FormatException('Invalid Quran juz ${index + 1}');
      }
      juzs.add(
        QuranJuz(
          number: number,
          surahNumber: surahNumber,
          ayahNumber: ayahNumber,
          startIndex: startIndex,
        ),
      );
    }

    final hizbsJson = layoutJson['hizbs'] as List?;
    final quartersJson = layoutJson['quarters'] as List?;
    if (hizbsJson == null ||
        hizbsJson.length != expectedHizbCount ||
        quartersJson == null ||
        quartersJson.length != expectedQuarterCount) {
      throw const FormatException('Invalid Quran hizb or quarter data');
    }

    final hizbs = <QuranHizb>[];
    for (var index = 0; index < hizbsJson.length; index++) {
      final row = hizbsJson[index];
      if (row is! Map<String, dynamic>) {
        throw FormatException('Invalid Quran hizb ${index + 1}');
      }
      final number = row['number'];
      final surahNumber = row['surah'];
      final ayahNumber = row['ayah'];
      final startIndex = row['start'];
      if (number is! int ||
          number != index + 1 ||
          surahNumber is! int ||
          surahNumber < 1 ||
          surahNumber > surahs.length ||
          ayahNumber is! int ||
          ayahNumber < 1 ||
          ayahNumber > surahs[surahNumber - 1].verseCount ||
          startIndex is! int ||
          startIndex != surahs[surahNumber - 1].start + ayahNumber - 1 ||
          (index > 0 && startIndex <= hizbs.last.startIndex)) {
        throw FormatException('Invalid Quran hizb ${index + 1}');
      }
      hizbs.add(
        QuranHizb(
          number: number,
          surahNumber: surahNumber,
          ayahNumber: ayahNumber,
          startIndex: startIndex,
        ),
      );
    }

    final quarters = <QuranHizbQuarter>[];
    for (var index = 0; index < quartersJson.length; index++) {
      final row = quartersJson[index];
      if (row is! Map<String, dynamic>) {
        throw FormatException('Invalid Quran quarter ${index + 1}');
      }
      final quarterIndex = row['index'];
      final hizbNumber = row['hizb'];
      final quarterInHizb = row['quarter'];
      final surahNumber = row['surah'];
      final ayahNumber = row['ayah'];
      final startIndex = row['start'];
      if (quarterIndex is! int ||
          quarterIndex != index + 1 ||
          hizbNumber is! int ||
          hizbNumber < 1 ||
          hizbNumber > expectedHizbCount ||
          quarterInHizb is! int ||
          quarterInHizb < 0 ||
          quarterInHizb > 3 ||
          surahNumber is! int ||
          surahNumber < 1 ||
          surahNumber > surahs.length ||
          ayahNumber is! int ||
          ayahNumber < 1 ||
          ayahNumber > surahs[surahNumber - 1].verseCount ||
          startIndex is! int ||
          startIndex != surahs[surahNumber - 1].start + ayahNumber - 1 ||
          (index > 0 && startIndex <= quarters.last.startIndex)) {
        throw FormatException('Invalid Quran quarter ${index + 1}');
      }
      quarters.add(
        QuranHizbQuarter(
          index: quarterIndex,
          hizbNumber: hizbNumber,
          quarterInHizb: quarterInHizb,
          surahNumber: surahNumber,
          ayahNumber: ayahNumber,
          startIndex: startIndex,
        ),
      );
    }

    final sajdasJson = layoutJson['sajdas'] as List?;
    if (sajdasJson == null || sajdasJson.length != expectedSajdahCount) {
      throw const FormatException('Invalid Quran sajdah data');
    }

    final sajdas = <QuranSajdah>[];
    for (var index = 0; index < sajdasJson.length; index++) {
      final row = sajdasJson[index];
      if (row is! Map<String, dynamic>) {
        throw FormatException('Invalid Quran sajdah ${index + 1}');
      }
      final number = row['number'];
      final surahNumber = row['surah'];
      final ayahNumber = row['ayah'];
      final startIndex = row['start'];
      final type = row['type'];
      if (number is! int ||
          number != index + 1 ||
          surahNumber is! int ||
          surahNumber < 1 ||
          surahNumber > surahs.length ||
          ayahNumber is! int ||
          ayahNumber < 1 ||
          ayahNumber > surahs[surahNumber - 1].verseCount ||
          startIndex is! int ||
          startIndex != surahs[surahNumber - 1].start + ayahNumber - 1 ||
          type is! String ||
          (type != 'obligatory' && type != 'recommended')) {
        throw FormatException('Invalid Quran sajdah ${index + 1}');
      }
      sajdas.add(
        QuranSajdah(
          number: number,
          surahNumber: surahNumber,
          ayahNumber: ayahNumber,
          startIndex: startIndex,
          isObligatory: type == 'obligatory',
        ),
      );
    }

    return QuranRepository._(
      surahs: List.unmodifiable(surahs),
      ayahs: Map.unmodifiable({
        for (final entry in ayahsBySurah.entries)
          entry.key: List<QuranAyah>.unmodifiable(entry.value),
      }),
      allAyahs: List.unmodifiable(allAyahs),
      pages: List.unmodifiable(pages),
      juzs: List.unmodifiable(juzs),
      hizbs: List.unmodifiable(hizbs),
      quarters: List.unmodifiable(quarters),
      sajdas: List.unmodifiable(sajdas),
    );
  }
}
