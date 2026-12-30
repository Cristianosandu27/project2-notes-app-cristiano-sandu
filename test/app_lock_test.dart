import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:notas_por_cadeira/providers/app_lock.dart';

class FakeDevice extends Fake implements DeviceLock {
  List<String> ids = [];

  @override
  Future<List<String>> readNotes() async => List.of(ids);

  @override
  Future<void> saveNotes(List<String> next) async {
    if (saveError) throw StateError('save');
    ids = List.of(next);
  }

  bool saved = false;
  bool registered = true;
  bool accepted = true;
  bool readError = false;
  bool saveError = false;
  Completer<bool>? prompt;
  final requests = <bool>[];

  @override
  Future<bool> read() async {
    if (readError) throw StateError('read');
    return saved;
  }

  @override
  Future<bool> enrolled() async => registered;

  @override
  Future<void> save(bool value) async {
    if (saveError) throw StateError('save');
    saved = value;
  }

  @override
  Future<bool> verify({required bool activating}) async {
    requests.add(activating);
    return prompt?.future ?? Future.value(accepted);
  }
}

void main() {
  late FakeDevice device;

  Future<AppLock> start() async {
    final lock = AppLock('test', device: device);
    addTearDown(lock.dispose);
    expect(lock.locked, isTrue);
    await Future<void>.delayed(Duration.zero);
    return lock;
  }

  setUp(() => device = FakeDevice());

  test('Sem biometria registada o bloqueio fica desativado', () async {
    device.registered = false;
    final lock = await start();
    expect(lock.locked, isFalse);
    await lock.verify(target: true);
    expect(device.requests, isEmpty);
    expect(device.saved, isFalse);
    expect(lock.message, isNotNull);
  });

  test('Ativar, voltar do segundo plano, desbloquear e reiniciar', () async {
    final lock = await start();
    await lock.verify(target: true);
    expect(device.saved, isTrue);
    lock.background();
    expect(lock.locked, isTrue);
    await lock.verify();
    expect(lock.locked, isFalse);
    expect(device.requests, [true, false]);
    final next = await start();
    expect(next.locked, isTrue);
    await next.verify();
    await next.verify(target: false);
    next.background();
    expect(next.locked, isFalse);
    expect(device.saved, isFalse);
  });

  test('Cancelar mantém as notas bloqueadas', () async {
    device.saved = true;
    device.accepted = false;
    final lock = await start();
    await lock.verify();
    expect(lock.locked, isTrue);
    expect(device.saved, isTrue);
  });

  test('Uma falha de leitura mantém o bloqueio até nova leitura', () async {
    device.readError = true;
    final lock = await start();
    expect(lock.locked, isTrue);
    expect(lock.failed, isTrue);
    device.readError = false;
    await lock.load();
    expect(lock.locked, isFalse);
  });

  test('Uma falha de escrita preserva a preferência ativa', () async {
    device.saved = true;
    device.saveError = true;
    final lock = await start();
    await lock.verify();
    await lock.verify(target: false);
    expect(lock.enabled, isTrue);
    expect(lock.message, isNotNull);
  });

  test('Ignora pedidos repetidos e respostas após sair da app', () async {
    device.saved = true;
    final lock = await start();
    final pending = Completer<bool>();
    device.prompt = pending;
    final first = lock.verify();
    await lock.verify();
    lock.background();
    pending.complete(true);
    await first;
    expect(device.requests, [false]);
    expect(lock.locked, isTrue);
  });

  test('Protege só a nota escolhida e mantém a escolha ao reiniciar', () async {
    final lock = await start();
    expect(await lock.toggleNote('a'), isTrue);
    final next = await start();
    expect(next.protects('a'), isTrue);
    expect(next.protects('b'), isFalse);
    expect(await next.openNote('b'), isTrue);
    expect(device.requests, [true]);
  });

  test('Cancelar impede a abertura e a remoção da proteção', () async {
    device.ids = ['a'];
    device.accepted = false;
    final lock = await start();
    expect(await lock.openNote('a'), isFalse);
    expect(await lock.toggleNote('a'), isFalse);
    expect(lock.protects('a'), isTrue);
  });

  test('Segundo plano protege também a edição de uma nota aberta', () async {
    device.ids = ['a'];
    final lock = await start();
    expect(await lock.openNote('a'), isTrue);
    lock.background();
    expect(lock.locked, isTrue);
    await lock.verify();
    expect(lock.locked, isFalse);
    lock.closeNote('a');
    lock.background();
    expect(lock.locked, isFalse);
  });

  test('Uma falha de escrita permite repetir a remoção', () async {
    device.ids = ['a', 'b'];
    final lock = await start();
    device.saveError = true;
    expect(await lock.toggleNote('a'), isFalse);
    expect(lock.protects('a'), isTrue);
    device.saveError = false;
    expect(await lock.toggleNote('a'), isTrue);
    expect(device.ids, ['b']);
  });

  test('Ignora o resultado de uma autenticação interrompida', () async {
    device.ids = ['a'];
    final lock = await start();
    device.prompt = Completer<bool>();
    final result = lock.openNote('a');
    lock.background();
    device.prompt!.complete(true);
    expect(await result, isFalse);
  });
}
