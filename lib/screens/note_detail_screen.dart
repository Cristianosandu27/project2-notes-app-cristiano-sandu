import '../language.dart';
import 'package:provider/provider.dart';

import '../providers/app_lock.dart';
import '../providers/data_provider.dart';
import '../widgets/note_editor.dart';
import 'package:audioplayers/audioplayers.dart';

import '../widgets/voice_note.dart';
import '../widgets/note_photos.dart';
import '../widgets/note_location.dart';

import 'package:flutter/material.dart';

import '../models/note.dart';
import '../services/note_store.dart';
import 'edit_note_screen.dart';

class NoteDetailScreen extends StatefulWidget {
  const NoteDetailScreen({
    super.key,
    required this.id,
    required this.notes,
    required this.store,
  });

  final String id;
  final Stream<List<Note>> notes;
  final NoteStore store;

  @override
  State<NoteDetailScreen> createState() => _NoteDetailScreenState();
}

class _NoteDetailScreenState extends State<NoteDetailScreen> {
  bool _deleting = false;
  bool _changing = false;

  Future<void> _toggle(AppLock lock) async {
    setState(() => _changing = true);
    final changed = await lock.toggleNote(widget.id);
    if (!mounted) return;
    setState(() => _changing = false);
    final protected = lock.protects(widget.id);
    if (changed && protected) {
      final data = context.read<DataProvider>();
      data.search('');
      data.select(null);
    }
    final result = protected
        ? context.tr('Nota protegida neste dispositivo. Volta à lista para a bloquear.')
        : context.tr('Proteção removida neste dispositivo.');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(changed ? result : context.tr(lock.message ?? 'Tenta novamente.'))),
    );
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Apagar esta nota?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr('Apagar')),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _deleting = true);
    try {
      await widget.store.delete(widget.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr('Nota apagada.'))));
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('Não foi possível apagar a nota.'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_deleting && !_changing,
    child: Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Detalhe da nota')),
        actions: [
          if (context.watch<AppLock?>() case final lock?)
            IconButton(
              tooltip: lock.protects(widget.id)
                  ? context.tr('Remover proteção neste dispositivo')
                  : context.tr('Proteger neste dispositivo'),
              onPressed: _deleting || _changing || lock.busy
                  ? null
                  : () => _toggle(lock),
              icon: Icon(lock.protects(widget.id)
                  ? Icons.lock
                  : Icons.lock_open),
            ),
        ],
      ),
      body: StreamBuilder<List<Note>>(
        stream: widget.notes,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(context.tr('Não foi possível carregar a nota.')),
            );
          }
          if (_changing || _deleting || !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final matches = snapshot.data!.where((note) => note.id == widget.id);
          if (matches.isEmpty) {
            return Center(
              child: Text(context.tr('Esta nota já não está disponível.')),
            );
          }
          final note = matches.first;
          final dates = MaterialLocalizations.of(context);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    note.title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  Text(
                    note.subject,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  if (note.createdAt case final created?)
                    Text(
                      '${context.tr('Criada em')} ${dates.formatShortDate(created.toLocal())}',
                    ),
                  if (note.updatedAt case final updated?)
                    Text(
                      '${context.tr('Alterada em')} ${dates.formatShortDate(updated.toLocal())}',
                    ),
                  const Divider(height: 32),
                  if (note.richText == null)
                    SelectableText(note.content)
                  else
                    NoteBody(
                      key: ValueKey((note.id, note.content, note.richText)),
                      note: note,
                    ),
                  if (note.location case final point?) ...[
                    const SizedBox(height: 16),
                    Text(context.tr('Localização'), style: Theme.of(context).textTheme.titleMedium),
                    NoteLocation(point: point),
                  ],
                  if (note.audio case final String audio) ...[
                    const SizedBox(height: 16),
                    Text(
                      context.tr('Nota de voz'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    VoicePlayer(
                      key: ValueKey(audio),
                      source: () async => UrlSource(
                        await widget.store.storage.url(note.id, audio),
                      ),
                    ),
                  ],
                  if (note.images.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    NotePhotos(
                      storage: widget.store.storage,
                      noteId: note.id,
                      names: note.images,
                    ),
                  ],
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 12,
                    children: [
                      FilledButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                EditNoteScreen(store: widget.store, note: note),
                          ),
                        ),
                        icon: const Icon(Icons.edit),
                        label: Text(context.tr('Editar')),
                      ),
                      OutlinedButton.icon(
                        onPressed: _delete,
                        icon: const Icon(Icons.delete_outline),
                        label: Text(context.tr('Apagar')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}
