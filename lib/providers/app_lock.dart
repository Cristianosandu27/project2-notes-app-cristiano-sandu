import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DeviceLock {
  DeviceLock(String uid, {this._translate})
      : _key = 'biometricLock.$uid';

  final String Function(String)? _translate;
  final String _key;
  final _prefs = SharedPreferencesAsync();
  final _auth = LocalAuthentication();

  Future<List<String>> readNotes() async =>
      await _prefs.getStringList('$_key.notes') ?? [];

  Future<void> saveNotes(List<String> ids) =>
      _prefs.setStringList('$_key.notes', ids);

  Future<bool> read() async => await _prefs.getBool(_key) ?? false;
  Future<void> save(bool value) => _prefs.setBool(_key, value);
  Future<bool> enrolled() async =>
      (await _auth.getAvailableBiometrics()).isNotEmpty;

  Future<bool> verify({required bool activating}) {
    final reason = activating
        ? 'Confirma a tua identidade para ativar o bloqueio.'
        : 'Confirma a tua identidade para aceder às notas.';
    return _auth.authenticate(
      localizedReason: _translate?.call(reason) ?? reason,
      biometricOnly: activating,
    );
  }
}

class AppLock extends ChangeNotifier {
  AppLock(String uid, {DeviceLock? device}) : _device = device ?? DeviceLock(uid) {
    load();
  }

  final DeviceLock _device;
  bool loading = true;
  bool failed = false;
  bool enabled = false;
  bool locked = true;
  bool busy = false;
  String? message;
  bool _disposed = false;
  List<String> _ids = const [];
  String? _activeNote;

  bool protects(String id) => _ids.contains(id);
  int number(String id) => _ids.indexOf(id) + 1;

  int _backgroundCount = 0;

  void _update() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    loading = true;
    failed = false;
    message = null;
    _update();
    try {
      enabled = await _device.read();
      _ids = await _device.readNotes();
      locked = enabled;
    } catch (_) {
      failed = true;
      locked = true;
      message = 'Não foi possível ler a preferência de bloqueio.';
    } finally {
      loading = false;
      _update();
    }
  }

  void background() {
    _backgroundCount++;
    if ((enabled || _activeNote != null) && !locked) {
      locked = true;
      message = null;
      _update();
    }
  }

  void closeNote(String id) {
    if (_activeNote == id) _activeNote = null;
  }

  Future<bool> openNote(String id) => _checkNote(id, change: false);

  Future<bool> toggleNote(String id) => _checkNote(id, change: true);

  Future<bool> _checkNote(String id, {required bool change}) async {
    if (busy || loading || locked || _disposed) return false;
    final adding = !protects(id);
    if (!change && adding) return true;
    final start = _backgroundCount;
    busy = true;
    message = null;
    _update();
    try {
      if (adding && !await _device.enrolled()) {
        message = 'Regista uma impressão digital no Android.';
        return false;
      }
      if (_disposed || start != _backgroundCount) return false;
      final accepted = await _device.verify(activating: adding);
      if (_disposed || start != _backgroundCount) return false;
      if (!accepted) {
        message = 'Autenticação cancelada.';
        return false;
      }
      if (change) {
        final next = List.of(_ids);
        if (adding) {
          next.add(id);
        } else {
          next.remove(id);
        }
        await _device.saveNotes(next);
        _ids = next;
        if (adding && start != _backgroundCount) locked = true;
      }
      _activeNote = protects(id) ? id : null;
      return !_disposed;
    } catch (_) {
      message = 'Não foi possível confirmar o acesso à nota. Tenta novamente.';
      return false;
    } finally {
      busy = false;
      _update();
    }
  }

  // A null target requests an unlock without changing the saved preference.
  Future<void> verify({bool? target}) async {
    if (busy || loading || failed || _disposed) return;
    if (target != null && locked) return;
    final start = _backgroundCount;
    busy = true;
    message = null;
    _update();
    try {
      if (target == true && !await _device.enrolled()) {
        message = 'Regista uma impressão digital nas definições do Android.';
        return;
      }
      if (_disposed || start != _backgroundCount) return;
      final accepted = await _device.verify(activating: target == true);
      if (_disposed || start != _backgroundCount) return;
      if (!accepted) {
        message = 'Autenticação cancelada. Tenta novamente.';
        return;
      }
      if (target != null) {
        await _device.save(target);
        enabled = target;
      }
      locked = enabled && start != _backgroundCount;
    } on LocalAuthException catch (error) {
      message = switch (error.code) {
        LocalAuthExceptionCode.noBiometricHardware =>
          'Este dispositivo não tem sensor biométrico disponível.',
        LocalAuthExceptionCode.biometricLockout =>
          'Biometria bloqueada. Desbloqueia o dispositivo e tenta novamente.',
        _ => 'Autenticação interrompida. Tenta novamente.',
      };
    } catch (_) {
      message = 'Não foi possível concluir a operação. Tenta novamente.';
    } finally {
      busy = false;
      _update();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
