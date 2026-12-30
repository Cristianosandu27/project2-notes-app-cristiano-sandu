import '../language.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_lock.dart';
import '../providers/auth_provider.dart';

class LockSwitch extends StatelessWidget {
  const LockSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final lock = context.watch<AppLock>();
    return SwitchListTile(
      secondary: const Icon(Icons.fingerprint),
      title: Text(context.tr('Bloqueio biométrico')),
      subtitle: Text(
        lock.message == null
            ? context.tr('Pedir confirmação ao abrir ou regressar à aplicação. Também podes usar o bloqueio de ecrã do Android.')
            : context.tr(lock.message!),
      ),
      value: lock.enabled,
      onChanged: lock.busy || lock.locked
          ? null
          : (value) => lock.verify(target: value),
    );
  }
}

class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  late final AppLock lock;
  bool opened = false;
  String? logoutError;

  @override
  void initState() {
    super.initState();
    lock = context.read<AppLock>();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
      FocusManager.instance.primaryFocus?.unfocus();
      lock.background();
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppLock>();
    final auth = context.watch<AuthProvider>();
    if (!lock.locked) opened = true;
    // Keep an existing editing route alive, but hidden and unable to take input.
    return Stack(
      fit: StackFit.expand,
      children: [
        if (opened)
          Offstage(
            offstage: lock.locked,
            child: ExcludeFocus(excluding: lock.locked, child: widget.child),
          ),
        if (lock.locked)
          Material(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: SafeArea(
              child: Center(
                child: lock.loading
                    ? const CircularProgressIndicator()
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.lock_outline, size: 48),
                            const SizedBox(height: 16),
                            Text(
                              context.tr('Notas bloqueadas'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 20),
                            if (lock.message != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: Text(context.tr(lock.message!), textAlign: TextAlign.center),
                              ),
                            FilledButton.icon(
                              onPressed: lock.busy || auth.busy
                                  ? null
                                  : () => lock.failed ? lock.load() : lock.verify(),
                              icon: Icon(lock.failed ? Icons.refresh : Icons.fingerprint),
                              label: Text(lock.failed ? context.tr('Tentar novamente') : context.tr('Desbloquear')),
                            ),
                            TextButton(
                              onPressed: lock.busy || auth.busy
                                  ? null
                                  : () async {
                                      final error = await auth.signOut();
                                      if (mounted) setState(() => logoutError = error);
                                    },
                              child: Text(context.tr('Terminar sessão')),
                            ),
                            if (logoutError != null) Text(context.tr(logoutError!)),
                          ],
                        ),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}
