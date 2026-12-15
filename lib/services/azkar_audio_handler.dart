import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

Future<AzkarAudioHandler>? _azkarAudioHandlerFuture;

Future<AzkarAudioHandler> initializeAzkarAudioHandler() async {
  final handlerFuture = _azkarAudioHandlerFuture ??=
      AudioService.init<AzkarAudioHandler>(
        builder: AzkarAudioHandler.new,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'azkar_alyoum_audio',
          androidNotificationChannelName: 'تشغيل الأذكار',
          androidNotificationChannelDescription: 'مشغل الأذكار في الخلفية',
          androidNotificationIcon: 'drawable/ic_notification',
          androidNotificationClickStartsActivity: true,
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
        ),
      );

  try {
    return await handlerFuture;
  } catch (_) {
    _azkarAudioHandlerFuture = null;
    rethrow;
  }
}

class AzkarAudioHandler extends BaseAudioHandler with SeekHandler {
  AzkarAudioHandler() {
    _player.playbackEventStream.map(_transformEvent).listen(playbackState.add);
  }

  final AudioPlayer _player = AudioPlayer();
  final List<MediaItem> _queueItems = [];
  final Map<String, String> _localSources = {};

  AudioPlayer get player => _player;

  Future<void> setQueue(List<MediaItem> items) async {
    _queueItems
      ..clear()
      ..addAll(items);
    queue.add(List<MediaItem>.unmodifiable(_queueItems));
  }

  Future<void> loadTrack(MediaItem item, {String? sourceId}) async {
    mediaItem.add(item);
    if (sourceId != null) {
      _localSources[item.id] = sourceId;
      await _player.setAudioSource(AudioSource.file(sourceId));
    } else {
      await _player.setAudioSource(AudioSource.uri(Uri.parse(item.id)));
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> stop() async {
    await _player.stop();
    mediaItem.add(null);
    await super.stop();
  }

  @override
  Future<void> skipToNext() async {
    final current = mediaItem.value;
    if (current == null || _queueItems.isEmpty) return;
    final index = _queueItems.indexWhere((item) => item.id == current.id);
    if (index < 0 || index >= _queueItems.length - 1) return;
    final next = _queueItems[index + 1];
    await loadTrack(next, sourceId: _localSources[next.id]);
    await play();
  }

  @override
  Future<void> skipToPrevious() async {
    final current = mediaItem.value;
    if (current == null || _queueItems.isEmpty) return;
    final index = _queueItems.indexWhere((item) => item.id == current.id);
    if (index <= 0) return;
    final previous = _queueItems[index - 1];
    await loadTrack(previous, sourceId: _localSources[previous.id]);
    await play();
  }

  PlaybackState _transformEvent(PlaybackEvent event) {
    return PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (_player.playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
        MediaAction.stop,
      },
      androidCompactActionIndices: const [0, 1, 3],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[_player.processingState]!,
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    );
  }
}
