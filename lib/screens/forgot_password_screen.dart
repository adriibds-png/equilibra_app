import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final emailController = TextEditingController();
  final emailFocusNode = FocusNode();

  bool isLoading = false;
  bool emailSent = false;

  @override
  void dispose() {
    emailController.dispose();
    emailFocusNode.dispose();
    super.dispose();
  }

  bool isValidEmail(String email) {
    final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    return emailRegex.hasMatch(email);
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String readableError(Object error) {
    final message = error.toString().toLowerCase();

    if (message.contains('rate limit') ||
        message.contains('too many requests')) {
      return 'Se hicieron demasiados intentos. Espera unos minutos e intenta nuevamente.';
    }

    if (message.contains('network') ||
        message.contains('socket') ||
        message.contains('connection')) {
      return 'No se pudo conectar con el servidor. Revisa tu internet e intenta nuevamente.';
    }

    if (message.contains('invalid email')) {
      return 'El correo electrónico no tiene un formato válido.';
    }

    return 'No se pudo enviar el correo de recuperación. Intenta nuevamente.';
  }

  Future<void> sendResetEmail() async {
    if (isLoading) return;

    final email = emailController.text.trim().toLowerCase();

    if (email.isEmpty) {
      showMessage('Escribe tu correo electrónico.');
      emailFocusNode.requestFocus();
      return;
    }

    if (!isValidEmail(email)) {
      showMessage('Escribe un correo electrónico válido.');
      emailFocusNode.requestFocus();
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: 'equilibrarv://reset-password',
      );

      if (!mounted) return;

      setState(() {
        emailSent = true;
      });
    } catch (error) {
      if (!mounted) return;
      showMessage(readableError(error));
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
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
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Material(
                          color: Colors.white.withOpacity(0.75),
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.pop(context),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.arrow_back_ios_new,
                                    color: AppTheme.primary,
                                    size: 16,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Volver',
                                    style: TextStyle(
                                      color: AppTheme.primary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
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
                        child: emailSent
                            ? _SuccessContent(
                                email: emailController.text.trim(),
                                onResend: isLoading ? null : sendResetEmail,
                                isLoading: isLoading,
                              )
                            : Column(
                                children: [
                                  Container(
                                    width: 82,
                                    height: 82,
                                    decoration: BoxDecoration(
                                      gradient: AppTheme.mainGradient,
                                      borderRadius: BorderRadius.circular(28),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppTheme.primary
                                              .withOpacity(0.20),
                                          blurRadius: 20,
                                          offset: const Offset(0, 12),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.lock_reset_rounded,
                                      color: Colors.white,
                                      size: 40,
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                  const Text(
                                    'Recuperar contraseña',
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
                                    'Escribe el correo asociado a tu cuenta. Te enviaremos un enlace para crear una nueva contraseña.',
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
                                      controller: emailController,
                                      focusNode: emailFocusNode,
                                      keyboardType: TextInputType.emailAddress,
                                      autofillHints: const [
                                        AutofillHints.email
                                      ],
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (_) {
                                        if (!isLoading) {
                                          sendResetEmail();
                                        }
                                      },
                                      decoration: const InputDecoration(
                                        labelText: 'Correo electrónico',
                                        prefixIcon: Icon(Icons.email_outlined),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        filled: false,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 54,
                                    child: FilledButton(
                                      onPressed:
                                          isLoading ? null : sendResetEmail,
                                      child: Text(
                                        isLoading
                                            ? 'Enviando...'
                                            : 'Enviar enlace',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  const Text(
                                    'Por seguridad, revisa también la carpeta de correo no deseado.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppTheme.lightText,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      height: 1.35,
                                    ),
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

class _SuccessContent extends StatelessWidget {
  final String email;
  final VoidCallback? onResend;
  final bool isLoading;

  const _SuccessContent({
    required this.email,
    required this.onResend,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 82,
          height: 82,
          decoration: BoxDecoration(
            color: AppTheme.success.withOpacity(0.14),
            borderRadius: BorderRadius.circular(28),
          ),
          child: const Icon(
            Icons.mark_email_read_outlined,
            color: AppTheme.success,
            size: 42,
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'Revisa tu correo',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.textDark,
            fontSize: 30,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Si existe una cuenta asociada a $email, recibirás un enlace para restablecer tu contraseña.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppTheme.textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Volver a iniciar sesión'),
          ),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: onResend,
          child: Text(
            isLoading ? 'Reenviando...' : 'Reenviar correo',
          ),
        ),
      ],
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
