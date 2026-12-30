import '../language.dart';
import '../providers/app_lock.dart';
import '../widgets/quotes.dart';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart';

import '../models/note.dart';
import '../services/note_search.dart';
import '../providers/data_provider.dart';
import '../providers/settings_provider.dart';
import 'profile_screen.dart';
import 'edit_note_screen.dart';
import 'note_detail_screen.dart';

class NotesScreen extends StatelessWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final data = context.watch<DataProvider>();
    final store = data.store;
    final lock = context.watch<AppLock?>();

    Future<void> openDetail(String id) async {
      final navigator = Navigator.of(context);
      if (lock != null) {
        if (lock.busy || lock.locked) return;
        final accepted = await lock.openNote(id);
        if (!context.mounted || ModalRoute.of(context)?.isCurrent != true ||
            lock.locked) {
          lock.closeNote(id);
          return;
        }
        if (!accepted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.tr(lock.message ?? 'Nota bloqueada.'))),
          );
          return;
        }
      }
      final detail = NoteDetailScreen(id: id, notes: store.watch(), store: store);
      final route = MaterialPageRoute<void>(
        builder: (_) => detail,
      );
      try {
        await navigator.push(route);
        await route.completed;
      } finally {
        lock?.closeNote(id);
      }
    }

    void open(Widget screen) {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));
    }

    void quickNote(String quote) {
      open(EditNoteScreen(store: store, initialQuote: quote));
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Text(
          context.tr('Notas por Cadeira'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'serif',
            fontSize: 28,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          IconButton(
            tooltip: context.tr('Pesquisar citações'),
            icon: const Icon(Icons.format_quote),
            onPressed: () async {
              final quote = await chooseQuote(context, inserting: false);
              if (context.mounted && quote != null) quickNote(quote);
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.outlined(
              tooltip: context.tr('Perfil'),
              onPressed: () => open(const ProfileScreen()),
              icon: const Icon(Icons.person_outline, size: 20),
              style: IconButton.styleFrom(side: BorderSide(color: colors.outlineVariant)),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Divider(height: 1),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: () => open(EditNoteScreen(store: store)),
        icon: const Icon(Icons.add),
        label: Text(context.tr('Nova nota')),
      ),
      body: StreamBuilder<List<Note>>(
        stream: data.notes,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(context.tr('Não foi possível carregar as notas.')),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final notes = <Note>[];
          final hidden = <Note>[];
          for (final note in snapshot.data!) {
            if (lock?.protects(note.id) ?? false) {
              hidden.add(note);
            } else {
              notes.add(note);
            }
          }
          if (lock != null) {
            hidden.sort((a, b) => lock.number(a.id).compareTo(lock.number(b.id)));
          }
          final subjects = notes.map((note) => note.subject).toSet().toList()
            ..sort();
          final activeSubject = subjects.contains(data.subject)
              ? data.subject
              : null;
          final visible = data.filter(notes, activeSubject);
          final showHidden = activeSubject == null && data.query.trim().isEmpty;
          final count = visible.length + (showHidden ? hidden.length : 0);

          return SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    children: [
                      _SearchBar(
                        key: ValueKey(hidden.length),
                        hidden: hidden,
                        data: data,
                        notes: notes.where((note) =>
                            activeSubject == null || note.subject == activeSubject),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _filterChip(colors, context.tr('Todas'), activeSubject == null, () {
                                data.select(null);
                              }),
                              for (final subject in subjects)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: _filterChip(
                                    colors,
                                    subject,
                                    activeSubject == subject,
                                    () => data.select(
                                      activeSubject == subject ? null : subject,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView.builder(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.only(bottom: 88),
                          itemCount: count == 0 ? 2 : count + 1,
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return DailyQuote(onCreate: quickNote);
                            }
                            if (count == 0) {
                              return Text(
                                snapshot.data!.isEmpty
                                    ? context.tr('Ainda não tens notas. Cria a primeira.')
                                    : context.tr('Nenhuma nota corresponde à pesquisa.'),
                                textAlign: TextAlign.center,
                              );
                            }
                            if (index > visible.length) {
                              final id = hidden[index - visible.length - 1].id;
                              return Card(
                                child: ListTile(
                                  leading: const Icon(Icons.lock_outline),
                                  title: Text('${context.tr('Nota bloqueada')} ${lock!.number(id)}'),
                                  trailing: const Icon(Icons.fingerprint),
                                  onTap: () => openDetail(id),
                                ),
                              );
                            }
                            final note = visible[index - 1];
                            return _NoteCard(
                              note: note,
                              onTap: () => openDetail(note.id),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filterChip(ColorScheme colors, String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: colors.primary,
      backgroundColor: colors.surface,
      side: BorderSide(color: selected ? colors.primary : colors.outline),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(color: selected ? colors.onPrimary : colors.onSurface),
      onSelected: (_) => onTap(),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.note, required this.onTap});

  final Note note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: colors.secondary, width: 4),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(
                      note.subject,
                      style: TextStyle(
                        color: colors.onSecondaryContainer,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  note.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 23,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                    color: colors.onSurface,
                  ),
                ),
                if (context.watch<SettingsProvider>().preview) ...[
                  const SizedBox(height: 6),
                  Text(
                    note.content,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.onSurfaceVariant, height: 1.4),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends StatefulWidget {
  const _SearchBar({
    super.key,
    required this.data,
    required this.notes,
    required this.hidden,
  });

  final List<Note> hidden;

  final DataProvider data;
  final Iterable<Note> notes;

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  late final _controller = TextEditingController(text: widget.data.query);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _remember(String? value) async {
    final saved = await widget.data.history.save(value);
    if (mounted && !saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('Falha ao atualizar o histórico.'))),
      );
    }
  }

  Future<void> _showHistory() async {
    FocusScope.of(context).unfocus();
    List<String> recent;
    try {
      recent = await widget.data.history.read();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('Histórico indisponível.'))),
      );
      recent = [];
    }
    if (!mounted) return;
    // Hide previous searches matching protected notes, including their titles.
    recent = recent.where((query) =>
        findNotes(widget.hidden, query, null, NoteOrder.updated).isEmpty).toList();
    final options = suggestions(widget.notes, _controller.text);
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(context.tr('Pesquisas recentes')),
              trailing: recent.isEmpty
                  ? null
                  : TextButton(
                      onPressed: () => Navigator.pop(sheet, ''),
                      child: Text(context.tr('Limpar')),
                    ),
            ),
            if (recent.isEmpty)
              ListTile(title: Text(context.tr('Ainda sem pesquisas guardadas.'))),
            for (final item in recent)
              ListTile(
                leading: const Icon(Icons.history),
                title: Text(item, maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.pop(sheet, item),
              ),
            if (options.isNotEmpty) ...[
              const Divider(),
              ListTile(title: Text(context.tr('Sugestões'))),
              for (final option in options)
                ListTile(
                  leading: const Icon(Icons.search),
                  title: Text(option, maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: () => Navigator.pop(sheet, option),
                ),
            ],
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice.isEmpty) {
      await _remember(null);
      return;
    }
    _controller.value = TextEditingValue(
      text: choice,
      selection: TextSelection.collapsed(offset: choice.length),
    );
    widget.data.search(choice);
    await _remember(choice);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            onChanged: data.search,
            onSubmitted: _remember,
            decoration: InputDecoration(
              labelText: context.tr('Pesquisar notas'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: data.query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: context.tr('Limpar pesquisa'),
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _controller.clear();
                        data.search('');
                      },
                    ),
            ),
          ),
        ),
        IconButton(
          tooltip: context.tr('Histórico e sugestões'),
          icon: const Icon(Icons.history),
          onPressed: _showHistory,
        ),
        PopupMenuButton<NoteOrder>(
          tooltip: context.tr('Ordenar notas'),
          icon: const Icon(Icons.sort),
          initialValue: data.order,
          onSelected: data.sortBy,
          itemBuilder: (_) => [
            for (final order in NoteOrder.values)
              CheckedPopupMenuItem<NoteOrder>(
                value: order,
                checked: data.order == order,
                child: Text(context.tr(order.label)),
              ),
          ],
        ),
      ],
    );
  }
}
