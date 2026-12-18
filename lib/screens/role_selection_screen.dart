import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/equilibra_mark.dart';
import 'login_screen.dart';
import 'privacy_notice_button.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  void goToLogin(BuildContext context, String role) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LoginScreen(role: role),
      ),
    );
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
                  constraints: const BoxConstraints(
                    maxWidth: 480,
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(26, 30, 26, 24),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.90),
                      borderRadius: BorderRadius.circular(36),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.8),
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
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const EquilibraMark(size: 96),
                        const SizedBox(height: 14),
                        const Text(
                          'Equilibra',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.textDark,
                            height: 1,
                            letterSpacing: -0.6,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Rehabilitación vestibular',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            color: AppTheme.textMuted,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: 54,
                          height: 4,
                          decoration: BoxDecoration(
                            gradient: AppTheme.mainGradient,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        const SizedBox(height: 32),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Entrar como',
                            style: TextStyle(
                              color: AppTheme.textDark,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _RoleCard(
                          title: 'Paciente',
                          icon: Icons.person_outline,
                          onTap: () => goToLogin(context, 'Paciente'),
                        ),
                        const SizedBox(height: 14),
                        _RoleCard(
                          title: 'Médico',
                          icon: Icons.medical_services_outlined,
                          onTap: () => goToLogin(context, 'Médico'),
                        ),
                        const SizedBox(height: 12),
                        const PrivacyNoticeButton(),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 16,
                              color: AppTheme.lightText.withOpacity(0.9),
                            ),
                            const SizedBox(width: 6),
                            const Flexible(
                              child: Text(
                                'Uso clínico institucional',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.lightText,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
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

class _RoleCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _RoleCard({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: AppTheme.radiusLarge,
      child: InkWell(
        borderRadius: AppTheme.radiusLarge,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 18,
          ),
          decoration: BoxDecoration(
            borderRadius: AppTheme.radiusLarge,
            border: Border.all(
              color: AppTheme.softBlue.withOpacity(0.95),
              width: 1.2,
            ),
            boxShadow: [
              AppTheme.cardShadow,
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppTheme.softBlue,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  icon,
                  color: AppTheme.primary,
                  size: 29,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.chevron_right,
                  color: AppTheme.primary,
                  size: 24,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
