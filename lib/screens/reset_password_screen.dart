import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  final passwordFocusNode = FocusNode();
  final confirmPasswordFocusNode = FocusNode();

  bool obscurePassword = true;
  bool obscureConfirmPassword = true;
  bool isSaving = false;

  @override
  void dispose() {
    passwordController.dispose();
    confirmPasswordController.dispose();
    passwordFocusNode.dispose();
    confirmPasswordFocusNode.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String readableError(Object error) {
    final message = error.toString().toLowerCase();

    if (message.contains('password should be at least') ||
        message.contains('weak password') ||
        (message.contains('password') && message.contains('characters'))) {
      return 'La contraseña es demasiado débil. Usa al menos 6 caracteres.';
    }

    if (message.contains('same password') ||
        message.contains('different from the old')) {
      return 'La nueva contraseña debe ser diferente de la anterior.';
    }

    if (message.contains('session') ||
        message.contains('jwt') ||
        message.contains('token')) {
      return 'El enlace de recuperación ya no es válido o expiró. Solicita uno nuevo.';
    }

    if (message.contains('network') ||
        message.contains('socket') ||
        message.contains('connection')) {
      return 'No se pudo conectar con el servidor. Revisa tu internet e intenta nuevamente.';
    }

    return 'No se pudo actualizar la contraseña. Intenta nuevamente.';
  }

  Future<void> updatePassword() async {
    if (isSaving) return;

    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;

    if (password.isEmpty) {
      showMessage('Escribe tu nueva contraseña.');
      passwordFocusNode.requestFocus();
      return;
    }

    if (password.length < 6) {
      showMessage('La contraseña debe tener al menos 6 caracteres.');
      passwordFocusNode.requestFocus();
      return;
    }

    if (confirmPassword.isEmpty) {
      showMessage('Confirma tu nueva contraseña.');
      confirmPasswordFocusNode.requestFocus();
      return;
    }

    if (password != confirmPassword) {
      showMessage('Las contraseñas no coinciden.');
      confirmPasswordFocusNode.requestFocus();
      return;
    }

    final session = Supabase.instance.client.auth.currentSession;

    if (session == null) {
      showMessage(
        'El enlace de recuperación ya no es válido o expiró. Solicita uno nuevo.',
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: password),
      );

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Contraseña actualizada'),
            content: const Text(
              'Tu contraseña se cambió correctamente. Ahora puedes iniciar sesión con la nueva contraseña.',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Continuar'),
              ),
            ],
          );
        },
      );

      await Supabase.instance.client.auth.signOut();
    } catch (error) {
      if (!mounted) return;
      showMessage(readableError(error));
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  Future<void> cancelRecovery() async {
    if (isSaving) return;
    await Supabase.instance.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          const _SoftBackground(),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(26, 30, 26, 24),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.90),
                          borderRadius: BorderRadius.circular(36),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.85),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primaryDark.withOpacity(0.10),
                              blurRadius: 30,
                              offset: const Offset(0, 18),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 82,
                              height: 82,
                              decoration: BoxDecoration(
                                gradient: AppTheme.mainGradient,
                                borderRadius: BorderRadius.circular(28),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.primary.withOpacity(0.20),
                                    blurRadius: 20,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.password_rounded,
                                color: Colors.white,
                                size: 40,
                              ),
                            ),
                            const SizedBox(height: 22),
                            const Text(
                              'Crear nueva contraseña',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.textDark,
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Escribe y confirma la contraseña que usarás para entrar a Equilibra RV.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 26),
                            _SoftInputShell(
                              child: TextField(
                                controller: passwordController,
                                focusNode: passwordFocusNode,
                                obscureText: obscurePassword,
                                enableSuggestions: false,
                                autocorrect: false,
                                autofillHints: const [
                                  AutofillHints.newPassword,
                                ],
                                textInputAction: TextInputAction.next,
                                onSubmitted: (_) {
                                  confirmPasswordFocusNode.requestFocus();
                                },
                                decoration: InputDecoration(
                                  labelText: 'Nueva contraseña',
                                  prefixIcon:
                                      const Icon(Icons.lock_outline_rounded),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  suffixIcon: IconButton(
                                    tooltip: obscurePassword
                                        ? 'Mostrar contraseña'
                                        : 'Ocultar contraseña',
                                    icon: Icon(
                                      obscurePassword
                                          ? Icons.visibility
                                          : Icons.visibility_off,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        obscurePassword = !obscurePassword;
                                      });
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            _SoftInputShell(
                              child: TextField(
                                controller: confirmPasswordController,
                                focusNode: confirmPasswordFocusNode,
                                obscureText: obscureConfirmPassword,
                                enableSuggestions: false,
                                autocorrect: false,
                                autofillHints: const [
                                  AutofillHints.newPassword,
                                ],
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) {
                                  if (!isSaving) {
                                    updatePassword();
                                  }
                                },
                                decoration: InputDecoration(
                                  labelText: 'Confirmar contraseña',
                                  prefixIcon:
                                      const Icon(Icons.lock_outline_rounded),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  suffixIcon: IconButton(
                                    tooltip: obscureConfirmPassword
                                        ? 'Mostrar contraseña'
                                        : 'Ocultar contraseña',
                                    icon: Icon(
                                      obscureConfirmPassword
                                          ? Icons.visibility
                                          : Icons.visibility_off,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        obscureConfirmPassword =
                                            !obscureConfirmPassword;
                                      });
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: FilledButton(
                                onPressed: isSaving ? null : updatePassword,
                                child: Text(
                                  isSaving
                                      ? 'Guardando...'
                                      : 'Guardar nueva contraseña',
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextButton(
                              onPressed: isSaving ? null : cancelRecovery,
                              child: const Text('Cancelar'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SoftBackground extends StatelessWidget {
  const _SoftBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFFF4F7FA),
            Color(0xFFEAF4F7),
            Color(0xFFF7FBFC),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Stack(
        children: [
          _BackgroundCircle(
            top: -110,
            left: -80,
            size: 240,
            color: Color(0x332F6F8F),
          ),
          _BackgroundCircle(
            top: 110,
            right: -90,
            size: 210,
            color: Color(0x305FA8A3),
          ),
          _BackgroundCircle(
            bottom: -95,
            left: 30,
            size: 230,
            color: Color(0x24F2A65A),
          ),
          _BackgroundCircle(
            bottom: 120,
            right: 38,
            size: 82,
            color: Color(0x224CAF88),
          ),
        ],
      ),
    );
  }
}

class _BackgroundCircle extends StatelessWidget {
  final double? top;
  final double? bottom;
  final double? left;
  final double? right;
  final double size;
  final Color color;

  const _BackgroundCircle({
    this.top,
    this.bottom,
    this.left,
    this.right,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _SoftInputShell extends StatelessWidget {
  final Widget child;

  const _SoftInputShell({
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.background.withOpacity(0.72),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.95),
          width: 1.1,
        ),
      ),
      child: child,
    );
  }
}
