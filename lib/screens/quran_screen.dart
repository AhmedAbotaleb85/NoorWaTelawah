import 'dart:async';

import 'package:azkaralyoum/services/quran_repository.dart';
import 'package:azkaralyoum/screens/quran_mushaf_reader_screen.dart';
import 'package:azkaralyoum/screens/quran_husary_moalim_screen.dart';
import 'package:azkaralyoum/utils/app_colors.dart';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class QuranScreen extends StatefulWidget {
  const QuranScreen({this.resumeLastReadOnStart = false, super.key});

  final bool resumeLastReadOnStart;

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen>
    with SingleTickerProviderStateMixin {
  static const _bookmarksKey = 'quran_bookmarks';
  static const _lastReadKey = 'quran_last_read';
  late final TabController _tabController;
  late Future<QuranRepository> _repositoryFuture;
  Set<String> _bookmarks = {};
  String? _lastRead;
  String _query = '';
  Object? _preferencesError;
  bool _isLoadingPreferences = true;
  bool _didResumeLastRead = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _repositoryFuture = QuranRepository.load();
    _loadReadingState();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadReadingState() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _bookmarks = preferences.getStringList(_bookmarksKey)?.toSet() ?? {};
        _lastRead = preferences.getString(_lastReadKey);
        _preferencesError = null;
        _isLoadingPreferences = false;
      });
      if (widget.resumeLastReadOnStart) {
        unawaited(_resumeLastReadIfRequested());
      }
    } catch (error, stackTrace) {
      debugPrint('Could not load Quran reading state: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _preferencesError = error;
        _isLoadingPreferences = false;
      });
    }
  }

  Future<void> _toggleBookmark(QuranAyah ayah) async {
    final nextBookmarks = Set<String>.from(_bookmarks);
    if (!nextBookmarks.add(ayah.reference)) {
      nextBookmarks.remove(ayah.reference);
    }
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setStringList(
      _bookmarksKey,
      nextBookmarks.toList()..sort(),
    );
    if (!saved) throw StateError('Could not save Quran bookmark');
    if (mounted) setState(() => _bookmarks = nextBookmarks);
  }

  Future<void> _saveLastRead(QuranAyah ayah) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(_lastReadKey, ayah.reference);
    if (!saved) throw StateError('Could not save Quran reading position');
    if (mounted) setState(() => _lastRead = ayah.reference);
  }

  Future<void> _resumeLastReadIfRequested() async {
    if (_didResumeLastRead) return;
    _didResumeLastRead = true;

    final reference = _lastRead;
    if (reference == null) return;

    try {
      final repository = await _repositoryFuture;
      final ayah = repository.ayahForReference(reference);
      if (!mounted || ayah == null) return;
      final surah = repository.surahs[ayah.surahNumber - 1];
      await _openSurah(repository, surah, initialAyah: ayah.number);
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not resume Quran reading: $error\n$stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر استعادة موضع القراءة')),
        );
      }
    }
  }

  Future<void> _openSurah(
    QuranRepository repository,
    QuranSurah surah, {
    int initialAyah = 1,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => QuranMushafReaderScreen(
          repository: repository,
          initialSurah: surah,
          initialAyah: initialAyah,
          bookmarks: _bookmarks,
          onToggleBookmark: _toggleBookmark,
          onSaveLastRead: _saveLastRead,
        ),
      ),
    );
  }

  Future<void> _openJuz(QuranRepository repository, QuranJuz juz) async {
    final surah = repository.surahs[juz.surahNumber - 1];
    await _openSurah(repository, surah, initialAyah: juz.ayahNumber);
  }

  Future<void> _openHizb(QuranRepository repository, QuranHizb hizb) async {
    final surah = repository.surahs[hizb.surahNumber - 1];
    await _openSurah(repository, surah, initialAyah: hizb.ayahNumber);
  }

  Future<void> _openTanzil() async {
    final uri = Uri.parse('https://tanzil.net');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذر فتح موقع مصدر النص')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark ? AppColors.nightNavy : AppColors.warmPaper;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: AppColors.navy,
          foregroundColor: AppColors.gold,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'القرآن الكريم',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        bottomNavigationBar: AdBannerBar(backgroundColor: background),
        body: FutureBuilder<QuranRepository>(
          future: _repositoryFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _buildError(snapshot.error);
            }
            if (!snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.gold),
              );
            }
            return _buildLibrary(snapshot.data!);
          },
        ),
      ),
    );
  }

  Widget _buildLibrary(QuranRepository repository) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.nightInk : AppColors.paperInk;
    final cardColor = isDark ? AppColors.nightSurface : AppColors.paperSurface;
    final normalizedQuery = QuranRepository.normalizeSearchText(_query.trim());
    final visibleSurahs = repository.surahs
        .where((surah) {
          return normalizedQuery.isEmpty ||
              QuranRepository.normalizeSearchText(
                surah.name,
              ).contains(normalizedQuery) ||
              surah.number.toString() == normalizedQuery;
        })
        .toList(growable: false);
    final matchingAyahs = normalizedQuery.isEmpty
        ? const <QuranAyah>[]
        : repository.allAyahs
              .where(
                (ayah) => QuranRepository.normalizeSearchText(
                  ayah.text,
                ).contains(normalizedQuery),
              )
              .toList(growable: false);
    final savedAyahs = _bookmarks
        .map(repository.ayahForReference)
        .whereType<QuranAyah>()
        .where(
          (ayah) =>
              normalizedQuery.isEmpty ||
              QuranRepository.normalizeSearchText(
                ayah.text,
              ).contains(normalizedQuery) ||
              QuranRepository.normalizeSearchText(
                repository.surahs[ayah.surahNumber - 1].name,
              ).contains(normalizedQuery),
        )
        .toList(growable: false);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navy, AppColors.nightNavy],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.menu_book_rounded, color: AppColors.gold),
                    SizedBox(width: 8),
                    Text(
                      'مصحفك في كل وقت',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (_lastRead != null) ...[
                  const SizedBox(height: 14),
                  _buildContinueReading(repository),
                ],
                const SizedBox(height: 5),
                Text(
                  'تصفّح المصحف صفحةً صفحة، مع السور والأجزاء',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                Material(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const QuranHusaryMoalimScreen(),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(13),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.headphones_rounded,
                            color: AppColors.gold,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'استمع للمصحف المعلم بصوت الشيخ الحصري',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 15,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_preferencesError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
            child: Material(
              color: Colors.orange.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                title: const Text('تعذر تحميل علامات القراءة المحفوظة'),
                trailing: IconButton(
                  onPressed: _loadReadingState,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'إعادة المحاولة',
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
          child: TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'ابحث عن سورة أو كلمة في آية',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: cardColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        TabBar(
          controller: _tabController,
          labelColor: AppColors.navy,
          unselectedLabelColor: textColor.withValues(alpha: 0.6),
          indicatorColor: AppColors.gold,
          tabs: const [
            Tab(text: 'السور'),
            Tab(text: 'الأجزاء'),
            Tab(text: 'السجدات'),
            Tab(text: 'العلامات المحفوظة'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              normalizedQuery.isEmpty
                  ? _buildSurahList(
                      repository,
                      visibleSurahs,
                      cardColor,
                      textColor,
                    )
                  : matchingAyahs.isNotEmpty
                  ? _buildAyahSearchResults(
                      repository,
                      matchingAyahs,
                      cardColor,
                      textColor,
                    )
                  : _buildSurahList(
                      repository,
                      visibleSurahs,
                      cardColor,
                      textColor,
                    ),
              _buildJuzList(repository, cardColor, textColor),
              _buildSajdahList(repository, cardColor, textColor),
              _isLoadingPreferences
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.gold),
                    )
                  : _buildBookmarks(
                      repository,
                      savedAyahs,
                      cardColor,
                      textColor,
                    ),
            ],
          ),
        ),
        _buildAttribution(textColor),
      ],
    );
  }

  Widget _buildContinueReading(QuranRepository repository) {
    final ayah = repository.ayahForReference(_lastRead!);
    if (ayah == null) return const SizedBox.shrink();
    final surah = repository.surahs[ayah.surahNumber - 1];
    return Material(
      color: Colors.white.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openSurah(repository, surah, initialAyah: ayah.number),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.history_rounded, color: AppColors.gold),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'متابعة من آخر موضع · ${surah.name} · آية ${ayah.number}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios,
                color: Colors.white,
                size: 15,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSurahList(
    QuranRepository repository,
    List<QuranSurah> surahs,
    Color cardColor,
    Color textColor,
  ) {
    if (surahs.isEmpty) return _buildEmpty('لا توجد سورة بهذا الاسم');
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
      itemCount: surahs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final surah = surahs[index];
        return Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          child: ListTile(
            onTap: () => _openSurah(repository, surah),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            leading: Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.goldTint,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                '${surah.number}',
                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            title: Text(
              surah.name,
              style: TextStyle(
                color: textColor,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '${surah.revelationLabel} · ${surah.verseCount} آية',
              style: TextStyle(color: textColor.withValues(alpha: 0.62)),
            ),
            trailing: Icon(Icons.chevron_left, color: textColor),
          ),
        );
      },
    );
  }

  Widget _buildAyahSearchResults(
    QuranRepository repository,
    List<QuranAyah> ayahs,
    Color cardColor,
    Color textColor,
  ) {
    if (ayahs.isEmpty) return _buildEmpty('لا توجد آيات تطابق البحث');
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
      itemCount: ayahs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final ayah = ayahs[index];
        final surah = repository.surahs[ayah.surahNumber - 1];
        return Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          child: ListTile(
            onTap: () =>
                _openSurah(repository, surah, initialAyah: ayah.number),
            title: Text(
              ayah.text,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              style: TextStyle(color: textColor, fontSize: 19, height: 1.8),
            ),
            subtitle: Text('${surah.name} · آية ${_arabicNumber(ayah.number)}'),
            trailing: const Icon(Icons.chevron_left),
          ),
        );
      },
    );
  }

  Widget _buildBookmarks(
    QuranRepository repository,
    List<QuranAyah> ayahs,
    Color cardColor,
    Color textColor,
  ) {
    if (ayahs.isEmpty) {
      return _buildEmpty('احفظ آية لتجدها هنا');
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
      itemCount: ayahs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final ayah = ayahs[index];
        final surah = repository.surahs[ayah.surahNumber - 1];
        return Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          child: ListTile(
            onTap: () =>
                _openSurah(repository, surah, initialAyah: ayah.number),
            title: Text(
              ayah.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              style: TextStyle(color: textColor, fontSize: 19, height: 1.8),
            ),
            subtitle: Text('${surah.name} · آية ${ayah.number}'),
            trailing: const Icon(Icons.chevron_left),
          ),
        );
      },
    );
  }

  Widget _buildJuzList(
    QuranRepository repository,
    Color cardColor,
    Color textColor,
  ) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
      itemCount: repository.juzs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final juz = repository.juzs[index];
        final surah = repository.surahs[juz.surahNumber - 1];
        final firstHizb = repository.hizbs[index * 2];
        final secondHizb = repository.hizbs[index * 2 + 1];
        final secondHizbSurah = repository.surahs[secondHizb.surahNumber - 1];

        return Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openJuz(repository, juz),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.goldTint,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Text(
                          _arabicNumber(juz.number),
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الجزء ${_arabicNumber(juz.number)}',
                              style: TextStyle(
                                color: textColor,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'يبدأ من سورة ${surah.name} · آية ${_arabicNumber(juz.ayahNumber)}',
                              style: TextStyle(
                                color: textColor.withValues(alpha: 0.62),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_left, color: textColor),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildHizbChip(
                        repository: repository,
                        hizb: firstHizb,
                        surahName: surah.name,
                        textColor: textColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildHizbChip(
                        repository: repository,
                        hizb: secondHizb,
                        surahName: secondHizbSurah.name,
                        textColor: textColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHizbChip({
    required QuranRepository repository,
    required QuranHizb hizb,
    required String surahName,
    required Color textColor,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _openHizb(repository, hizb),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.goldTint,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'الحزب ${_arabicNumber(hizb.number)}',
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '$surahName · ${_arabicNumber(hizb.ayahNumber)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor.withValues(alpha: 0.72),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSajdahList(
    QuranRepository repository,
    Color cardColor,
    Color textColor,
  ) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
      itemCount: repository.sajdas.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final sajdah = repository.sajdas[index];
        final surah = repository.surahs[sajdah.surahNumber - 1];
        final pageNumber =
            repository.pageIndexForAyah(
              repository.ayahs[sajdah.surahNumber]![sajdah.ayahNumber - 1],
            ) +
            1;
        return Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          child: ListTile(
            onTap: () =>
                _openSurah(repository, surah, initialAyah: sajdah.ayahNumber),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            leading: Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.goldTint,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                '۩ ${_arabicNumber(sajdah.number)}',
                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            title: Text(
              'سورة ${surah.name} · آية ${_arabicNumber(sajdah.ayahNumber)}',
              style: TextStyle(
                color: textColor,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '${sajdah.typeLabel} · صفحة ${_arabicNumber(pageNumber)}',
              style: TextStyle(color: textColor.withValues(alpha: 0.62)),
            ),
            trailing: Icon(Icons.chevron_left, color: textColor),
          ),
        );
      },
    );
  }

  Widget _buildEmpty(String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bookmark_border_rounded, size: 42, color: AppColors.gold),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );

  Widget _buildAttribution(Color textColor) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    child: Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'النص وتخطيط الصفحات من مشروع تنزيل (Tanzil) · بلا إعلانات',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: textColor.withValues(alpha: 0.65),
            fontSize: 11,
          ),
        ),
        TextButton(
          onPressed: _openTanzil,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('tanzil.net', style: TextStyle(fontSize: 11)),
        ),
      ],
    ),
  );

  Widget _buildError(Object? error) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 42),
          const SizedBox(height: 12),
          const Text(
            'تعذر تحميل نص المصحف أو التحقق من سلامته.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            '$error',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () =>
                setState(() => _repositoryFuture = QuranRepository.load()),
            icon: const Icon(Icons.refresh),
            label: const Text('إعادة المحاولة'),
          ),
        ],
      ),
    ),
  );

  String _arabicNumber(int number) {
    const digits = '٠١٢٣٤٥٦٧٨٩';
    return number
        .toString()
        .split('')
        .map((digit) => digits[int.parse(digit)])
        .join();
  }
}

