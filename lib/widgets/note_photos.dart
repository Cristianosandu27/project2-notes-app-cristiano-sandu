import '../language.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/storage_service.dart';

class NotePhotos extends StatelessWidget {
  const NotePhotos({
    super.key,
    required this.storage,
    required this.noteId,
    required this.names,
    this.drafts = const [],
    this.onRemove,
  });
  final StorageService storage;
  final String noteId;
  final List<String> names;
  final List<Uint8List> drafts;
  final ValueChanged<int>? onRemove;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (int i = 0; i < names.length + drafts.length; i++)
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            children: [
              if (i < names.length)
                _RemotePhoto(
                  key: ValueKey(names[i]),
                  storage: storage,
                  noteId: noteId,
                  name: names[i],
                )
              else
                _preview(context, MemoryImage(drafts[i - names.length])),
              if (onRemove != null)
                Positioned(
                  right: 0,
                  top: 0,
                  child: IconButton.filled(
                    tooltip: context.tr('Remover imagem'),
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => onRemove!(i),
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}

class _RemotePhoto extends StatefulWidget {
  const _RemotePhoto({
    super.key,
    required this.storage,
    required this.noteId,
    required this.name,
  });
  final StorageService storage;
  final String noteId;
  final String name;
  @override
  State<_RemotePhoto> createState() => _RemotePhotoState();
}

class _RemotePhotoState extends State<_RemotePhoto> {
  late final _url = widget.storage.url(widget.noteId, widget.name);
  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _url,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return _preview(context, NetworkImage(snapshot.data!));
      }
      return SizedBox.square(
        dimension: 104,
        child: Center(
          child: snapshot.hasError
              ? Icon(
                  Icons.broken_image_outlined,
                  semanticLabel: context.tr('Imagem indisponível'),
                )
              : const CircularProgressIndicator(),
        ),
      );
    },
  );
}

Widget _preview(BuildContext context, ImageProvider photo) => InkWell(
  onTap: () => showDialog<void>(
    context: context,
    builder: (dialog) => Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(title: Text(dialog.tr('Fotografia'))),
        body: Center(
          child: InteractiveViewer(
            maxScale: 5,
            child: Image(
              image: photo,
              errorBuilder: (imageContext, _, _) => Text(imageContext.tr('Imagem indisponível.')),
            ),
          ),
        ),
      ),
    ),
  ),
  child: SizedBox.square(
    dimension: 104,
    child: Image(
      image: ResizeImage(photo, width: 320),
      fit: BoxFit.cover,
      semanticLabel: context.tr('Ampliar fotografia'),
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
    ),
  ),
);
