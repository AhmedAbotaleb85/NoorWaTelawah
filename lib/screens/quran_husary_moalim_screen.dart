import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:azkaralyoum/services/azkar_audio_handler.dart';
import 'package:azkaralyoum/utils/app_colors.dart';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio/just_audio.dart' show PlayerState;
import 'package:path_provider/path_provider.dart';

class QuranMoalimSurah {
  const QuranMoalimSurah({
    required this.number,
    required this.name,
    required this.audioUrl,
  });

  final int number;
  final String name;
  final String audioUrl;

  factory QuranMoalimSurah.fromJson(Map<String, dynamic> json) {
    final number = json['number'];
    final name = json['name'];
    final audioUrl = json['audio_url'];
    if (number is! int ||
        name is! String ||
        name.isEmpty ||
        audioUrl is! String ||
        Uri.tryParse(audioUrl)?.hasAbsolutePath != true) {
      throw const FormatException('Invalid Quran Moalim surah data');
    }

    return QuranMoalimSurah(number: number, name: name, audioUrl: audioUrl);
  }
}

class QuranHusaryMoalimScreen extends StatefulWidget {
  const QuranHusaryMoalimScreen({
    this.assetPath = 'assets/data/quran_husary_moalim.json',
    this.screenTitle = 'المصحف المعلم',
    this.reciterLabel = 'الشيخ محمود خليل الحصري',
    this.audioDirectoryName = 'quran_moalim_audio',
    super.key,
  });

  final String assetPath;
  final String screenTitle;
  final String reciterLabel;
  final String audioDirectoryName;

  @override
  State<QuranHusaryMoalimScreen> createState() =>
      _QuranHusaryMoalimScreenState();
}

class _QuranHusaryMoalimScreenState extends State<QuranHusaryMoalimScreen> {
  static const _gold = AppColors.gold;

  String get _albumName => '${widget.screenTitle} - ${widget.reciterLabel}';

