import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/router/app_router.dart';
import 'auth_notifier.dart';
import '../../../core/widgets/location_disclosure.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  final _recoveryController = TextEditingController();
  bool _obscurePassword = true;
  bool _chooseChannel = false;
  bool _useRecovery = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    _recoveryController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final accepted = kIsWeb || await showLocationDisclosure(context);
    if (!accepted || !mounted) return;
    final password = _passwordController.text;
    final recovery = _useRecovery ? _recoveryController.text.trim() : null;
    _passwordController.clear();
    _recoveryController.clear();
    await ref
        .read(authNotifierProvider.notifier)
        .login(_emailController.text.trim(), password, recoveryCode: recovery);
  }

  void _restart({required bool recovery}) {
    ref.read(authNotifierProvider.notifier).clearLoginChallenge();
    _codeController.clear();
    setState(() {
      _chooseChannel = false;
      _useRecovery = recovery;
    });
  }

  String _channelLabel(String? channel) =>
      channel == 'email' ? 'correo electrónico' : 'WhatsApp';

  Widget _mfaForm(AuthState state, bool loading) {
    final notifier = ref.read(authNotifierProvider.notifier);
    if (state.recoveryCodes.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Códigos de respaldo',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppTheme.spacingSm),
          const Text(
            'Guárdalos en un lugar seguro. Cada código se puede usar una vez.',
          ),
          const SizedBox(height: AppTheme.spacingMd),
          SelectableText(
            state.recoveryCodes.join('\n'),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppTheme.spacingMd),
          ElevatedButton(
            onPressed: notifier.finishMfaLogin,
            child: const Text('Continuar'),
          ),
        ],
      );
    }
    final challenge = state.mfa!;
    final email = _emailController.text.trim();
    final enterCode = challenge.codeId != null && !_chooseChannel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Verificación en dos pasos',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppTheme.spacingMd),
        if (state.errorMessage case final message?)
          ErrorBanner(
            title: 'No pudimos verificar el acceso',
            message: message,
          ),
        if (enterCode) ...[
          Text(
            'Ingresa el código que enviamos por ${_channelLabel(challenge.channel)}.',
          ),
          const SizedBox(height: AppTheme.spacingSm),
          TextField(
            controller: _codeController,
            enabled: !loading,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Código de verificación',
            ),
          ),
          ElevatedButton(
            onPressed: loading || _codeController.text.length != 6
                ? null
                : () async {
                    final code = _codeController.text;
                    _codeController.clear();
                    await notifier.verifyMfaCode(email, code);
                  },
            child: const Text('Verificar código'),
          ),
          OutlinedButton(
            onPressed: loading
                ? null
                : () => setState(() => _chooseChannel = true),
            child: Text(
              challenge.channels.length > 1
                  ? 'Cambiar canal o reenviar'
                  : 'Solicitar otro código',
            ),
          ),
        ] else ...[
          const Text('Elige dónde recibir el código.'),
          for (final channel in challenge.channels)
            OutlinedButton(
              onPressed: loading
                  ? null
                  : () async {
                      _codeController.clear();
                      await notifier.sendMfaCode(email, channel);
                      if (mounted &&
                          ref.read(authNotifierProvider).errorMessage == null) {
                        setState(() => _chooseChannel = false);
                      }
                    },
              child: Text('Enviar por ${_channelLabel(channel)}'),
            ),
        ],
        TextButton(
          onPressed: loading ? null : () => _restart(recovery: true),
          child: const Text('Usar código de respaldo'),
        ),
        TextButton(
          onPressed: loading ? null : () => _restart(recovery: false),
          child: const Text('Volver al inicio de sesión'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final isLoading = authState.status == AuthStatus.loading;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppTheme.spacingLg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppTheme.spacingXl),
                  const AppLogo(size: 140),
                  const SizedBox(height: AppTheme.spacingLg),
                  Text(
                    'Señor Arroz',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingSm),
                  Text(
                    'Domiciliarios',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppTheme.spacingXl),
                  if (authState.mfa != null ||
                      authState.recoveryCodes.isNotEmpty)
                    _mfaForm(authState, isLoading)
                  else
                    Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            style: const TextStyle(
                              color: AppColors.onBackground,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Correo electrónico',
                              labelStyle: TextStyle(color: AppColors.hint),
                              prefixIcon: Icon(
                                Icons.email_outlined,
                                color: AppColors.hint,
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Ingresa tu correo';
                              }
                              if (!value.contains('@')) {
                                return 'Correo inválido';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppTheme.spacingMd),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            style: const TextStyle(
                              color: AppColors.onBackground,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Contraseña',
                              labelStyle: const TextStyle(
                                color: AppColors.hint,
                              ),
                              prefixIcon: const Icon(
                                Icons.lock_outline,
                                color: AppColors.hint,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: AppColors.hint,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Ingresa tu contraseña';
                              }
                              return null;
                            },
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () =>
                                  context.push(routeForgotPassword),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.primaryLight,
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Olvidé mi contraseña',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                          ),
                          if (_useRecovery) ...[
                            TextFormField(
                              controller: _recoveryController,
                              enabled: !isLoading,
                              maxLength: 24,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'Código de respaldo',
                              ),
                              validator: (value) =>
                                  RegExp(
                                    r'^[a-fA-F0-9]{24}$',
                                  ).hasMatch(value?.trim() ?? '')
                                  ? null
                                  : 'Ingresa el código de respaldo',
                            ),
                            TextButton(
                              onPressed: isLoading
                                  ? null
                                  : () => _restart(recovery: false),
                              child: const Text(
                                'Volver a la verificación por código',
                              ),
                            ),
                          ],
                          const SizedBox(height: AppTheme.spacingLg),
                          if (authState.errorMessage != null) ...[
                            ErrorBanner(
                              title: 'No pudimos iniciar sesión',
                              message: authState.errorMessage!,
                              margin: EdgeInsets.zero,
                            ),
                            const SizedBox(height: AppTheme.spacingMd),
                          ],
                          if (authState.canRetrySession)
                            OutlinedButton(
                              onPressed: isLoading
                                  ? null
                                  : () => ref
                                        .read(authNotifierProvider.notifier)
                                        .restoreSession(),
                              child: const Text(
                                'Reintentar mi sesión guardada',
                              ),
                            ),
                          SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              onPressed: isLoading ? null : _submit,
                              child: isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.onPrimary,
                                      ),
                                    )
                                  : const Text('Iniciar sesión'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: AppTheme.spacingXl),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
