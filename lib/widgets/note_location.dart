import '../language.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show GeoPoint;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class NoteLocation extends StatelessWidget {
  const NoteLocation({super.key, required this.point, this.onRemove});

  final GeoPoint point;
  final VoidCallback? onRemove;
  static const _mapsKey = String.fromEnvironment('MAPS_API_KEY');

  static const _nightMap = '''
  [
    {"elementType":"geometry","stylers":[{"color":"#1c2b26"}]},
    {"elementType":"labels.text.fill","stylers":[{"color":"#dce7dc"}]},
    {"elementType":"labels.text.stroke","stylers":[{"color":"#16221e"}]},
    {"featureType":"road","elementType":"geometry","stylers":[{"color":"#43544e"}]},
    {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#716449"}]},
    {"featureType":"water","elementType":"geometry","stylers":[{"color":"#102638"}]},
    {"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#284b34"}]}
  ]
  ''';

  Future<void> _openExternal(BuildContext context) async {
    final url = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${point.latitude},${point.longitude}',
    });
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // The device may have no browser or maps application.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('Não foi possível abrir o mapa.'))),
      );
    }
  }

  void _openMap(BuildContext context) {
    final target = LatLng(point.latitude, point.longitude);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (mapContext) => Scaffold(
          appBar: AppBar(title: Text(mapContext.tr('Localização da nota'))),
          body: GoogleMap(
            style: Theme.of(mapContext).brightness == Brightness.dark
                ? _nightMap
                : null,
            initialCameraPosition: CameraPosition(target: target, zoom: 16),
            markers: {
              Marker(markerId: const MarkerId('note'), position: target),
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final embedded = !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        _mapsKey.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.place_outlined, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: SelectableText(
                '${point.latitude.toStringAsFixed(5)}, '
                '${point.longitude.toStringAsFixed(5)}',
              ),
            ),
            if (onRemove != null)
              IconButton(
                tooltip: context.tr('Remover localização'),
                onPressed: onRemove,
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        TextButton.icon(
          onPressed: () {
            if (embedded) {
              _openMap(context);
            } else {
              _openExternal(context);
            }
          },
          icon: const Icon(Icons.map_outlined),
          label: Text(embedded ? context.tr('Ver mapa') : context.tr('Abrir no Google Maps')),
        ),
      ],
    );
  }
}