  List<QuranMoalimSurah> _surahs = [];
  QuranMoalimSurah? _selectedSurah;
  AzkarAudioHandler? _audioHandler;
  Future<AzkarAudioHandler>? _audioReadyFuture;
  StreamSubscription<MediaItem?>? _mediaItemSubscription;
  Object? _loadError;
  Object? _playbackError;
  final Set<String> _downloadedSurahs = {};
  final Map<String, double> _downloadProgress = {};
  final Map<String, Object> _downloadErrors = {};
  Object? _storageError;
  Future<Directory>? _audioDirectoryFuture;
  String _query = '';
  bool _isLoading = true;
  bool _isPreparing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSurahs());
  }

  @override
  void dispose() {
    _mediaItemSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadSurahs() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final response = await rootBundle.loadString(widget.assetPath);
      final decoded = jsonDecode(response);
      if (decoded is! List) {
        throw const FormatException('Quran Moalim data must be a JSON array');
      }
      final surahs = decoded
          .map((item) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException('Invalid Quran Moalim surah data');
            }
            return QuranMoalimSurah.fromJson(item);
          })
          .toList(growable: false);

      if (surahs.length != 114) {
        throw const FormatException(
          'Quran Moalim data must contain 114 surahs',
        );
      }
      if (!mounted) return;
      setState(() {
        _surahs = surahs;
        _isLoading = false;
      });
      unawaited(_refreshDownloadedSurahs(surahs));
      unawaited(_restorePlayback(surahs));
    } catch (error, stackTrace) {
      debugPrint('Could not load Quran Moalim surahs: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
    }
  }

  Future<Directory> _getAudioDirectory() {
    return _audioDirectoryFuture ??= _createAudioDirectory();
  }

  Future<Directory> _createAudioDirectory() async {
    final supportDirectory = await getApplicationSupportDirectory();
    final directory = Directory(
      '${supportDirectory.path}${Platform.pathSeparator}${widget.audioDirectoryName}',
    );
    await directory.create(recursive: true);
    return directory;
  }

  String _surahPath(Directory directory, QuranMoalimSurah surah) {
    final segment = Uri.parse(surah.audioUrl).pathSegments.last;
    final safeFileName = segment.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return '${directory.path}${Platform.pathSeparator}$safeFileName';
  }

  Future<void> _refreshDownloadedSurahs(List<QuranMoalimSurah> surahs) async {
    try {
      final directory = await _getAudioDirectory();
      for (final surah in surahs) {
        if (await File(_surahPath(directory, surah)).exists()) {
          _downloadedSurahs.add(surah.audioUrl);
        }
      }
      if (mounted) setState(() {});
    } on Exception catch (error) {
      if (mounted) setState(() => _storageError = error);
    }
  }

  Future<void> _downloadSurah(QuranMoalimSurah surah) async {
    if (_downloadProgress.containsKey(surah.audioUrl) ||
        _downloadedSurahs.contains(surah.audioUrl)) {
      return;
    }

    setState(() {
      _downloadProgress[surah.audioUrl] = 0;
      _downloadErrors.remove(surah.audioUrl);
      _storageError = null;
    });

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    File? partialFile;
    IOSink? sink;
    var downloadCompleted = false;

    try {
      final directory = await _getAudioDirectory();
      final destinationPath = _surahPath(directory, surah);
      partialFile = File('$destinationPath.part');

      final request = await client.getUrl(Uri.parse(surah.audioUrl));
      final response = await request.close().timeout(
        const Duration(minutes: 2),
      );
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Quran Moalim download failed with HTTP ${response.statusCode}',
          uri: Uri.parse(surah.audioUrl),
        );
      }

      sink = partialFile.openWrite();
      var receivedBytes = 0;
      await for (final chunk in response.timeout(const Duration(minutes: 2))) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (response.contentLength > 0 && mounted) {
          setState(() {
            _downloadProgress[surah.audioUrl] =
                (receivedBytes / response.contentLength).clamp(0, 1).toDouble();
          });
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      await partialFile.rename(destinationPath);
      downloadCompleted = true;

      if (mounted) {
        setState(() {
          _downloadProgress.remove(surah.audioUrl);
          _downloadedSurahs.add(surah.audioUrl);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تنزيل "${surah.name}" للاستماع دون إنترنت'),
          ),
        );
      }
    } on Exception catch (error) {
      debugPrint('Quran Moalim download failed for "${surah.name}": $error');
      if (mounted) {
        setState(() {
          _downloadProgress.remove(surah.audioUrl);
          _downloadErrors[surah.audioUrl] = error;
          if (error is FileSystemException) _storageError = error;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تعذر تنزيل السورة. تحقق من اتصال الإنترنت ومساحة التخزين ثم حاول مجددًا.',
            ),
          ),
        );
      }
    } finally {
      client.close(force: true);
      await sink?.close();
      if (!downloadCompleted && partialFile != null) {
        try {
          if (await partialFile.exists()) await partialFile.delete();
        } on FileSystemException catch (error) {
          debugPrint(
            'Could not remove incomplete Quran Moalim download: $error',
          );
        }
      }
    }
  }

  Future<AzkarAudioHandler> _ensureAudioReady() {
    return _audioReadyFuture ??= _setupAudio().catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      _audioReadyFuture = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  Future<AzkarAudioHandler> _setupAudio() async {
    final handler = await initializeAzkarAudioHandler();
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    await _setQuranQueue(handler);
    _listenToMediaItem(handler);
    return handler;
  }

  Future<void> _setQuranQueue(AzkarAudioHandler handler) async {
    await handler.setQueue(
      _surahs
          .map(
            (surah) => MediaItem(
              id: surah.audioUrl,
              title: surah.name,
              album: _albumName,
            ),
          )
          .toList(growable: false),
    );
  }

  void _listenToMediaItem(AzkarAudioHandler handler) {
    _audioHandler = handler;
    _mediaItemSubscription ??= handler.mediaItem.listen((item) {
      if (!mounted) return;
      final surahIndex = item == null
          ? -1
          : _surahs.indexWhere((surah) => surah.audioUrl == item.id);
      setState(() {
        _selectedSurah = surahIndex < 0 ? null : _surahs[surahIndex];
        if (surahIndex < 0) {
          _playbackError = null;
          _isPreparing = false;
        }
      });
    });
  }

  Future<void> _restorePlayback(List<QuranMoalimSurah> surahs) async {
    try {
      final handler = await initializeAzkarAudioHandler();
      final currentItem = handler.mediaItem.value;
      final surahIndex = currentItem == null
          ? -1
          : surahs.indexWhere((surah) => surah.audioUrl == currentItem.id);
      if (!mounted || surahIndex < 0) return;

      await _setQuranQueue(handler);
      if (!mounted) return;
      _audioReadyFuture = Future<AzkarAudioHandler>.value(handler);
      _listenToMediaItem(handler);
      setState(() => _selectedSurah = surahs[surahIndex]);
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not restore Quran Moalim playback: $error\n$stackTrace',
      );
    }
  }

  Future<void> _playSurah(QuranMoalimSurah surah) async {
    setState(() {
      _selectedSurah = surah;
      _playbackError = null;
      _isPreparing = true;
    });

    try {
      final handler = await _ensureAudioReady();
      final session = await AudioSession.instance;
      await session.setActive(true);

      String? localSourcePath;
      try {
        final directory = await _getAudioDirectory();
        final localFile = File(_surahPath(directory, surah));
        if (await localFile.exists()) localSourcePath = localFile.path;
      } on Exception catch (error) {
        debugPrint(
          'Could not check for a downloaded Quran Moalim surah: $error',
        );
      }

      final mediaItem = MediaItem(
        id: surah.audioUrl,
        title: surah.name,
        album: _albumName,
      );
      try {
        await handler.loadTrack(mediaItem, sourceId: localSourcePath);
      } on Exception catch (error) {
        if (localSourcePath == null) rethrow;
        debugPrint('Could not play the downloaded surah: $error');
        await handler.loadTrack(mediaItem);
      }
      if (!mounted) return;
      setState(() {
        _isPreparing = false;
      });
      unawaited(
        handler.player.play().catchError((Object error) {
          if (!mounted) return;
          setState(() => _playbackError = error);
        }),
      );
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not play Quran Moalim surah: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _isPreparing = false;
        _playbackError = error;
      });
    }
  }

  Future<void> _togglePlayback() async {
    final handler = _audioHandler;
    if (handler == null) {
      final surah = _selectedSurah;
      if (surah != null) await _playSurah(surah);
      return;
    }
    try {
      final session = await AudioSession.instance;
      await session.setActive(true);
      if (handler.player.playing) {
        await handler.pause();
      } else {
        await handler.play();
      }
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not control Quran Moalim playback: $error\n$stackTrace',
      );
      if (mounted) setState(() => _playbackError = error);
    }
  }

  Future<void> _skip(bool next) async {
    final handler = _audioHandler;
    if (handler == null) return;
    try {
      if (next) {
        await handler.skipToNext();
      } else {
        await handler.skipToPrevious();
      }
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not skip Quran Moalim surah: $error\n$stackTrace');
      if (mounted) setState(() => _playbackError = error);
    }
  }

  Future<void> _stopPlayback() async {
    try {
      await _audioHandler?.stop();
      final session = await AudioSession.instance;
      await session.setActive(false);
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not stop Quran Moalim playback: $error\n$stackTrace');
      if (mounted) setState(() => _playbackError = error);
      return;
    }
    if (!mounted) return;
    setState(() {
      _selectedSurah = null;
      _playbackError = null;
      _isPreparing = false;
    });
  }

  List<QuranMoalimSurah> get _visibleSurahs {
    final query = _query.trim();
    if (query.isEmpty) return _surahs;
    return _surahs
        .where(
          (surah) =>
              surah.name.contains(query) ||
              surah.number.toString() == query ||
              _arabicNumber(surah.number) == query,
        )
        .toList(growable: false);
  }

  String _arabicNumber(int number) {
    const digits = '٠١٢٣٤٥٦٧٨٩';
    return number
        .toString()
        .split('')
        .map((digit) => digits[int.parse(digit)])
        .join();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark ? AppColors.nightNavy : AppColors.warmPaper;
    final cardColor = isDark ? AppColors.nightSurface : AppColors.paperSurface;
    final textColor = isDark ? AppColors.nightInk : AppColors.paperInk;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: AppColors.navy,
          foregroundColor: AppColors.gold,
          elevation: 0,
          centerTitle: true,
          title: Text(
            widget.screenTitle,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        bottomNavigationBar: AdBannerBar(backgroundColor: background),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: _gold))
            : _loadError != null
            ? _buildLoadError()
            : Column(
                children: [
                  _buildHeader(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: TextField(
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        hintText: 'ابحث عن سورة',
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
                  Expanded(
                    child: _visibleSurahs.isEmpty
                        ? const Center(child: Text('لا توجد سورة بهذا الاسم'))
                        : ListView.separated(
                            padding: EdgeInsets.fromLTRB(
                              16,
                              2,
                              16,
                              _selectedSurah == null ? 16 : 200,
                            ),
                            itemCount:
                                _visibleSurahs.length +
                                (_storageError == null ? 0 : 1),
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              if (_storageError != null && index == 0) {
                                return const ListTile(
                                  leading: Icon(
                                    Icons.error_outline,
                                    color: Colors.red,
                                  ),
                                  title: Text(
                                    'تعذر الوصول إلى مساحة حفظ الملفات على الجهاز',
                                  ),
                                );
                              }
                              final surahIndex =
                                  index - (_storageError == null ? 0 : 1);
                              final surah = _visibleSurahs[surahIndex];
                              final isSelected = surah == _selectedSurah;
                              final isDownloading = _downloadProgress
                                  .containsKey(surah.audioUrl);
                              final isDownloaded = _downloadedSurahs.contains(
                                surah.audioUrl,
                              );
                              final downloadError =
                                  _downloadErrors[surah.audioUrl];
                              final subtitles = <Widget>[
                                if (isSelected) Text(widget.reciterLabel),
                                if (isDownloaded)
                                  const Text('تم التنزيل • متاح دون إنترنت'),
                                if (downloadError != null)
                                  const Text(
                                    'تعذر التنزيل، اضغط للمحاولة مجددًا',
                                    style: TextStyle(color: Colors.red),
                                  ),
                              ];
                              return Card(
                                color: cardColor,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: isSelected
                                        ? _gold
                                        : Theme.of(context).dividerColor
                                              .withValues(alpha: 0.25),
                                  ),
                                ),
                                child: ListTile(
                                  onTap: () => isSelected
                                      ? _togglePlayback()
                                      : _playSurah(surah),
                                  leading: CircleAvatar(
                                    backgroundColor: _gold.withValues(
                                      alpha: 0.1,
                                    ),
                                    foregroundColor: _gold,
                                    child: Text(_arabicNumber(surah.number)),
                                  ),
                                  title: Text(
                                    surah.name,
                                    style: TextStyle(
                                      color: textColor,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: subtitles.isEmpty
                                      ? null
                                      : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: subtitles,
                                        ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isDownloading)
                                        SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            value:
                                                _downloadProgress[surah
                                                        .audioUrl] ==
                                                    0
                                                ? null
                                                : _downloadProgress[surah
                                                      .audioUrl],
                                            strokeWidth: 3,
                                          ),
                                        )
                                      else
                                        IconButton(
                                          tooltip: isDownloaded
                                              ? 'تم التنزيل'
                                              : 'تنزيل للاستماع دون إنترنت',
                                          onPressed: isDownloaded
                                              ? null
                                              : () => _downloadSurah(surah),
                                          icon: Icon(
                                            isDownloaded
                                                ? Icons.download_done_rounded
                                                : Icons
                                                      .download_for_offline_outlined,
                                          ),
                                          color: _gold,
                                        ),
                                      Icon(
                                        isSelected
                                            ? Icons.graphic_eq_rounded
                                            : Icons.play_circle_outline_rounded,
                                        color: _gold,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  if (_selectedSurah != null)
                    _buildPlayer(cardColor, textColor),
                ],
              ),
      ),
    );
  }

  Widget _buildLoadError() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('تعذر تحميل قائمة سور ${widget.screenTitle}'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _loadSurahs,
            child: const Text('إعادة المحاولة'),
          ),
        ],
      ),
    ),
  );

  Widget _buildHeader() => Container(
    margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [AppColors.navy, AppColors.nightNavy],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Row(
      children: [
        const Icon(Icons.headphones_rounded, color: AppColors.gold, size: 30),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.screenTitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                widget.reciterLabel,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
        const Icon(Icons.graphic_eq_rounded, color: AppColors.gold),
      ],
    ),
  );

  Widget _buildPlayer(Color cardColor, Color textColor) {
    final handler = _audioHandler;
    final player = handler?.player;
    final selectedSurah = _selectedSurah!;
    return Material(
      color: cardColor,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_playbackError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'تعذر تشغيل ${selectedSurah.name}',
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              Row(
                children: [
                  const Icon(Icons.mic_rounded, color: AppColors.gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedSurah.name,
                          style: TextStyle(
                            color: textColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          widget.reciterLabel,
                          style: TextStyle(
                            color: textColor.withValues(alpha: 0.65),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'السورة السابقة',
                    onPressed: () => _skip(false),
                    icon: const Icon(Icons.skip_previous_rounded),
                  ),
                  if (_isPreparing)
                    const SizedBox(
                      width: 44,
                      height: 44,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    StreamBuilder<PlayerState>(
                      stream: player?.playerStateStream,
                      builder: (context, snapshot) {
                        final isPlaying = snapshot.data?.playing ?? false;
                        return IconButton.filled(
                          tooltip: isPlaying ? 'إيقاف مؤقت' : 'تشغيل',
                          onPressed: _togglePlayback,
                          icon: Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                        );
                      },
                    ),
                  IconButton(
                    tooltip: 'السورة التالية',
                    onPressed: () => _skip(true),
                    icon: const Icon(Icons.skip_next_rounded),
                  ),
                  IconButton(
                    tooltip: 'إيقاف وإغلاق المشغل',
                    onPressed: _stopPlayback,
                    icon: const Icon(Icons.stop_circle_outlined),
                    color: Colors.redAccent,
                  ),
                ],
              ),
              if (player != null)
                StreamBuilder<Duration>(
                  stream: player.positionStream,
                  builder: (context, positionSnapshot) {
                    final duration = player.duration ?? Duration.zero;
                    final position = positionSnapshot.data ?? Duration.zero;
                    final maximum = duration.inMilliseconds.toDouble();
                    final value = position.inMilliseconds
                        .toDouble()
                        .clamp(0, maximum)
                        .toDouble();
                    return Row(
                      children: [
                        Text(
                          _formatDuration(position),
                          style: TextStyle(
                            color: textColor.withValues(alpha: 0.65),
                            fontSize: 11,
                          ),
                        ),
                        Expanded(
                          child: Slider(
                            value: maximum == 0 ? 0.0 : value,
                            max: maximum == 0 ? 1 : maximum,
                            onChanged: maximum == 0
                                ? null
                                : (milliseconds) => player.seek(
                                    Duration(
                                      milliseconds: milliseconds.round(),
                                    ),
                                  ),
                          ),
                        ),
                        Text(
                          _formatDuration(duration),
                          style: TextStyle(
                            color: textColor.withValues(alpha: 0.65),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
