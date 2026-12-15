import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:azkaralyoum/services/azkar_audio_handler.dart';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';

class AudioTrack {
  const AudioTrack({required this.name, required this.url});

  final String name;
  final String url;

  factory AudioTrack.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final url = json['url'];
    if (name is! String || name.isEmpty || url is! String || url.isEmpty) {
      throw const FormatException('Invalid audio track data');
    }

    return AudioTrack(name: name, url: url);
  }
}

class AudioLibraryScreen extends StatefulWidget {
  const AudioLibraryScreen({super.key});

  @override
  State<AudioLibraryScreen> createState() => _AudioLibraryScreenState();
}

class _AudioLibraryScreenState extends State<AudioLibraryScreen> {
  static const _audioAssetPath = 'assets/data/athkar_audio.json';

  AzkarAudioHandler? _audioHandler;
  Future<AzkarAudioHandler>? _audioReadyFuture;
  AudioPlayer get _player => _audioHandler!.player;
  List<AudioTrack> _tracks = [];
  AudioTrack? _selectedTrack;
  Object? _loadError;
  Object? _audioSetupError;
  Object? _playbackError;
  bool _isLoading = true;
  final Set<String> _downloadedTracks = {};
  final Map<String, double> _downloadProgress = {};
  final Map<String, Object> _downloadErrors = {};
  Object? _storageError;
  Future<Directory>? _audioDirectoryFuture;
  StreamSubscription<MediaItem?>? _mediaItemSubscription;

  @override
  void initState() {
    super.initState();
    unawaited(_loadTracks());
    unawaited(_initializeAudioInBackground());
  }

