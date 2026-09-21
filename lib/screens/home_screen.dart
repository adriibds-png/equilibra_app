import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/equilibra_mark.dart';
import 'doctor_dashboard_screen.dart';
import 'subscription_screen.dart';
import 'symptom_diary_screen.dart';
import 'exercises_screen.dart';
import 'progress_screen.dart';
import 'questionnaires_screen.dart';
import 'role_selection_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  final String role;

  const HomeScreen({super.key, required this.role});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<_DoctorSubscriptionAccess>? _doctorAccessFuture;

  bool get isDoctor {
    final cleanRole = widget.role.toLowerCase().trim();
    return cleanRole == 'médico' || cleanRole == 'medico';
  }

  bool get shouldEnforceAppleSubscription {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  void initState() {
    super.initState();

    if (isDoctor && shouldEnforceAppleSubscription) {
      _doctorAccessFuture = _loadDoctorSubscriptionAccess();
    }
  }

  Future<void> logout() async {
    await Supabase.instance.client.auth.signOut();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => RoleSelectionScreen()),
      (route) => false,
    );
  }

  Future<_DoctorSubscriptionAccess> _loadDoctorSubscriptionAccess() async {
    final currentUser = Supabase.instance.client.auth.currentUser;

    if (currentUser == null) {
      return const _DoctorSubscriptionAccess(
        hasAccess: false,
        reason: _DoctorAccessReason.noSession,
      );
    }

    try {
      Map<String, dynamic>? subscription = await Supabase.instance.client
          .from('doctor_subscriptions')
          .select(
            'status, product_id, is_trial, auto_renews, expires_at, last_verified_at',
          )
          .eq('user_id', currentUser.id)
          .maybeSingle();

      if (subscription == null) {
        return const _DoctorSubscriptionAccess(
          hasAccess: false,
          reason: _DoctorAccessReason.noSubscription,
        );
      }

      // Si el médico ya tiene una suscripción vinculada, pedimos al servidor
      // que consulte a Apple antes de decidir el acceso. La Edge Function
      // reutiliza el original_transaction_id guardado en Supabase, por lo que
      // aquí no necesitamos enviar identificadores de compra.
      try {
        await Supabase.instance.client.functions.invoke(
          'verify-apple-subscription',
          body: <String, dynamic>{},
        );

        final refreshed = await Supabase.instance.client
            .from('doctor_subscriptions')
            .select(
              'status, product_id, is_trial, auto_renews, expires_at, last_verified_at',
            )
            .eq('user_id', currentUser.id)
            .maybeSingle();

        if (refreshed != null) {
          subscription = Map<String, dynamic>.from(refreshed);
        }
      } catch (_) {
        // Si Apple o la Edge Function están temporalmente no disponibles,
        // usamos el último estado verificado almacenado. Nunca extendemos el
        // acceso más allá de expires_at.
      }

      // `subscription` es una variable nullable que puede reasignarse después
      // de refrescarla. Creamos una referencia local no nullable para que Dart
      // pueda aplicar correctamente null-safety en las lecturas siguientes.
      final effectiveSubscription = subscription;

      if (effectiveSubscription == null) {
        return const _DoctorSubscriptionAccess(
          hasAccess: false,
          reason: _DoctorAccessReason.noSubscription,
        );
      }

      final status =
          effectiveSubscription['status']?.toString().trim().toLowerCase() ??
              '';

      final expiresAtRaw = effectiveSubscription['expires_at']?.toString();
      final expiresAt =
          expiresAtRaw == null ? null : DateTime.tryParse(expiresAtRaw);

      final isExpired =
          expiresAt != null && expiresAt.isBefore(DateTime.now().toUtc());

      final statusAllowsAccess = status == 'active' || status == 'grace_period';

      final hasAccess = statusAllowsAccess && !isExpired;

      return _DoctorSubscriptionAccess(
        hasAccess: hasAccess,
        reason: hasAccess
            ? _DoctorAccessReason.active
            : _DoctorAccessReason.inactive,
        status: status,
        productId: effectiveSubscription['product_id']?.toString(),
        isTrial: effectiveSubscription['is_trial'] == true,
        autoRenews: effectiveSubscription['auto_renews'] as bool?,
        expiresAt: expiresAt,
      );
    } catch (error) {
      return _DoctorSubscriptionAccess(
        hasAccess: false,
        reason: _DoctorAccessReason.error,
        errorMessage: error.toString(),
      );
    }
  }

  void retrySubscriptionCheck() {
    setState(() {
      _doctorAccessFuture = _loadDoctorSubscriptionAccess();
    });
  }

  Widget _buildMainScaffold({
    required Widget body,
    required String title,
  }) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const EquilibraMark(size: 34),
            const SizedBox(width: 10),
            Text(
              title,
              style: const TextStyle(
                color: AppTheme.textDark,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        backgroundColor: AppTheme.background,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(
              Icons.logout,
              color: AppTheme.primary,
            ),
            onPressed: logout,
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _buildDoctorAppleGate() {
    final future = _doctorAccessFuture ??= _loadDoctorSubscriptionAccess();

    return FutureBuilder<_DoctorSubscriptionAccess>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildMainScaffold(
            title: 'Equilibra Médico',
            body: const _DoctorSubscriptionLoading(),
          );
        }

        if (snapshot.hasError) {
          return _buildMainScaffold(
            title: 'Equilibra Médico',
            body: _DoctorSubscriptionCheckError(
              onRetry: retrySubscriptionCheck,
            ),
          );
        }

        final access = snapshot.data;

        if (access == null) {
          return _buildMainScaffold(
            title: 'Equilibra Médico',
            body: _DoctorSubscriptionCheckError(
              onRetry: retrySubscriptionCheck,
            ),
          );
        }

        if (access.hasAccess) {
          return _buildMainScaffold(
            title: 'Panel médico',
            body: const DoctorDashboardScreen(),
          );
        }

        if (access.reason == _DoctorAccessReason.error) {
          return _buildMainScaffold(
            title: 'Equilibra Médico',
            body: _DoctorSubscriptionCheckError(
              onRetry: retrySubscriptionCheck,
            ),
          );
        }

        return SubscriptionScreen(
          onEntitlementActivated: retrySubscriptionCheck,
          onLogout: logout,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isDoctor && shouldEnforceAppleSubscription) {
      return _buildDoctorAppleGate();
    }

    if (isDoctor) {
      return _buildMainScaffold(
        title: 'Panel médico',
        body: const DoctorDashboardScreen(),
      );
    }

    return _buildMainScaffold(
      title: 'Equilibra',
      body: const PatientMainScreen(),
    );
  }
}

