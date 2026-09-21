import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import 'forgot_password_screen.dart';
import 'home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final String role;

  const LoginScreen({
    super.key,
    required this.role,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  final emailFocusNode = FocusNode();
  final passwordFocusNode = FocusNode();

  bool isLoading = false;
  bool obscurePassword = true;

  @override
  void initState() {
    super.initState();

    if (widget.role == 'Médico') {
      emailController.text = 'aof.benavides@gmail.com';
    } else {
      emailController.text = 'adriibds@hotmail.com';
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    emailFocusNode.dispose();
    passwordFocusNode.dispose();
    super.dispose();
  }

  bool get isDoctor => widget.role == 'Médico';

  String cleanEmail() {
    return emailController.text.trim().toLowerCase();
  }

  String cleanPassword() {
    return passwordController.text.trim();
  }

  bool isValidEmail(String email) {
    final emailRegex = RegExp(
      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
    );

    return emailRegex.hasMatch(email);
  }

  String readableAuthError(Object error) {
    final message = error.toString().toLowerCase();

    if (message.contains('invalid login credentials')) {
      return 'Correo o contraseña incorrectos. Revisa tus datos e intenta nuevamente.';
    }

    if (message.contains('email not confirmed')) {
      return 'Tu correo todavía no está confirmado. Avísale a tu médico o administrador para activar tu cuenta.';
    }

    if (message.contains('user not found')) {
      return 'No encontramos una cuenta registrada con ese correo.';
    }

    if (message.contains('too many requests') ||
        message.contains('rate limit')) {
      return 'Demasiados intentos seguidos. Espera unos minutos e intenta nuevamente.';
    }

    if (message.contains('network') ||
        message.contains('socket') ||
        message.contains('connection')) {
      return 'No se pudo conectar con el servidor. Revisa tu internet e intenta de nuevo.';
    }

    if (message.contains('invalid email')) {
      return 'El correo electrónico no tiene un formato válido.';
    }

    if (message.contains('password')) {
      return 'Revisa tu contraseña e intenta nuevamente.';
    }

    return 'No se pudo iniciar sesión. Revisa tus datos e intenta nuevamente.';
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  Future<void> signIn() async {
    final email = cleanEmail();
    final password = cleanPassword();

    if (email.isEmpty || password.isEmpty) {
      showMessage('Escribe tu correo y contraseña para iniciar sesión.');
      return;
    }

    if (!isValidEmail(email)) {
      showMessage('Escribe un correo electrónico válido.');
      return;
    }

    if (password.length < 6) {
      showMessage('La contraseña debe tener al menos 6 caracteres.');
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => HomeScreen(role: widget.role),
        ),
        (route) => false,
      );
    } catch (error) {
      showMessage(readableAuthError(error));
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Future<void> openRegister() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RegisterScreen(role: widget.role),
      ),
    );
  }

  Future<void> openForgotPassword() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ForgotPasswordScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final icon =
        isDoctor ? Icons.medical_services_outlined : Icons.person_outline;

    final roleSubtitle = isDoctor
        ? 'Seguimiento clínico y expedientes'
        : 'Ejercicios, cuestionarios y progreso';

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
                  child: AutofillGroup(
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
                                child: Icon(
                                  icon,
                                  color: Colors.white,
                                  size: 40,
                                ),
                              ),
                              const SizedBox(height: 22),
                              const Text(
                                'Iniciar sesión',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppTheme.textDark,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                widget.role,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppTheme.primary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                roleSubtitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 26),
                              _SoftInputShell(
                                child: TextField(
                                  controller: emailController,
                                  focusNode: emailFocusNode,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [AutofillHints.email],
                                  textInputAction: TextInputAction.next,
                                  onSubmitted: (_) {
                                    passwordFocusNode.requestFocus();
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
                              const SizedBox(height: 14),
                              _SoftInputShell(
                                child: TextField(
                                  controller: passwordController,
                                  focusNode: passwordFocusNode,
                                  obscureText: obscurePassword,
                                  autofillHints: const [
                                    AutofillHints.password,
                                  ],
                                  enableSuggestions: false,
                                  autocorrect: false,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) {
                                    if (!isLoading) {
                                      signIn();
                                    }
                                  },
                                  decoration: InputDecoration(
                                    labelText: 'Contraseña',
                                    prefixIcon: const Icon(Icons.lock_outline),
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
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed:
                                      isLoading ? null : openForgotPassword,
                                  child: const Text(
                                    '¿Olvidaste tu contraseña?',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                height: 54,
                                child: FilledButton(
                                  onPressed: isLoading ? null : signIn,
                                  child: Text(
                                    isLoading ? 'Ingresando...' : 'Entrar',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: OutlinedButton(
                                  onPressed: isLoading ? null : openRegister,
                                  child: Text(
                                    isDoctor
                                        ? 'Crear cuenta médica'
                                        : 'Crear cuenta de paciente',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.lock_outline,
                                    size: 15,
                                    color: AppTheme.lightText.withOpacity(0.9),
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'Acceso clínico seguro',
                                    style: TextStyle(
                                      color: AppTheme.lightText,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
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
      child: Stack(
        children: const [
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
