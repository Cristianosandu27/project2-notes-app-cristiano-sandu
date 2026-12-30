import '../language.dart';
import '../widgets/note_editor.dart';
import '../models/note_document.dart';
import 'package:audioplayers/audioplayers.dart';

import '../widgets/voice_note.dart';

import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart' show GeoPoint;

import '../widgets/note_location.dart';
import '../services/location_service.dart';

import 'package:image_picker/image_picker.dart';

import '../services/storage_service.dart';
import '../widgets/note_photos.dart';

import 'package:flutter/material.dart';
import '../widgets/quotes.dart';

import '../models/note.dart';
import '../services/note_store.dart';
import '../services/quote_service.dart';

class EditNoteScreen extends StatefulWidget {
  const EditNoteScreen({super.key, required this.store, this.note, this.initialQuote});

  final String? initialQuote;

  final NoteStore store;
  final Note? note;

  @override
  State<EditNoteScreen> createState() => _EditNoteScreenState();
}

class _EditNoteScreenState extends State<EditNoteScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.note?.title);
  late final _subject = TextEditingController(text: widget.note?.subject);
  late final _content = NoteDocument.open(widget.note);
  final _drafts = <Uint8List>[];
  late final _kept = List<String>.of(widget.note?.images ?? const []);
  Uint8List? _recording;
  late bool _keepAudio = widget.note?.audio != null;

  @override
  void initState() {
    super.initState();
    final language = context.getInheritedWidgetOfExactType<LanguageScope>()?.notifier;
    final quote = widget.initialQuote;
    if (widget.note == null && quote != null) {
      _title.text = language?.translate('Citação') ?? 'Citação';
      _subject.text = language?.translate('Citações') ?? 'Citações';
      _content.append(quote);
    }
  }

  Future<void> _record() async {
    FocusScope.of(context).unfocus();
    final bytes = await showDialog<Uint8List>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const VoiceRecorderDialog(),
    );
    if (!mounted || bytes == null) return;
    setState(() {
      _keepAudio = false;
      _recording = bytes;
    });
  }

  late GeoPoint? _location = widget.note?.location;
  bool _locating = false;

  Future<void> _locate() async {
    FocusScope.of(context).unfocus();
    setState(() => _locating = true);
    try {
      final point = await LocationService.current();
      if (mounted) setState(() => _location = point);
    } on LocationProblem catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr(error.message)),
          action: error.settings == null
              ? null
              : SnackBarAction(
                  label: context.tr('Definições'),
                  onPressed: () async {
                    try {
                      await error.settings!();
                    } catch (_) {
                      if (mounted) _showMessage('Abre as definições do Android.');
                    }
                  },
                ),
        ),
      );
    } catch (_) {
      if (mounted) _showMessage('Localização indisponível. Tenta novamente.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  bool _picking = false;
  double _progress = 0;
  int get _count => _kept.length + _drafts.length;
  bool get _canPick => !_saving && !_picking && !_locating && _count < StorageService.limit;

  Future<void> _pick(ImageSource source) async {
    if (!_canPick) return;
    FocusScope.of(context).unfocus();
    setState(() => _picking = true);
    try {
      final photos = await widget.store.storage.pick(
        source,
        StorageService.limit - _count,
      );
      if (mounted) setState(() => _drafts.addAll(photos));
    } on FormatException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) {
        _showMessage(
          'Não foi possível abrir a imagem. Verifica as permissões.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _remove(int index) {
    setState(() {
      if (index < _kept.length) {
        _kept.removeAt(index);
      } else {
        _drafts.removeAt(index - _kept.length);
      }
    });
  }

  bool _saving = false;
  bool _loadingQuote = false;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.tr(message))));
  }

  Future<void> _insertQuote({bool browse = false}) async {
    setState(() => _loadingQuote = true);
    try {
      final String? quote;
      if (browse) {
        quote = await chooseQuote(context, inserting: true);
      } else {
        final response = await QuoteService.shared.load(QuoteFeed.today);
        if (!mounted) return;
        if (response.notice case final String message) {
          _showMessage(message);
        }
        quote = response.items.firstOrNull;
      }
      if (!mounted || _saving || quote == null) return;
      final existing = _content.text;
      if (existing.contains(quote)) {
        _showMessage('Esta citação já está na nota.');
        return;
      }
      final suffix = existing.isEmpty ? quote : '\n\n$quote';
      if (existing.runes.length + suffix.runes.length > NoteDocument.limit) {
        _showMessage('A citação ultrapassaria o limite de 10 000 caracteres.');
        return;
      }
      _content.append(suffix);
    } catch (_) {
      if (mounted) {
        _showMessage('Não foi possível obter a citação. Tenta novamente.');
      }
    } finally {
      if (mounted) setState(() => _loadingQuote = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _subject.dispose();
    _content.controller.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? context.tr('Preenche este campo.') : null;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final problem = _content.validate();
    if (problem != null) {
      _showMessage(problem);
      return;
    }
    if (widget.note != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.tr('Guardar alterações?')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.tr('Cancelar')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.tr('Guardar')),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _progress = 0;
    });
    try {
      await widget.store.save(
        widget.note,
        _title.text.trim(),
        _content.text,
        _subject.text.trim(),
        _kept,
        _drafts,
        (value) {
          if (mounted) setState(() => _progress = value);
        },
        richText: _content.encode(),
        location: _location,
        keepAudio: _keepAudio,
        recording: _recording,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr('Nota guardada.'))));
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError ? context.tr(error.message) : context.tr('Falha ao guardar. Verifica a ligação e as permissões do Firebase.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.note == null ? context.tr('Nova nota') : context.tr('Editar nota')),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _title,
                    enabled: !_saving,
                    maxLength: 100,
                    decoration: InputDecoration(labelText: context.tr('Título')),
                    validator: _required,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _subject,
                    enabled: !_saving,
                    maxLength: 60,
                    decoration: InputDecoration(labelText: context.tr('Cadeira')),
                    validator: _required,
                  ),
                  const SizedBox(height: 8),
                  NoteEditor(document: _content, enabled: !_saving),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _saving || _loadingQuote ? null : () => _insertQuote(),
                        icon: const Icon(Icons.format_quote),
                        label: Text(context.tr('Inserir citação do dia')),
                      ),
                      OutlinedButton.icon(
                        onPressed: _saving || _loadingQuote
                            ? null
                            : () => _insertQuote(browse: true),
                        icon: const Icon(Icons.search),
                        label: Text(context.tr('Pesquisar citações')),
                      ),
                      const QuoteSource(),
                    ],
                  ),
                  const Divider(height: 28),
                  Text(
                    '${context.tr('Fotografias')} · $_count/${StorageService.limit}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  if (_count > 0) ...[
                    NotePhotos(
                      storage: widget.store.storage,
                      noteId: widget.note?.id ?? '',
                      names: _kept,
                      drafts: _drafts,
                      onRemove: _saving || _picking ? null : _remove,
                    ),
                    const SizedBox(height: 12),
                  ],
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _canPick
                            ? () => _pick(ImageSource.camera)
                            : null,
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: Text(context.tr('Câmara')),
                      ),
                      OutlinedButton.icon(
                        onPressed: _canPick
                            ? () => _pick(ImageSource.gallery)
                            : null,
                        icon: const Icon(Icons.collections_outlined),
                        label: Text(context.tr('Galeria')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 24),
                  Text(
                    context.tr('Nota de voz'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (_keepAudio || _recording != null)
                    Wrap(
                      spacing: 10,
                      children: [
                        VoicePlayer(
                          key: ValueKey(_recording ?? widget.note?.audio),
                          source: () async {
                            final bytes = _recording;
                            if (bytes != null) {
                              return BytesSource(bytes, mimeType: 'audio/mp4');
                            }
                            final note = widget.note!;
                            return UrlSource(
                              await widget.store.storage.url(
                                note.id,
                                note.audio!,
                              ),
                            );
                          },
                        ),
                        IconButton(
                          tooltip: context.tr('Remover áudio'),
                          icon: const Icon(Icons.delete_outline),
                          onPressed: _saving
                              ? null
                              : () => setState(() {
                                  _keepAudio = false;
                                  _recording = null;
                                }),
                        ),
                      ],
                    )
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: _saving || _picking || _locating ? null : _record,
                        icon: const Icon(Icons.mic_none),
                        label: Text(context.tr('Gravar voz')),
                      ),
                    ),
                  const SizedBox(height: 12),
                  const Divider(height: 24),
                  Text(context.tr('Localização'), style: Theme.of(context).textTheme.titleMedium),
                  if (_location case final point?)
                    NoteLocation(
                      point: point,
                      onRemove: _saving || _locating
                          ? null
                          : () => setState(() => _location = null),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: _locating || _saving || _picking ? null : _locate,
                      icon: const Icon(Icons.my_location),
                      label: Text(_locating
                          ? context.tr('A obter localização…')
                          : _location == null
                              ? context.tr('Usar localização atual')
                              : context.tr('Atualizar localização')),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_saving && (_drafts.isNotEmpty || _recording != null)) ...[
                    Text(
                      _progress < 1
                          ? '${context.tr('A enviar')} · ${(_progress * 100).round()}%'
                          : context.tr('A guardar a nota…'),
                    ),
                    LinearProgressIndicator(
                      value: _progress < 1 ? _progress : null,
                    ),
                  ] else if (_loadingQuote || _saving || _picking)
                    const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _saving || _picking || _loadingQuote || _locating
                        ? null
                        : _save,
                    child: Text(context.tr('Guardar')),
                  ),
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: Text(context.tr('Cancelar')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
