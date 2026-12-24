/// Speaking-practice voice recording + playback of the learner's own
/// voice, behind testable abstractions.
///
/// Feasibility (checked 2026-12-24): `record` 6.2.1 is already proven in
/// the sibling Mm Speech app and resolves offline from the pub cache, and
/// `audioplayers` 6.7.1 plays the recorded file back. Recordings stay in
/// the app documents folder; the microphone permission is requested only
/// when the learner taps Record in speaking practice. There is no AI
/// scoring — playback is for honest self-check against the rubric.
library;

import "package:audioplayers/audioplayers.dart";
import "package:flutter/foundation.dart";
import "package:record/record.dart";

abstract class VoiceRecorder {
  /// True if mic permission is granted; requests it when [request].
  Future<bool> hasPermission({bool request = true});

  /// Start recording to [path] (local file, .m4a).
  Future<void> start(String path);

  /// Stop and return the recorded file path (null if nothing recorded).
  Future<String?> stop();

  Future<void> cancel();
  bool get isRecording;
}

class RecordVoiceRecorder implements VoiceRecorder {
  // Lazy: constructing AudioRecorder immediately calls the platform
  // channel, which must not happen at app/test startup.
  AudioRecorder? _recorderInstance;
  AudioRecorder get _recorder => _recorderInstance ??= AudioRecorder();
  bool _recording = false;

  @override
  bool get isRecording => _recording;

  @override
  Future<bool> hasPermission({bool request = true}) =>
      _recorder.hasPermission(request: request);

  @override
  Future<void> start(String path) async {
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
        numChannels: 1,
      ),
      path: path,
    );
    _recording = true;
  }

  @override
  Future<String?> stop() async {
    final path = await _recorder.stop();
    _recording = false;
    return path;
  }

  @override
  Future<void> cancel() async {
    try {
      await _recorder.cancel();
    } catch (_) {
      // Cancelling must never crash the study flow.
    }
    _recording = false;
  }
}

abstract class AudioFilePlayer {
  ValueListenable<bool> get playing;

  /// Play a local file; false if playback could not start.
  Future<bool> play(String path);
  Future<void> stop();
}

class AudioplayersFilePlayer implements AudioFilePlayer {
  // Lazy for the same reason as the recorder above.
  AudioPlayer? _playerInstance;
  AudioPlayer get _player => _playerInstance ??= AudioPlayer();
  final ValueNotifier<bool> _playing = ValueNotifier(false);
  bool _listening = false;

  @override
  ValueListenable<bool> get playing => _playing;

  void _ensureListener() {
    if (_listening) return;
    _listening = true;
    _player.onPlayerComplete.listen((_) => _playing.value = false);
  }

  @override
  Future<bool> play(String path) async {
    try {
      _ensureListener();
      await _player.stop();
      await _player.play(DeviceFileSource(path));
      _playing.value = true;
      return true;
    } catch (_) {
      _playing.value = false;
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {
      // Stopping must never crash the study flow.
    }
    _playing.value = false;
  }
}
