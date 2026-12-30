import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show GeoPoint;
import 'package:geolocator/geolocator.dart';

class LocationProblem implements Exception {
  const LocationProblem(this.message, [this.settings]);

  final String message;
  final Future<bool> Function()? settings;
}

class LocationService {
  static Future<GeoPoint> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationProblem(
        'Ativa a localização do dispositivo.',
        Geolocator.openLocationSettings,
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationProblem(
        'Autoriza a localização nas definições da aplicação.',
        Geolocator.openAppSettings,
      );
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw const LocationProblem('Acesso à localização recusado.');
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return GeoPoint(position.latitude, position.longitude);
    } on TimeoutException {
      throw const LocationProblem('Sem sinal de GPS. Tenta novamente.');
    }
  }
}
