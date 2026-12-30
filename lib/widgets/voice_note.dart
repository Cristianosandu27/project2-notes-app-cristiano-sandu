import '../language.dart';
import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

String _duration(Duration value) {
  final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '${value.inMinutes}:$seconds';
}

class VoiceRecorderDialog extends StatefulWidget {
  const VoiceRecorderDialog({super.key});

  @override
  State<VoiceRecorderDialog> createState() => _VoiceRecorderDialogState();
}

class _VoiceRecorderDialogState extends State<VoiceRecorderDialog> {
  final _recorder = AudioRecorder();
  final _clock = Stopwatch();
  Timer? _timer;
  Stream<double>? _levels;
  File? _file;
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      if (!await _recorder.hasPermission()) {
        _fail('Autoriza o acesso ao microfone nas definições da aplicação.');
        return;
      }
      final temp = await getTemporaryDirectory();
      if (!mounted) return;
      _file = File(
        '${temp.path}/voz-${DateTime.now().microsecondsSinceEpoch}.m4a',
      );
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 96000,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: _file!.path,
      );
      if (!mounted) return;
      _levels = _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 150))
          .map((sample) => sample.current);
      _clock.start();
      setState(() => _busy = false);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_clock.elapsed >= const Duration(minutes: 5)) {
          _finish();
        } else {
          setState(() {});
        }
      });
    } catch (_) {
      _fail('Não foi possível iniciar o microfone.');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  Future<void> _finish() async {
    if (_busy) return;
    _timer?.cancel();
    _clock.stop();
    setState(() => _busy = true);
    try {
      final path = await _recorder.stop();
      if (path == null) throw StateError('Gravação interrompida');
      final bytes = await File(path).readAsBytes();
      if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
        _fail('O áudio está vazio ou ultrapassa os 10 MB.');
        return;
      }
      if (mounted) Navigator.pop(context, bytes);
    } catch (_) {
      _fail('Não foi possível concluir a gravação. Tenta novamente.');
    }
  }

  Future<void> _release() async {
    try {
      if (await _recorder.isRecording()) await _recorder.cancel();
    } finally {
      await _recorder.dispose();
      final file = _file;
      if (file != null && await file.exists()) await file.delete();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(
      _release().catchError((Object _) {
        debugPrint('Erro ao libertar o gravador.');
      }),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(context.tr('Nota de voz')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null)
            Text(context.tr(_error!))
          else if (_busy)
            Text(context.tr('A processar…'))
          else ...[
            Text('${context.tr('A gravar')} · ${_duration(_clock.elapsed)} / 5:00'),
            const SizedBox(height: 16),
            StreamBuilder<double>(
              stream: _levels,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text(context.tr('Medição indisponível.'));
                }
                final db = snapshot.data;
                final level = db == null || !db.isFinite
                    ? 0.0
                    : ((db + 60) / 60).clamp(0.0, 1.0).toDouble();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 260,
                      height: 8,
                      child: LinearProgressIndicator(value: level),
                    ),
                    const SizedBox(height: 8),
                    Text(context.tr('Nível do microfone')),
                  ],
                );
              },
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(context.tr('Cancelar')),
        ),
        if (_error == null)
          FilledButton.icon(
            onPressed: _busy ? null : _finish,
            icon: const Icon(Icons.stop),
            label: Text(context.tr('Parar e anexar')),
          ),
      ],
    ),
  );
}

class VoicePlayer extends StatefulWidget {
  const VoicePlayer({super.key, required this.source});
  final Future<Source> Function() source;

  @override
  State<VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<VoicePlayer> {
  final _player = AudioPlayer();
  Future<File>? _preview;

  // Keep the extension so the Android decoder can identify the AAC container.
  Future<File> _writePreview(BytesSource source) async {
    final temp = await getTemporaryDirectory();
    final directory = await temp.createTemp('voice-');
    try {
      return await File('${directory.path}/preview.m4a')
          .writeAsBytes(source.bytes, flush: true);
    } catch (_) {
      await directory.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> _play() async {
    final source = await widget.source();
    if (!mounted) return;
    if (source is BytesSource && source.mimeType == 'audio/mp4') {
      final File file;
      try {
        file = await (_preview ??= _writePreview(source));
      } catch (_) {
        _preview = null;
        rethrow;
      }
      if (!mounted) return;
      await _player.play(DeviceFileSource(file.path));
    } else {
      await _player.play(source);
    }
  }

  Future<void> _releasePlayer() async {
    try {
      await _player.dispose();
    } finally {
      final file = await _preview;
      if (file != null && await file.parent.exists()) {
        await file.parent.delete(recursive: true);
      }
    }
  }

  bool _busy = false;

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      switch (_player.state) {
        case PlayerState.playing:
          await _player.pause();
        case PlayerState.paused:
          await _player.resume();
        default:
          await _play();
      }
    } catch (error) {
      debugPrint('Voice playback: ${error.runtimeType}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('Não foi possível reproduzir o áudio.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    unawaited(_releasePlayer().catchError((Object error) {
      debugPrint('Voice player cleanup: ${error.runtimeType}');
    }));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<PlayerState>(
    stream: _player.onPlayerStateChanged,
    builder: (context, snapshot) {
      final playing = _player.state == PlayerState.playing;
      return OutlinedButton.icon(
        onPressed: _busy ? null : _toggle,
        icon: Icon(playing ? Icons.pause : Icons.play_arrow),
        label: StreamBuilder<Duration>(
          stream: _player.onPositionChanged,
          builder: (_, position) {
            final action = playing ? context.tr('Pausar') : context.tr('Ouvir');
            return Text(
              _busy
                  ? context.tr('A abrir…')
                  : '$action · ${_duration(position.data ?? Duration.zero)}',
            );
          },
        ),
      );
    },
  );
}