class QuranReaderScreen extends StatefulWidget {
  const QuranReaderScreen({
    required this.repository,
    required this.surah,
    required this.initialAyah,
    required this.bookmarks,
    required this.onToggleBookmark,
    required this.onSaveLastRead,
    super.key,
  });

  final QuranRepository repository;
  final QuranSurah surah;
  final int initialAyah;
  final Set<String> bookmarks;
  final Future<void> Function(QuranAyah ayah) onToggleBookmark;
  final Future<void> Function(QuranAyah ayah) onSaveLastRead;

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _ayahKeys = {};
  bool _didScrollToInitialAyah = false;
  late final Set<String> _bookmarks;

  @override
  void initState() {
    super.initState();
    _bookmarks = Set<String>.from(widget.bookmarks);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToInitialAyah() {
    if (_didScrollToInitialAyah) return;
    _didScrollToInitialAyah = true;
    if (widget.initialAyah == 1) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ayahContext = _ayahKeys[widget.initialAyah]?.currentContext;
      if (ayahContext != null) {
        Scrollable.ensureVisible(
          ayahContext,
          duration: const Duration(milliseconds: 450),
          alignment: 0.15,
        );
      }
    });
  }

  Future<void> _runAction(
    Future<void> Function(QuranAyah ayah) action,
    QuranAyah ayah,
    String successMessage,
  ) async {
    try {
      await action(ayah);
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

  Future<void> _toggleBookmark(QuranAyah ayah) async {
    await widget.onToggleBookmark(ayah);
    if (!mounted) return;
    setState(() {
      if (!_bookmarks.add(ayah.reference)) {
        _bookmarks.remove(ayah.reference);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark ? AppColors.nightInk : AppColors.paperInk;
    final cardColor = isDark ? AppColors.nightSurface : AppColors.paperSurface;
    final ayahs = widget.repository.ayahs[widget.surah.number]!;
    _scrollToInitialAyah();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppColors.nightNavy : AppColors.warmPaper,
        appBar: AppBar(
          backgroundColor: AppColors.navy,
          foregroundColor: AppColors.gold,
          elevation: 0,
          centerTitle: true,
          title: Text(
            widget.surah.name,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(34),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'السورة ${widget.surah.number} · ${widget.surah.verseCount} آية',
                style: TextStyle(
                  color: foreground.withValues(alpha: 0.65),
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
        body: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            for (final ayah in ayahs)
              KeyedSubtree(
                key: _ayahKeys.putIfAbsent(ayah.number, () => GlobalKey()),
                child: _buildAyahCard(ayah, cardColor, foreground, isDark),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                'المصدر: Tanzil Project · نص المصحف محفوظ دون تعديل',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: foreground.withValues(alpha: 0.58),
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAyahCard(
    QuranAyah ayah,
    Color cardColor,
    Color foreground,
    bool isDark,
  ) {
    final isBookmarked = _bookmarks.contains(ayah.reference);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 8),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            ayah.text,
            textAlign: TextAlign.justify,
            style: TextStyle(color: foreground, fontSize: 27, height: 2),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.navy.withValues(alpha: 0.55)
                      : AppColors.goldTint,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'آية ${ayah.number}',
                  style: TextStyle(
                    color: isDark ? AppColors.gold : AppColors.navy,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: isBookmarked ? 'إزالة العلامة' : 'حفظ الآية',
                visualDensity: VisualDensity.compact,
                onPressed: () => _runAction(
                  _toggleBookmark,
                  ayah,
                  isBookmarked ? 'أزيلت العلامة المحفوظة' : 'حُفظت الآية',
                ),
                icon: Icon(
                  isBookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: isDark ? AppColors.gold : AppColors.navy,
                ),
              ),
              IconButton(
                tooltip: 'حفظ موضع القراءة',
                visualDensity: VisualDensity.compact,
                onPressed: () => _runAction(
                  widget.onSaveLastRead,
                  ayah,
                  'تم حفظ موضع القراءة',
                ),
                icon: Icon(
                  Icons.my_location_rounded,
                  color: isDark ? AppColors.gold : AppColors.navy,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