  Future<void> _configureAudioSession(AzkarAudioHandler handler) async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    session.interruptionEventStream.listen((event) {
      if (event.begin) {
        unawaited(handler.player.pause());
      }
    });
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
    await _configureAudioSession(handler);
    _audioHandler = handler;
    _mediaItemSubscription ??= handler.mediaItem.listen((item) {
      if (!mounted) return;
      if (item == null) {
        setState(() {
          _selectedTrack = null;
          _playbackError = null;
        });
        return;
      }
      final trackIndex = _tracks.indexWhere((track) => track.url == item.id);
      if (trackIndex >= 0) {
        setState(() => _selectedTrack = _tracks[trackIndex]);
      }
    });
    await _setAudioQueue(handler);
    if (mounted) setState(() => _audioSetupError = null);
    return handler;
  }

  Future<void> _initializeAudioInBackground() async {
    try {
      await _ensureAudioReady();
    } catch (error, stackTrace) {
      debugPrint('Could not initialize the audio player: $error\n$stackTrace');
      if (mounted) setState(() => _audioSetupError = error);
    }
  }

  Future<void> _setAudioQueue(AzkarAudioHandler handler) async {
    if (_tracks.isEmpty) return;
    await handler.setQueue(
      _tracks
          .map(
            (track) => MediaItem(
              id: track.url,
              title: track.name,
              album: 'أذكار اليوم',
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  void dispose() {
    _mediaItemSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadTracks() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final response = await rootBundle.loadString(_audioAssetPath);
      final decoded = jsonDecode(response);
      if (decoded is! List) {
        throw const FormatException('Audio list must be a JSON array');
      }

      final tracks = decoded
          .map((item) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException('Invalid audio track data');
            }
            return AudioTrack.fromJson(item);
          })
          .toList(growable: false);

      unawaited(_refreshDownloadedTracks(tracks));
      if (!mounted) return;
      setState(() {
        _tracks = tracks;
        _isLoading = false;
      });
      final handler = _audioHandler;
      if (handler != null) {
        try {
          await _setAudioQueue(handler);
        } catch (error, stackTrace) {
          debugPrint(
            'Could not update the audio queue artwork: $error\n$stackTrace',
          );
          if (mounted) setState(() => _audioSetupError = error);
        }
      }
    } catch (error, stackTrace) {
      debugPrint('Could not load the audio track list: $error\n$stackTrace');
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
      '${supportDirectory.path}${Platform.pathSeparator}athkar_audio',
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<void> _refreshDownloadedTracks(List<AudioTrack> tracks) async {
    try {
      final directory = await _getAudioDirectory();
      for (final track in tracks) {
        if (await File(_trackPath(directory, track)).exists()) {
          _downloadedTracks.add(track.url);
        }
      }
      if (mounted) setState(() {});
    } on Exception catch (error) {
      if (mounted) setState(() => _storageError = error);
    }
  }

  String _trackPath(Directory directory, AudioTrack track) {
    final segment = Uri.parse(track.url).pathSegments.last;
    final safeFileName = segment.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return '${directory.path}${Platform.pathSeparator}$safeFileName';
  }

  Future<void> _downloadTrack(AudioTrack track) async {
    if (_downloadProgress.containsKey(track.url) ||
        _downloadedTracks.contains(track.url)) {
      return;
    }

    setState(() {
      _downloadProgress[track.url] = 0;
      _downloadErrors.remove(track.url);
      _storageError = null;
    });

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    File? partialFile;
    IOSink? sink;
    var downloadCompleted = false;

    try {
      final directory = await _getAudioDirectory();
      final destinationPath = _trackPath(directory, track);
      partialFile = File('$destinationPath.part');

      final request = await client.getUrl(Uri.parse(track.url));
      final response = await request.close().timeout(
        const Duration(minutes: 2),
      );
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Audio download failed with HTTP ${response.statusCode}',
          uri: Uri.parse(track.url),
        );
      }

      sink = partialFile.openWrite();
      var receivedBytes = 0;
      await for (final chunk in response.timeout(const Duration(minutes: 2))) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (response.contentLength > 0 && mounted) {
          setState(() {
            _downloadProgress[track.url] =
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
          _downloadProgress.remove(track.url);
          _downloadedTracks.add(track.url);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تنزيل "${track.name}" للاستماع دون إنترنت'),
          ),
        );
      }
    } on Exception catch (error) {
      debugPrint('Audio download failed for "${track.name}": $error');
      if (mounted) {
        setState(() {
          _downloadProgress.remove(track.url);
          _downloadErrors[track.url] = error;
          if (error is FileSystemException) _storageError = error;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تعذر تنزيل الملف. تحقق من اتصال الإنترنت ومساحة التخزين ثم حاول مجددًا.',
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
          debugPrint('Could not remove incomplete audio download: $error');
        }
      }
    }
  }

  Future<void> _playTrack(AudioTrack track) async {
    late final AzkarAudioHandler handler;
    try {
      handler = await _ensureAudioReady();
    } catch (error, stackTrace) {
      debugPrint('Could not initialize audio playback: $error\n$stackTrace');
      if (mounted) setState(() => _audioSetupError = error);
      return;
    }

    if (!mounted) return;
    setState(() {
      _selectedTrack = track;
      _playbackError = null;
    });

    try {
      final session = await AudioSession.instance;
      await session.setActive(true);
      String? localSourcePath;
      try {
        final directory = await _getAudioDirectory();
        final localFile = File(_trackPath(directory, track));
        if (await localFile.exists()) {
          localSourcePath = localFile.path;
        }
      } on Exception catch (error) {
        debugPrint('Could not check for a downloaded audio file: $error');
      }

      final mediaItem = MediaItem(
        id: track.url,
        title: track.name,
        album: 'أذكار اليوم',
      );

      try {
        await handler.loadTrack(mediaItem, sourceId: localSourcePath);
      } on Exception catch (error) {
        if (localSourcePath == null) rethrow;
        debugPrint('Could not play the downloaded audio file: $error');
        await handler.loadTrack(mediaItem);
      }
      if (!mounted) return;
      unawaited(
        _player.play().catchError((Object error) {
          if (!mounted) return;
          setState(() => _playbackError = error);
        }),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _playbackError = error);
    }
  }

  Future<void> _playSelectedTrack() async {
    if (_selectedTrack == null) return;

    try {
      final session = await AudioSession.instance;
      await session.setActive(true);
      if (_player.playing) {
        await _player.pause();
      } else {
        await _player.play();
      }
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _playbackError = error);
    }
  }

  Future<void> _handleTrackTap(AudioTrack track) async {
    if (track == _selectedTrack && _audioHandler != null) {
      await _playSelectedTrack();
    } else {
      await _playTrack(track);
    }
  }

  Future<void> _seek(Duration position) async {
    try {
      await _player.seek(position);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _playbackError = error);
    }
  }

  Future<void> _stopPlayback() async {
    try {
      await _audioHandler?.stop();
      final session = await AudioSession.instance;
      await session.setActive(false);
    } on Exception catch (error) {
      debugPrint('Failed to stop audio playback: $error');
    }
    if (!mounted) return;
    setState(() {
      _selectedTrack = null;
      _playbackError = null;
    });
  }

  String _formatDuration(Duration? duration) {
    if (duration == null) return '--:--';
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = duration.inHours;
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDarkMode
        ? const Color(0xFF111A18)
        : const Color(0xFFF6F7F2);
    final cardColor = isDarkMode ? const Color(0xFF1B2924) : Colors.white;
    final textColor = isDarkMode
        ? const Color(0xFFE5EEE8)
        : const Color(0xFF233B34);
    final accentColor = isDarkMode
        ? const Color(0xFF8DC9AD)
        : const Color(0xFF28745D);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          backgroundColor: backgroundColor,
          foregroundColor: textColor,
          leading: const SizedBox.shrink(),
          leadingWidth: 0,
          title: const Text(
            'الاستماع للأذكار',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
          elevation: 0,
          actions: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: BackButton(color: textColor),
            ),
          ],
        ),
        bottomNavigationBar: const AdBannerBar(),
        body: _buildBody(
          cardColor: cardColor,
          textColor: textColor,
          accentColor: accentColor,
        ),
      ),
    );
  }

  Widget _buildBody({
    required Color cardColor,
    required Color textColor,
    required Color accentColor,
  }) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('تعذر تحميل قائمة الأذكار الصوتية'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadTracks,
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        if (_audioSetupError != null)
          MaterialBanner(
            content: const Text('تعذر تهيئة مشغل الصوت'),
            actions: [
              TextButton(
                onPressed: _initializeAudioInBackground,
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            itemCount: _tracks.length + (_storageError == null ? 0 : 1),
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              if (_storageError != null && index == 0) {
                return const ListTile(
                  leading: Icon(Icons.error_outline, color: Colors.red),
                  title: Text('تعذر الوصول إلى مساحة حفظ الملفات على الجهاز'),
                );
              }
              final trackIndex = index - (_storageError == null ? 0 : 1);
              final track = _tracks[trackIndex];
              final isSelected = track == _selectedTrack;
              final isDownloading = _downloadProgress.containsKey(track.url);
              final isDownloaded = _downloadedTracks.contains(track.url);
              final downloadError = _downloadErrors[track.url];

              return Card(
                color: cardColor,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isSelected
                        ? accentColor
                        : Theme.of(context).dividerColor.withValues(alpha: 0.3),
                  ),
                ),
                child: ListTile(
                  leading: Icon(
                    isSelected ? Icons.graphic_eq_rounded : Icons.music_note,
                    color: accentColor,
                  ),
                  title: Text(
                    track.name,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                  subtitle: downloadError == null
                      ? (isDownloaded
                            ? const Text('تم التنزيل • متاح دون إنترنت')
                            : null)
                      : const Text(
                          'تعذر التنزيل، اضغط للمحاولة مجددًا',
                          style: TextStyle(color: Colors.red),
                        ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isDownloading)
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            value: _downloadProgress[track.url] == 0
                                ? null
                                : _downloadProgress[track.url],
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
                              : () => _downloadTrack(track),
                          icon: Icon(
                            isDownloaded
                                ? Icons.download_done_rounded
                                : Icons.download_for_offline_outlined,
                          ),
                          color: accentColor,
                        ),
                      StreamBuilder<PlayerState>(
                        stream: isSelected
                            ? _audioHandler?.player.playerStateStream
                            : null,
                        initialData: isSelected && _audioHandler != null
                            ? _audioHandler!.player.playerState
                            : null,
                        builder: (context, snapshot) {
                          final isPlaying =
                              isSelected && (snapshot.data?.playing ?? false);
                          return Icon(
                            isPlaying ? Icons.pause_circle : Icons.play_circle,
                            color: accentColor,
                            size: 30,
                          );
                        },
                      ),
                    ],
                  ),
                  onTap: () => _handleTrackTap(track),
                ),
              );
            },
          ),
        ),
        if (_selectedTrack != null)
          _buildPlayer(
            cardColor: cardColor,
            textColor: textColor,
            accentColor: accentColor,
          ),
      ],
    );
  }

  Widget _buildPlayer({
    required Color cardColor,
    required Color textColor,
    required Color accentColor,
  }) {
    return StreamBuilder<PlayerState>(
      stream: _player.playerStateStream,
      builder: (context, snapshot) {
        final playerState = snapshot.data;
        final isPlaying = playerState?.playing ?? false;
        final isBuffering =
            playerState?.processingState == ProcessingState.loading ||
            playerState?.processingState == ProcessingState.buffering;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _selectedTrack!.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (_playbackError != null) ...[
                const SizedBox(height: 6),
                const Text(
                  'تعذر تشغيل الملف الصوتي. تحقق من اتصال الإنترنت وحاول مجددًا.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.red),
                ),
              ],
              StreamBuilder<Duration?>(
                stream: _player.durationStream,
                builder: (context, durationSnapshot) {
                  final duration = durationSnapshot.data;
                  return StreamBuilder<Duration>(
                    stream: _player.positionStream,
                    builder: (context, positionSnapshot) {
                      final position = positionSnapshot.data ?? Duration.zero;
                      final maxMilliseconds =
                          duration?.inMilliseconds.toDouble() ?? 0;
                      final positionMilliseconds = position.inMilliseconds
                          .toDouble()
                          .clamp(0, maxMilliseconds)
                          .toDouble();

                      return Column(
                        children: [
                          Slider(
                            min: 0,
                            max: maxMilliseconds > 0 ? maxMilliseconds : 1,
                            value: maxMilliseconds > 0
                                ? positionMilliseconds
                                : 0,
                            activeColor: accentColor,
                            onChanged: maxMilliseconds > 0
                                ? (value) => _seek(
                                    Duration(milliseconds: value.round()),
                                  )
                                : null,
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _formatDuration(position),
                                style: TextStyle(color: textColor),
                              ),
                              Text(
                                _formatDuration(duration),
                                style: TextStyle(color: textColor),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'المقطع السابق',
                    onPressed: _selectedTrack == _tracks.first
                        ? null
                        : () => _playTrack(
                            _tracks[_tracks.indexOf(_selectedTrack!) - 1],
                          ),
                    icon: const Icon(Icons.skip_previous_rounded),
                    color: accentColor,
                    iconSize: 32,
                  ),
                  const SizedBox(width: 20),
                  IconButton.filled(
                    tooltip: isPlaying ? 'إيقاف مؤقت' : 'تشغيل',
                    onPressed: isBuffering ? null : _playSelectedTrack,
                    icon: isBuffering
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                    style: IconButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 20),
                  IconButton(
                    tooltip: 'المقطع التالي',
                    onPressed: _selectedTrack == _tracks.last
                        ? null
                        : () => _playTrack(
                            _tracks[_tracks.indexOf(_selectedTrack!) + 1],
                          ),
                    icon: const Icon(Icons.skip_next_rounded),
                    color: accentColor,
                    iconSize: 32,
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    tooltip: 'إيقاف وإغلاق المشغل',
                    onPressed: _stopPlayback,
                    icon: const Icon(Icons.stop_circle_outlined),
                    color: Colors.redAccent,
                    iconSize: 30,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