enum _DoctorAccessReason {
  active,
  noSubscription,
  inactive,
  noSession,
  error,
}

class _DoctorSubscriptionAccess {
  final bool hasAccess;
  final _DoctorAccessReason reason;
  final String? status;
  final String? productId;
  final bool isTrial;
  final bool? autoRenews;
  final DateTime? expiresAt;
  final String? errorMessage;

  const _DoctorSubscriptionAccess({
    required this.hasAccess,
    required this.reason,
    this.status,
    this.productId,
    this.isTrial = false,
    this.autoRenews,
    this.expiresAt,
    this.errorMessage,
  });
}

class _DoctorSubscriptionLoading extends StatelessWidget {
  const _DoctorSubscriptionLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text(
            'Verificando suscripción médica...',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _DoctorSubscriptionCheckError extends StatelessWidget {
  final VoidCallback onRetry;

  const _DoctorSubscriptionCheckError({
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [AppTheme.cardShadow],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: AppTheme.softBlue,
                  child: Icon(
                    Icons.wifi_off_rounded,
                    color: AppTheme.primary,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'No pudimos verificar tu suscripción',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Revisa tu conexión e inténtalo nuevamente.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Reintentar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PatientMainScreen extends StatefulWidget {
  const PatientMainScreen({super.key});

  @override
  State<PatientMainScreen> createState() => _PatientMainScreenState();
}

class _PatientMainScreenState extends State<PatientMainScreen> {
  int currentIndex = 0;

  void changeTab(int index) {
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      PatientHomeScreen(onNavigate: changeTab),
      const QuestionnairesScreen(),
      const ExercisesScreen(),
      const ProgressScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: screens[currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: changeTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Cuestionarios',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_walk_outlined),
            selectedIcon: Icon(Icons.directions_walk),
            label: 'Ejercicios',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Progreso',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}

class PatientHomeScreen extends StatefulWidget {
  final void Function(int index) onNavigate;

  const PatientHomeScreen({super.key, required this.onNavigate});

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen> {
  int pendingQuestionnaires = 0;
  int pendingExercises = 0;

  bool isLoading = true;
  bool isSendingCrisisAlert = false;
  bool hasActiveCrisisAlert = false;

  @override
  void initState() {
    super.initState();
    loadPendingData();
  }

  DateTime todayOnly() {
    final now = DateTime.now();

    return DateTime(now.year, now.month, now.day);
  }

  DateTime? parseDateOnly(dynamic value) {
    if (value == null) return null;

    final raw = value.toString().trim();
    if (raw.isEmpty) return null;

    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;

    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  DateTime? logDate(dynamic log) {
    final parsedLogDate = parseDateOnly(log['log_date']);
    if (parsedLogDate != null) return parsedLogDate;

    final rawStartedAt = log['started_at'];
    final rawCreatedAt = log['created_at'];

    if (rawStartedAt != null) {
      final parsed = DateTime.tryParse(rawStartedAt.toString());
      if (parsed != null) return parsed.toLocal();
    }

    if (rawCreatedAt != null) {
      final parsed = DateTime.tryParse(rawCreatedAt.toString());
      if (parsed != null) return parsed.toLocal();
    }

    return null;
  }

  bool isSameLocalDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String exerciseId(dynamic exercise) {
    return exercise['id']?.toString() ?? '';
  }

  bool isExerciseActiveToday(dynamic exercise) {
    final isActive = exercise['is_active'];

    if (isActive == false) return false;

    final today = todayOnly();
    final startDate = parseDateOnly(exercise['start_date']);
    final endDate = parseDateOnly(exercise['end_date']);

    if (startDate != null && today.isBefore(startDate)) return false;
    if (endDate != null && today.isAfter(endDate)) return false;

    return true;
  }

  Future<void> loadPendingData() async {
    try {
      final currentUser = Supabase.instance.client.auth.currentUser;

      if (currentUser == null) {
        if (!mounted) return;

        setState(() {
          isLoading = false;
        });

        return;
      }

      final userId = currentUser.id;

      final questionnaires = await Supabase.instance.client
          .from('questionnaire_responses')
          .select()
          .eq('patient_id', userId)
          .eq('status', 'PENDING');

      final assignedExercises = await Supabase.instance.client
          .from('assigned_exercises')
          .select()
          .eq('patient_id', userId)
          .eq('is_active', true);

      final logs = await Supabase.instance.client
          .from('exercise_logs')
          .select()
          .eq('patient_id', userId)
          .order('created_at', ascending: false);

      final activeCrisisAlerts = await Supabase.instance.client
          .from('crisis_alerts')
          .select()
          .eq('patient_id', userId)
          .eq('status', 'ACTIVE');

      final now = DateTime.now();
      final Map<String, dynamic> latestLogByExerciseId = {};

      for (final log in logs) {
        final assignedId = log['assigned_exercise_id']?.toString() ?? '';
        if (assignedId.isEmpty) continue;

        final date = logDate(log);
        if (date == null) continue;
        if (!isSameLocalDay(date, now)) continue;

        if (!latestLogByExerciseId.containsKey(assignedId)) {
          latestLogByExerciseId[assignedId] = log;
        }
      }

      final completedTodayIds = <String>{};

      latestLogByExerciseId.forEach((assignedId, log) {
        final status = log['status']?.toString() ?? '';

        if (status == 'COMPLETED') {
          completedTodayIds.add(assignedId);
        }
      });

      final activeTodayExercises = assignedExercises.where((exercise) {
        return isExerciseActiveToday(exercise);
      }).toList();

      final pendingExerciseList = activeTodayExercises.where((exercise) {
        final id = exerciseId(exercise);
        if (id.isEmpty) return false;

        return !completedTodayIds.contains(id);
      }).toList();

      if (!mounted) return;

      setState(() {
        pendingQuestionnaires = questionnaires.length;
        pendingExercises = pendingExerciseList.length;
        hasActiveCrisisAlert = activeCrisisAlerts.isNotEmpty;
        isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });
    }
  }

  int get totalPending => pendingQuestionnaires + pendingExercises;

  Color get gaugeColor {
    if (totalPending == 0) return AppTheme.success;
    if (totalPending <= 2) return const Color(0xFFD6B64C);
    if (totalPending <= 4) return AppTheme.accent;

    return const Color(0xFFE57373);
  }

  double get gaugeValue {
    if (totalPending == 0) return 0.18;
    if (totalPending <= 2) return 0.42;
    if (totalPending <= 4) return 0.68;

    return 0.92;
  }

  double get adherenceValue {
    if (totalPending == 0) return 1.0;
    if (totalPending <= 2) return 0.75;
    if (totalPending <= 4) return 0.55;

    return 0.35;
  }

  Future<String> getPatientName(String userId) async {
    try {
      final profile = await Supabase.instance.client
          .from('user_profiles')
          .select('full_name, email')
          .eq('id', userId)
          .maybeSingle();

      if (profile == null) return 'Paciente';

      final fullName = profile['full_name']?.toString().trim() ?? '';
      final email = profile['email']?.toString().trim() ?? '';

      if (fullName.isNotEmpty) return fullName;
      if (email.isNotEmpty) return email;

      return 'Paciente';
    } catch (_) {
      return 'Paciente';
    }
  }

  Future<void> sendCrisisAlert() async {
    if (isSendingCrisisAlert) return;

    final currentUser = Supabase.instance.client.auth.currentUser;

    if (currentUser == null) return;

    if (hasActiveCrisisAlert) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Ya existe una alerta activa. Tu médico podrá verla en su panel.',
          ),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Enviar alerta de crisis'),
          content: const Text(
            '¿Deseas avisar a tu médico que presentas una crisis vestibular en este momento?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.warning_amber_rounded),
              label: const Text('Enviar alerta'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    setState(() {
      isSendingCrisisAlert = true;
    });

    try {
      final patientName = await getPatientName(currentUser.id);

      await Supabase.instance.client.from('crisis_alerts').insert({
        'patient_id': currentUser.id,
        'patient_name': patientName,
        'status': 'ACTIVE',
      });

      if (!mounted) return;

      setState(() {
        hasActiveCrisisAlert = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Alerta enviada correctamente.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error al enviar alerta: $error')));
    } finally {
      if (mounted) {
        setState(() {
          isSendingCrisisAlert = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final adherencePercent = (adherenceValue * 100).round();

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          const _SoftBackground(),
          isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: loadPendingData,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                    children: [
                      _HeroCard(
                        totalPending: totalPending,
                        adherencePercent: adherencePercent,
                        gaugeValue: gaugeValue,
                        gaugeColor: gaugeColor,
                      ),
                      const SizedBox(height: 18),
                      _CrisisCard(
                        hasActiveAlert: hasActiveCrisisAlert,
                        isSending: isSendingCrisisAlert,
                        onTap: sendCrisisAlert,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: _QuickStatCard(
                              title: 'Cuestionarios',
                              value: pendingQuestionnaires.toString(),
                              subtitle: 'Pendientes',
                              icon: Icons.assignment_outlined,
                              color: Colors.deepPurple,
                              onTap: () => widget.onNavigate(1),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: _QuickStatCard(
                              title: 'Ejercicios',
                              value: pendingExercises.toString(),
                              subtitle: 'Pendientes hoy',
                              icon: Icons.directions_walk,
                              color: Colors.teal,
                              onTap: () => widget.onNavigate(2),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      const _SectionLabel(text: 'Accesos rápidos'),
                      const SizedBox(height: 16),
                      _InfoCard(
                        title: '¿Cómo te sientes hoy?',
                        subtitle: 'Registra tus síntomas del día',
                        icon: Icons.favorite_outline,
                        color: Colors.pink,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SymptomDiaryScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      _InfoCard(
                        title: 'Ejercicios',
                        subtitle: 'Ver ejercicios pendientes de hoy',
                        icon: Icons.directions_walk,
                        color: Colors.teal,
                        onTap: () => widget.onNavigate(2),
                      ),
                      const SizedBox(height: 16),
                      _InfoCard(
                        title: 'Cuestionarios',
                        subtitle: 'Completa las escalas clínicas pendientes',
                        icon: Icons.assignment_outlined,
                        color: Colors.deepPurple,
                        onTap: () => widget.onNavigate(1),
                      ),
                      const SizedBox(height: 16),
                      _InfoCard(
                        title: 'Mi progreso',
                        subtitle: 'Consulta tu constancia y adherencia',
                        icon: Icons.bar_chart,
                        color: Colors.orange,
                        onTap: () => widget.onNavigate(3),
                      ),
                      const SizedBox(height: 24),
                      const _SafetyCard(),
                      const SizedBox(height: 34),
                    ],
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
          colors: [Color(0xFFF4F7FA), Color(0xFFEAF4F7), Color(0xFFF7FBFC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: const [
          _BackgroundCircle(
            top: -120,
            right: -90,
            size: 230,
            color: Color(0x222F6F8F),
          ),
          _BackgroundCircle(
            bottom: -120,
            left: -80,
            size: 250,
            color: Color(0x205FA8A3),
          ),
          _BackgroundCircle(
            top: 260,
            left: 34,
            size: 90,
            color: Color(0x18F2A65A),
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
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final int totalPending;
  final int adherencePercent;
  final double gaugeValue;
  final Color gaugeColor;

  const _HeroCard({
    required this.totalPending,
    required this.adherencePercent,
    required this.gaugeValue,
    required this.gaugeColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: AppTheme.mainGradient,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Equilibra',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  totalPending == 0
                      ? 'Hoy no tienes pendientes'
                      : 'Hoy tienes $totalPending pendientes',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Adherencia aproximada $adherencePercent%',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          _PendingGauge(
            value: gaugeValue,
            color: gaugeColor,
            pendingCount: totalPending,
          ),
        ],
      ),
    );
  }
}

class _CrisisCard extends StatelessWidget {
  final bool hasActiveAlert;
  final bool isSending;
  final VoidCallback onTap;

  const _CrisisCard({
    required this.hasActiveAlert,
    required this.isSending,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color mainColor =
        hasActiveAlert ? const Color(0xFFB85C38) : const Color(0xFFC62828);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(26),
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: isSending ? null : onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                mainColor,
                hasActiveAlert
                    ? const Color(0xFFE08E45)
                    : const Color(0xFFE57373),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: mainColor.withOpacity(0.22),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: Colors.white.withOpacity(0.18),
                child: Icon(
                  hasActiveAlert
                      ? Icons.notifications_active_outlined
                      : Icons.warning_amber_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasActiveAlert
                          ? 'Alerta activa enviada'
                          : 'Me encuentro en crisis',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      hasActiveAlert
                          ? 'Tu médico podrá visualizar esta alerta en su panel.'
                          : 'Avisa a tu médico si presentas crisis vestibular.',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSending)
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              else
                const Icon(Icons.chevron_right, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingGauge extends StatelessWidget {
  final double value;
  final Color color;
  final int pendingCount;

  const _PendingGauge({
    required this.value,
    required this.color,
    required this.pendingCount,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      height: 112,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(112, 112),
            painter: _GaugePainter(value: value, color: color),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$pendingCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Text(
                'pend.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double value;
  final Color color;

  _GaugePainter({required this.value, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 10);

    final radius = size.width * 0.38;

    final backgroundPaint = Paint()
      ..color = Colors.white.withOpacity(0.22)
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final greenPaint = Paint()
      ..color = AppTheme.success
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final yellowPaint = Paint()
      ..color = const Color(0xFFD6B64C)
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final orangePaint = Paint()
      ..color = AppTheme.accent
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final redPaint = Paint()
      ..color = const Color(0xFFE57373)
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final needlePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    const startAngle = math.pi;
    const totalSweep = math.pi;

    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawArc(rect, startAngle, totalSweep, false, backgroundPaint);

    canvas.drawArc(rect, math.pi, math.pi * 0.25, false, greenPaint);

    canvas.drawArc(rect, math.pi * 1.27, math.pi * 0.22, false, yellowPaint);

    canvas.drawArc(rect, math.pi * 1.52, math.pi * 0.22, false, orangePaint);

    canvas.drawArc(rect, math.pi * 1.77, math.pi * 0.20, false, redPaint);

    final angle = startAngle + (totalSweep * value.clamp(0.0, 1.0));
    final needleLength = radius * 0.78;

    final needleEnd = Offset(
      center.dx + math.cos(angle) * needleLength,
      center.dy + math.sin(angle) * needleLength,
    );

    canvas.drawLine(center, needleEnd, needlePaint);

    canvas.drawCircle(center, 6, Paint()..color = color);

    canvas.drawCircle(center, 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) {
    return oldDelegate.value != value || oldDelegate.color != color;
  }
}

class _QuickStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _QuickStatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.94),
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: AppTheme.softBlue.withOpacity(0.95),
              width: 1.1,
            ),
            boxShadow: [AppTheme.cardShadow],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: color.withOpacity(0.15),
                child: Icon(icon, color: color),
              ),
              const SizedBox(height: 18),
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.textDark,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const CircleAvatar(
          backgroundColor: AppTheme.softBlue,
          child: Icon(Icons.grid_view_rounded, color: AppTheme.primary),
        ),
        const SizedBox(width: 12),
        Text(
          text,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: AppTheme.textDark,
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _InfoCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.94),
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppTheme.softBlue.withOpacity(0.95),
              width: 1.1,
            ),
            boxShadow: [AppTheme.cardShadow],
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: color.withOpacity(0.15),
                child: Icon(icon, color: color, size: 30),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppTheme.lightText),
            ],
          ),
        ),
      ),
    );
  }
}

class _SafetyCard extends StatelessWidget {
  const _SafetyCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.95),
          width: 1.1,
        ),
        boxShadow: [AppTheme.cardShadow],
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: AppTheme.softBlue,
            child: Icon(Icons.info_outline, color: AppTheme.primary),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Text(
              'Recuerda realizar tus ejercicios en un lugar seguro y seguir únicamente las indicaciones de tu médico.',
              style: TextStyle(
                color: AppTheme.textDark,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
