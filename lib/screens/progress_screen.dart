import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  bool isLoading = true;

  List<dynamic> exerciseLogs = [];
  List<dynamic> assignedExercises = [];

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      setState(() {
        isLoading = false;
      });
      return;
    }

    final userId = user.id;

    try {
      final logs = await Supabase.instance.client
          .from('exercise_logs')
          .select()
          .eq('patient_id', userId)
          .order('created_at', ascending: false);

      final assigned = await Supabase.instance.client
          .from('assigned_exercises')
          .select()
          .eq('patient_id', userId)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        exerciseLogs = logs;
        assignedExercises = assigned;
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        exerciseLogs = [];
        assignedExercises = [];
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar progreso: $error'),
        ),
      );
    }
  }

  DateTime todayDateOnly() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime? parseDateOnly(dynamic value) {
    if (value == null) return null;

    final text = value.toString().trim();
    if (text.isEmpty) return null;

    final parsed = DateTime.tryParse(text);
    if (parsed == null) return null;

    final local = parsed.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  int inclusiveDaysBetween(DateTime start, DateTime end) {
    final startOnly = DateTime(start.year, start.month, start.day);
    final endOnly = DateTime(end.year, end.month, end.day);

    final difference = endOnly.difference(startOnly).inDays;

    if (difference < 0) return 0;

    return difference + 1;
  }

  bool isAssignedExerciseActive(dynamic exercise) {
    final isActiveValue = exercise['is_active'];

    if (isActiveValue == false) return false;

    final today = todayDateOnly();

    final startDate = parseDateOnly(exercise['start_date']);
    final endDate = parseDateOnly(exercise['end_date']);

    if (startDate != null && today.isBefore(startDate)) return false;
    if (endDate != null && today.isAfter(endDate)) return false;

    return true;
  }

  int parseTimesPerDay(dynamic exercise) {
    final possibleNumericFields = [
      exercise['times_per_day'],
      exercise['daily_frequency'],
      exercise['frequency_per_day'],
      exercise['sessions_per_day'],
    ];

    for (final value in possibleNumericFields) {
      if (value == null) continue;

      if (value is int && value > 0) return value;
      if (value is double && value > 0) return value.round();

      final parsed = int.tryParse(value.toString().trim());
      if (parsed != null && parsed > 0) return parsed;
    }

    final text = [
      exercise['frequency'],
      exercise['frecuencia'],
      exercise['assigned_frequency'],
      exercise['custom_frequency'],
    ]
        .where((value) => value != null)
        .map((value) => value.toString().toLowerCase())
        .join(' ');

    if (text.trim().isEmpty) return 1;

    final numberMatch = RegExp(r'(\d+)').firstMatch(text);
    if (numberMatch != null) {
      final parsed = int.tryParse(numberMatch.group(1) ?? '');
      if (parsed != null && parsed > 0) return parsed;
    }

    final wordNumbers = <String, int>{
      'una': 1,
      'uno': 1,
      'un': 1,
      'dos': 2,
      'tres': 3,
      'cuatro': 4,
      'cinco': 5,
      'seis': 6,
      'siete': 7,
      'ocho': 8,
      'nueve': 9,
      'diez': 10,
    };

    for (final entry in wordNumbers.entries) {
      if (text.contains(entry.key)) return entry.value;
    }

    return 1;
  }

  int expectedActivitiesForExercise(dynamic exercise) {
    final today = todayDateOnly();

    final startDate = parseDateOnly(exercise['start_date']) ??
        parseDateOnly(exercise['created_at']) ??
        today;

    final endDate = parseDateOnly(exercise['end_date']);

    final effectiveEnd =
        endDate == null || endDate.isAfter(today) ? today : endDate;

    if (effectiveEnd.isBefore(startDate)) return 0;

    final daysElapsed = inclusiveDaysBetween(startDate, effectiveEnd);
    final timesPerDay = parseTimesPerDay(exercise);

    return daysElapsed * timesPerDay;
  }

  int get expectedActivities {
    int total = 0;

    for (final exercise in assignedExercises) {
      if (!isAssignedExerciseRelevantForProgress(exercise)) continue;
      total += expectedActivitiesForExercise(exercise);
    }

    return total;
  }

  bool isAssignedExerciseRelevantForProgress(dynamic exercise) {
    final isActiveValue = exercise['is_active'];

    if (isActiveValue == false) return false;

    final startDate = parseDateOnly(exercise['start_date']) ??
        parseDateOnly(exercise['created_at']) ??
        todayDateOnly();

    final today = todayDateOnly();

    if (startDate.isAfter(today)) return false;

    return true;
  }

  int get completedActivities {
    return exerciseLogs.where((log) {
      final status = log['status']?.toString().toUpperCase() ?? '';
      return status == 'COMPLETED';
    }).length;
  }

  int get activeAssignedCount {
    return assignedExercises.where(isAssignedExerciseActive).length;
  }

  double get completionPercent {
    final expected = expectedActivities;

    if (expected <= 0) return 0;

    final percent = completedActivities / expected;

    if (percent > 1) return 1;
    if (percent < 0) return 0;

    return percent;
  }

  int get completionPercentNumber {
    return (completionPercent * 100).round();
  }

  int get completedThisWeek {
    final now = DateTime.now();
    final sevenDaysAgo = now.subtract(const Duration(days: 7));

    return exerciseLogs.where((log) {
      final status = log['status']?.toString().toUpperCase() ?? '';
      if (status != 'COMPLETED') return false;

      final dateText = log['created_at'];
      if (dateText == null) return false;

      final date = DateTime.tryParse(dateText.toString());
      if (date == null) return false;

      return date.isAfter(sevenDaysAgo);
    }).length;
  }

  String get lastSessionText {
    if (exerciseLogs.isEmpty) return 'Sin sesiones';

    final completedLogs = exerciseLogs.where((log) {
      final status = log['status']?.toString().toUpperCase() ?? '';
      return status == 'COMPLETED';
    }).toList();

    final source =
        completedLogs.isNotEmpty ? completedLogs.first : exerciseLogs.first;

    final dateText = source['created_at'];
    if (dateText == null) return 'Sin fecha';

    final date = DateTime.tryParse(dateText.toString());
    if (date == null) return 'Sin fecha';

    final local = date.toLocal();

    return '${local.day}/${local.month}/${local.year}';
  }

  String get motivationalMessage {
    if (assignedExercises.isEmpty) {
      return 'Cuando tu médico te asigne ejercicios, podrás ver aquí tu avance.';
    }

    if (expectedActivities <= 0) {
      return 'Tus ejercicios aún no inician o no tienen actividades esperadas para hoy.';
    }

    if (completionPercentNumber >= 80) {
      return 'Excelente constancia. Tu apego a los ejercicios va muy bien.';
    }

    if (completionPercentNumber >= 50) {
      return 'Vas a la mitad o más. Sigue así, cada sesión cuenta.';
    }

    if (completedActivities > 0) {
      return 'Ya empezaste. Lo importante es mantener el ritmo día con día.';
    }

    return 'Aún no has registrado ejercicios realizados. Puedes empezar hoy.';
  }

  String readableStatus(String? status) {
    switch (status?.toUpperCase()) {
      case 'COMPLETED':
        return 'Realizado';
      case 'PENDING':
        return 'Pendiente';
      case 'SKIPPED':
        return 'No realizado';
      default:
        return 'Registrado';
    }
  }

  String readableDate(dynamic dateText) {
    if (dateText == null) return '';

    final date = DateTime.tryParse(dateText.toString());
    if (date == null) return '';

    final local = date.toLocal();

    return '${local.day}/${local.month}/${local.year}';
  }

  String readableExerciseName(dynamic log) {
    final possibleFields = [
      log['exercise_name'],
      log['title'],
      log['name'],
    ];

    for (final value in possibleFields) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }

    final assignedExerciseId = log['assigned_exercise_id']?.toString() ?? '';

    if (assignedExerciseId.isNotEmpty) {
      for (final exercise in assignedExercises) {
        final exerciseId = exercise['id']?.toString() ?? '';
        if (exerciseId == assignedExerciseId) {
          final title = exercise['exercise_name']?.toString().trim() ??
              exercise['title']?.toString().trim() ??
              exercise['name']?.toString().trim() ??
              '';

          if (title.isNotEmpty) return title;
        }
      }
    }

    return 'Ejercicio';
  }

  String progressDetailText() {
    final expected = expectedActivities;

    if (expected <= 0) {
      if (activeAssignedCount > 0) {
        return '$activeAssignedCount ejercicio(s) activo(s), sin actividades esperadas aún';
      }

      return 'Sin actividades esperadas todavía';
    }

    return '$completedActivities de $expected actividades realizadas';
  }

  String expectedSubtitleText() {
    final activeText = activeAssignedCount == 1
        ? '1 ejercicio activo'
        : '$activeAssignedCount ejercicios activos';

    final expected = expectedActivities;

    if (expected <= 0) return activeText;

    return '$activeText · $expected actividades esperadas';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Mi progreso'),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: loadData,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Text(
                    'Mi constancia',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Visualiza tu avance y apego a los ejercicios indicados.',
                    style: TextStyle(
                      fontSize: 16,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _ProgressHeroCard(
                    percent: completionPercent,
                    percentNumber: completionPercentNumber,
                    progressText: progressDetailText(),
                    expectedText: expectedSubtitleText(),
                    message: motivationalMessage,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryCard(
                          title: 'Esta semana',
                          value: '$completedThisWeek',
                          icon: Icons.calendar_month_outlined,
                          background: AppTheme.softGreen,
                          iconColor: AppTheme.success,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SummaryCard(
                          title: 'Última sesión',
                          value: lastSessionText,
                          icon: Icons.access_time,
                          background: AppTheme.softOrange,
                          iconColor: AppTheme.accent,
                          smallValue: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Historial de ejercicios',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (exerciseLogs.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Aún no hay ejercicios registrados.',
                        style: TextStyle(color: AppTheme.textMuted),
                      ),
                    )
                  else
                    ...exerciseLogs.map((log) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            const CircleAvatar(
                              backgroundColor: AppTheme.softBlue,
                              child: Icon(
                                Icons.directions_walk,
                                color: AppTheme.primary,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    readableExerciseName(log),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    readableStatus(
                                      log['status']?.toString(),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    readableDate(log['created_at']),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

class _ProgressHeroCard extends StatelessWidget {
  final double percent;
  final int percentNumber;
  final String progressText;
  final String expectedText;
  final String message;

  const _ProgressHeroCard({
    required this.percent,
    required this.percentNumber,
    required this.progressText,
    required this.expectedText,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AppTheme.primary,
            AppTheme.secondary,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'Avance general',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                height: 145,
                width: 145,
                child: CircularProgressIndicator(
                  value: percent,
                  strokeWidth: 14,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppTheme.accent,
                  ),
                ),
              ),
              Column(
                children: [
                  Text(
                    '$percentNumber%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text(
                    'completado',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            progressText,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            expectedText,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color background;
  final Color iconColor;
  final bool smallValue;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.background,
    required this.iconColor,
    this.smallValue = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          CircleAvatar(
            backgroundColor: background,
            child: Icon(
              icon,
              color: iconColor,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: smallValue ? 15 : 26,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
