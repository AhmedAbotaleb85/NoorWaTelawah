import 'package:azkaralyoum/services/quran_repository.dart';
import 'package:azkaralyoum/utils/screen_wakelock.dart';
import 'package:azkaralyoum/widgets/mushaf_ornaments.dart';
import 'package:flutter/material.dart';

class QuranMushafReaderScreen extends StatefulWidget {
  const QuranMushafReaderScreen({
    required this.repository,
    required this.initialSurah,
    required this.initialAyah,
    required this.bookmarks,
    required this.onToggleBookmark,
    required this.onSaveLastRead,
    super.key,
  });

  final QuranRepository repository;
  final QuranSurah initialSurah;
  final int initialAyah;
  final Set<String> bookmarks;
  final Future<void> Function(QuranAyah ayah) onToggleBookmark;
  final Future<void> Function(QuranAyah ayah) onSaveLastRead;

  @override
  State<QuranMushafReaderScreen> createState() =>
      _QuranMushafReaderScreenState();
}

class _QuranMushafReaderScreenState extends State<QuranMushafReaderScreen> {
  static const _basmala = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ';
  static const _basmalaPrefixes = [
    'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ ',
    'بِّسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ ',
  ];

  late final PageController _pageController;
  late final Set<String> _bookmarks;
  late QuranAyah _selectedAyah;
  late int _pageIndex;
  bool _keepScreenOn = true;
  Future<void> _positionSaveQueue = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _bookmarks = Set<String>.from(widget.bookmarks);
    _selectedAyah = widget
        .repository
        .ayahs[widget.initialSurah.number]![widget.initialAyah - 1];
    _pageIndex = widget.repository.pageIndexForAyah(_selectedAyah);
    _pageController = PageController(initialPage: _pageIndex);
    ScreenWakelock.setEnabled(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _queueReadingPosition(_selectedAyah);
    });
  }

  @override
  void dispose() {
    ScreenWakelock.setEnabled(false);
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _toggleKeepScreenOn() async {
    final next = !_keepScreenOn;
    setState(() => _keepScreenOn = next);
    await ScreenWakelock.setEnabled(next);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          next
              ? 'تم تفعيل إبقاء الشاشة مضاءة أثناء القراءة'
              : 'تم إيقاف إبقاء الشاشة مضاءة',
        ),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  Future<void> _turnPage(int delta) async {
    final nextPage = (_pageIndex + delta).clamp(
      0,
      widget.repository.pages.length - 1,
    );
    if (nextPage != _pageIndex) {
      await _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _toggleSelectedBookmark() async {
    final ayah = _selectedAyah;
    await _runAction(() async {
      await widget.onToggleBookmark(ayah);
      if (!mounted) return;
      setState(() {
        if (!_bookmarks.add(ayah.reference)) {
          _bookmarks.remove(ayah.reference);
        }
      });
    }, _bookmarks.contains(ayah.reference) ? 'أزيلت العلامة' : 'حُفظت الآية');
  }

  Future<void> _saveSelectedPosition() async {
    await _runAction(
      () => widget.onSaveLastRead(_selectedAyah),
      'تم حفظ موضع القراءة',
    );
  }

  void _queueReadingPosition(QuranAyah ayah) {
    _positionSaveQueue = _positionSaveQueue.then(
      (_) => _rememberReadingPosition(ayah),
    );
  }

  Future<void> _rememberReadingPosition(QuranAyah ayah) async {
    try {
      await widget.onSaveLastRead(ayah);
    } catch (error, stackTrace) {
      debugPrint(
        'Could not automatically save Quran position: $error\n$stackTrace',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر حفظ موضع القراءة تلقائيًا.')),
      );
    }
  }

  Future<void> _runAction(
    Future<void> Function() action,
    String successMessage,
  ) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(successMessage),
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('Could not save Quran reading state: $error\n$stackTrace');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر حفظ التغيير. حاول مرة أخرى.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final outerBg = isDark ? MushafPalette.outerDark : MushafPalette.outerLight;
    final controlForeground = isDark
        ? MushafPalette.nightInk
        : MushafPalette.ink;
    final page = widget.repository.pages[_pageIndex];
    final firstAyah = widget.repository.allAyahs[page.startIndex];
    final surah = widget.repository.surahs[firstAyah.surahNumber - 1];
    final isBookmarked = _bookmarks.contains(_selectedAyah.reference);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: outerBg,
        body: Column(
          children: [
            _buildTopHeader(surah),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.repository.pages.length,
                onPageChanged: (index) {
                  final ayah = widget
                      .repository
                      .allAyahs[widget.repository.pages[index].startIndex];
                  setState(() {
                    _pageIndex = index;
                    _selectedAyah = ayah;
                  });
                  _queueReadingPosition(ayah);
                },
                itemBuilder: (context, index) =>
                    _buildPaperPage(widget.repository.pages[index]),
              ),
            ),
            _buildReadingActions(controlForeground, isBookmarked),
            _buildPageControls(controlForeground),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader(QuranSurah surah) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [MushafPalette.primary, MushafPalette.primaryDark],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Color(0x2E000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
          child: Row(
            children: [
              const BackButton(color: Colors.white),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'سورة ${surah.name}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${surah.revelationLabel} · ${_arabicNumber(surah.verseCount)} آية',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _toggleKeepScreenOn,
                tooltip: _keepScreenOn
                    ? 'إبقاء الشاشة مضاءة (مفعّل)'
                    : 'إبقاء الشاشة مضاءة (متوقف)',
                icon: Icon(
                  _keepScreenOn
                      ? Icons.light_mode_rounded
                      : Icons.light_mode_outlined,
                  color: _keepScreenOn
                      ? MushafPalette.gold
                      : Colors.white.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPaperPage(QuranPage page) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final juz = widget.repository.juzForIndex(page.startIndex);
    final hizb = widget.repository.hizbForIndex(page.startIndex);
    final quarter = widget.repository.quarterForIndex(page.startIndex);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? const [
                    MushafPalette.outerDark,
                    MushafPalette.nightSurface,
                    MushafPalette.outerDark,
                  ]
                : const [
                    MushafPalette.paperTop,
                    MushafPalette.paperMid,
                    MushafPalette.paperBottom,
                  ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x291E1214),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: CustomPaint(
          painter: const MushafPageFramePainter(
            accentColor: MushafPalette.gold,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: _buildPageText(page),
                  ),
                ),
                _buildPaperFooter(page.number, juz, hizb, quarter),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPageText(QuranPage page) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ornamentColor = isDark ? MushafPalette.gold : MushafPalette.primary;
    final juzStarts = {
      for (final juz in widget.repository.juzs) juz.startIndex: juz,
    };
    final hizbStarts = {
      for (final hizb in widget.repository.hizbs) hizb.startIndex: hizb,
    };
    final quarterStarts = {
      for (final q in widget.repository.quarters) q.startIndex: q,
    };

    final ayahs = widget.repository.allAyahs.sublist(
      page.startIndex,
      page.endIndex,
    );
    final blocks = <Widget>[];
    var paragraphAyahs = <QuranAyah>[];

    void addParagraph() {
      if (paragraphAyahs.isEmpty) return;
      blocks.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text.rich(
            TextSpan(
              children: [
                for (final ayah in paragraphAyahs) ...[
                  ..._buildAyahTextSpans(ayah),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: MushafAyahMarker(
                      numberArabic: _arabicNumber(ayah.number),
                      selected: _selectedAyah.reference == ayah.reference,
                      color: MushafPalette.gold,
                      numberColor: isDark
                          ? MushafPalette.nightInk
                          : MushafPalette.primary,
                      onTap: () {
                        setState(() => _selectedAyah = ayah);
                        _queueReadingPosition(ayah);
                      },
                    ),
                  ),
                  if (widget.repository.sajdahByIndex[widget.repository
                          .globalIndexForAyah(ayah)] !=
                      null)
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? MushafPalette.nightSurface
                                : MushafPalette.primarySoft,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: ornamentColor.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            '۩ ${widget.repository.sajdahByIndex[widget.repository.globalIndexForAyah(ayah)]!.typeLabel}',
                            style: TextStyle(
                              color: ornamentColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const TextSpan(text: ' '),
                ],
              ],
            ),
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
          ),
        ),
      );
      paragraphAyahs = [];
    }

    for (final ayah in ayahs) {
      final globalIndex = widget.repository.globalIndexForAyah(ayah);
      final juz = juzStarts[globalIndex];
      final hizb = hizbStarts[globalIndex];
      final quarter = quarterStarts[globalIndex];
      final startsSurah = ayah.number == 1;
      final hasDivision = juz != null || hizb != null || quarter != null;

      if (hasDivision || startsSurah) {
        addParagraph();
        if (hasDivision) {
          blocks.add(
            _buildDivisionMarker(juz: juz, hizb: hizb, quarter: quarter),
          );
        }
        if (startsSurah) {
          final surah = widget.repository.surahs[ayah.surahNumber - 1];
          blocks.add(
            MushafSurahBanner(
              surahName: surah.name,
              surahNumberArabic: _arabicNumber(surah.number),
              revelationLabel: surah.revelationLabel,
              color: ornamentColor,
            ),
          );
          if (surah.number != 1 && surah.number != 9) {
            blocks.add(_buildBasmala());
          }
        }
      }
      paragraphAyahs.add(ayah);
    }
    addParagraph();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: blocks,
    );
  }

  List<InlineSpan> _buildAyahTextSpans(QuranAyah ayah) {
    final text = _displayAyahText(ayah);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = MushafPalette.gold;
    final baseStyle = TextStyle(
      color: isDark ? MushafPalette.nightInk : MushafPalette.ink,
      fontFamily: 'AmiriQuran',
      fontSize: 23.5,
      height: 1.85,
    );
    if (!text.contains('۩')) {
      return [TextSpan(text: '$text ', style: baseStyle)];
    }
    final parts = text.split('۩');
    final spans = <InlineSpan>[];
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) {
        spans.add(TextSpan(text: parts[i], style: baseStyle));
      }
      if (i < parts.length - 1) {
        spans.add(
          TextSpan(
            text: '۩',
            style: TextStyle(
              color: accent,
              fontFamily: 'AmiriQuran',
              fontSize: 24,
              fontWeight: FontWeight.bold,
              height: 1.85,
            ),
          ),
        );
      }
    }
    spans.add(TextSpan(text: ' ', style: baseStyle));
    return spans;
  }

  String _displayAyahText(QuranAyah ayah) {
    if (ayah.number == 1 && ayah.surahNumber != 1 && ayah.surahNumber != 9) {
      for (final prefix in _basmalaPrefixes) {
        if (ayah.text.startsWith(prefix)) {
          return ayah.text.substring(prefix.length);
        }
      }
    }
    return ayah.text;
  }

  Widget _buildBasmala() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 6),
      child: Text(
        _basmala,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: isDark ? MushafPalette.nightInk : MushafPalette.ink,
          fontFamily: 'AmiriQuran',
          fontSize: 22,
          height: 1.45,
        ),
      ),
    );
  }

  Widget _buildDivisionMarker({
    QuranJuz? juz,
    QuranHizb? hizb,
    QuranHizbQuarter? quarter,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = MushafPalette.gold;
    final labelColor = isDark ? MushafPalette.nightInk : MushafPalette.primary;
    final badgeColor = isDark
        ? MushafPalette.nightSurface
        : MushafPalette.primarySoft;
    final parts = <String>[
      if (juz != null) 'الجزء ${_arabicNumber(juz.number)}',
      if (hizb != null) 'الحزب ${_arabicNumber(hizb.number)}',
      if (hizb == null && quarter != null && quarter.quarterInHizb > 0)
        '${quarter.quarterLabel} (${_arabicNumber(quarter.hizbNumber)})',
    ];
    if (parts.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Divider(
              color: accent.withValues(alpha: 0.55),
              thickness: 0.9,
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accent.withValues(alpha: 0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '۞ ',
                  style: TextStyle(
                    color: accent,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  parts.join(' · '),
                  style: TextStyle(
                    color: labelColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Divider(
              color: accent.withValues(alpha: 0.55),
              thickness: 0.9,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaperFooter(
    int pageNumber,
    QuranJuz juz,
    QuranHizb hizb,
    QuranHizbQuarter quarter,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? MushafPalette.gold : MushafPalette.primary;
    final hizbText = quarter.quarterInHizb == 0
        ? 'الحزب ${_arabicNumber(hizb.number)}'
        : 'الحزب ${_arabicNumber(hizb.number)} · ${quarter.quarterLabel}';

    return Container(
      padding: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: accent.withValues(alpha: 0.4), width: 0.8),
        ),
      ),
      child: Row(
        children: [
          Text(
            'الجزء ${_arabicNumber(juz.number)}',
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          Expanded(
            child: Text(
              _arabicNumber(pageNumber),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text(
            hizbText,
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadingActions(Color foreground, bool isBookmarked) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? MushafPalette.gold : MushafPalette.primary;
    final surah = widget.repository.surahs[_selectedAyah.surahNumber - 1];
    final hizb = widget.repository.hizbForIndex(
      widget.repository.globalIndexForAyah(_selectedAyah),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'سورة ${surah.name} · آية ${_arabicNumber(_selectedAyah.number)} · الحزب ${_arabicNumber(hizb.number)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground.withValues(alpha: 0.78),
                fontSize: 12,
              ),
            ),
          ),
          IconButton(
            tooltip: isBookmarked ? 'إزالة العلامة' : 'حفظ الآية المحددة',
            visualDensity: VisualDensity.compact,
            onPressed: _toggleSelectedBookmark,
            icon: Icon(
              isBookmarked
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              color: accent,
            ),
          ),
          IconButton(
            tooltip: 'حفظ موضع القراءة',
            visualDensity: VisualDensity.compact,
            onPressed: _saveSelectedPosition,
            icon: Icon(Icons.my_location_rounded, color: accent),
          ),
        ],
      ),
    );
  }

  Widget _buildPageControls(Color foreground) {
    final lastPage = _pageIndex == widget.repository.pages.length - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Row(
        children: [
          IconButton(
            tooltip: 'الصفحة السابقة',
            onPressed: _pageIndex > 0 ? () => _turnPage(-1) : null,
            icon: Icon(Icons.chevron_right_rounded, color: foreground),
          ),
          Expanded(
            child: Text(
              'صفحة ${_arabicNumber(_pageIndex + 1)} من ${_arabicNumber(widget.repository.pages.length)}',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: foreground.withValues(alpha: 0.78),
                fontSize: 12,
              ),
            ),
          ),
          IconButton(
            tooltip: 'الصفحة التالية',
            onPressed: !lastPage ? () => _turnPage(1) : null,
            icon: Icon(Icons.chevron_left_rounded, color: foreground),
          ),
        ],
      ),
    );
  }

  String _arabicNumber(int number) {
    const digits = '٠١٢٣٤٥٦٧٨٩';
    return number
        .toString()
        .split('')
        .map((digit) => digits[int.parse(digit)])
        .join();
  }
}
