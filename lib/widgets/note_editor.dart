import '../language.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;

import '../models/note.dart';
import '../models/note_document.dart';

class NoteEditor extends StatefulWidget {
  const NoteEditor({super.key, required this.document, required this.enabled});

  final NoteDocument document;
  final bool enabled;

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  final _focus = FocusNode();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.document.controller;
    final colors = Theme.of(context).colorScheme;
    return IgnorePointer(
      ignoring: !widget.enabled,
      child: ListenableBuilder(
        listenable: controller,
        child: quill.QuillEditor.basic(
          controller: controller,
          focusNode: _focus,
          scrollController: _scroll,
          config: quill.QuillEditorConfig(
            placeholder: context.tr('Escreve a tua nota…'),
            minHeight: 128,
            maxHeight: 280,
            padding: const EdgeInsets.symmetric(vertical: 10),
          ),
        ),
        builder: (context, editor) {
          final styles = controller.getSelectionStyle().attributes;
          final count = widget.document.text.runes.length;
          Widget button(String label, IconData icon, quill.Attribute attribute) {
            final selected = styles[attribute.key]?.value == attribute.value;
            return IconButton(
              tooltip: label,
              icon: Icon(icon, size: 21),
              isSelected: selected,
              style: IconButton.styleFrom(
                foregroundColor: selected ? colors.onPrimary : colors.primary,
                backgroundColor: selected ? colors.primary : Colors.transparent,
                minimumSize: const Size(40, 42),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () {
                _focus.requestFocus();
                controller.formatSelection(
                  selected ? quill.Attribute.clone(attribute, null) : attribute,
                );
              },
            );
          }

          return InputDecorator(
            decoration: InputDecoration(
              labelText: context.tr('Conteúdo'),
              floatingLabelBehavior: FloatingLabelBehavior.always,
              counterText: '$count/${NoteDocument.limit}',
              errorText: count > NoteDocument.limit
                  ? context.tr('Máximo de 10 000 caracteres.')
                  : null,
              contentPadding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFieldTapRegion(
                  child: Wrap(
                    children: [
                      button(context.tr('Negrito'), Icons.format_bold, quill.Attribute.bold),
                      button(context.tr('Itálico'), Icons.format_italic, quill.Attribute.italic),
                      button(context.tr('Sublinhado'), Icons.format_underlined, quill.Attribute.underline),
                      button(context.tr('Título'), Icons.looks_one_outlined, quill.Attribute.h1),
                      button(context.tr('Subtítulo'), Icons.looks_two_outlined, quill.Attribute.h2),
                      button(context.tr('Marcadores'), Icons.format_list_bulleted, quill.Attribute.ul),
                      button(context.tr('Lista numerada'), Icons.format_list_numbered, quill.Attribute.ol),
                    ],
                  ),
                ),
                const Divider(height: 8),
                editor!,
              ],
            ),
          );
        },
      ),
    );
  }
}

class NoteBody extends StatefulWidget {
  const NoteBody({super.key, required this.note});

  final Note note;

  @override
  State<NoteBody> createState() => _NoteBodyState();
}

class _NoteBodyState extends State<NoteBody> {
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final _document = NoteDocument.open(widget.note, readOnly: true);

  @override
  void dispose() {
    _document.controller.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return quill.QuillEditor.basic(
      controller: _document.controller,
      focusNode: _focus,
      scrollController: _scroll,
      config: const quill.QuillEditorConfig(
        scrollable: false,
        showCursor: false,
      ),
    );
  }
}
