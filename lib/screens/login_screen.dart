import '../language.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

import 'package:flutter/material.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {

  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  final _emailKey = GlobalKey<FormFieldState<String>>();
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit({required bool register}) async {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim();
    final password = _password.text;
    await _request(
      (auth) => register
          ? auth.register(email, password)
          : auth.signIn(email, password),
    );
  }

  Future<void> _reset() async {
    if (!_emailKey.currentState!.validate()) return;
    await _request(
      (auth) => auth.reset(_email.text.trim()),
      success: context.tr('Se a conta existir, receberás um email de recuperação.'),
    );
  }

  Future<void> _request(
    Future<String?> Function(AuthProvider) action, {
    String? success,
  }) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final error = await action(context.read<AuthProvider>());
    if (!mounted) return;
    setState(() => _error = error);
    if (error == null && success != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
    }
  }

  InputDecoration _fieldDecoration(String label, IconData icon) {
    return InputDecoration(labelText: label, prefixIcon: Icon(icon));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final busy = context.watch<AuthProvider>().busy;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (context, progress, child) {
                  return Transform.translate(
                    offset: Offset(0, 16 * (1 - progress)),
                    child: Opacity(opacity: progress, child: child),
                  );
                },
                child: AutofillGroup(
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.tr('Notas por Cadeira'),
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 36,
                            fontWeight: FontWeight.w600,
                            height: 1.1,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Divider(height: 1),
                        const SizedBox(height: 28),
                        Text(
                          context.tr('Iniciar sessão'),
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          key: _emailKey,
                          controller: _email,
                          autofillHints: const [AutofillHints.email],
                          enabled: !busy,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: _fieldDecoration(
                            'Email',
                            Icons.mail_outline,
                          ),
                          validator: (value) {
                            final email = value?.trim() ?? '';
                            return RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)
                                ? null
                                : context.tr('Indica um email válido.');
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _password,
                          enabled: !busy,
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          decoration: _fieldDecoration(
                            context.tr('Palavra-passe'),
                            Icons.lock_outline,
                          ),
                          validator: (value) => (value?.length ?? 0) < 6
                              ? context.tr('Usa pelo menos seis caracteres.')
                              : null,
                          onFieldSubmitted: (_) => _submit(register: false),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: busy ? null : _reset,
                            child: Text(context.tr('Esqueci-me da palavra-passe')),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            context.tr(_error!),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.primary,
                            foregroundColor: colors.onPrimary,
                            minimumSize: const Size.fromHeight(54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: busy
                              ? null
                              : () => _submit(register: false),
                          child: Text(busy ? context.tr('A processar…') : context.tr('Entrar')),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: busy
                              ? null
                              : () => _request((auth) => auth.google()),
                          child: Text(context.tr('Continuar com Google')),
                        ),
                        const SizedBox(height: 4),
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: colors.primary),
                          onPressed: busy
                              ? null
                              : () => _submit(register: true),
                          child: Text(context.tr('Criar conta')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
