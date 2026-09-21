import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class ExercisesScreen extends StatefulWidget {
  const ExercisesScreen({super.key});

  @override
  State<ExercisesScreen> createState() => _ExercisesScreenState();
}

class _ExercisesScreenState extends State<ExercisesScreen> {
  bool isLoading = true;
  bool isSaving = false;

  List<dynamic> assignedExercises = [];
  List<dynamic> exerciseLogs = [];

  final Set<String> completedTodayIds = {};

  @override
  void initState() {
    super.initState();
    loadExercises();
  }

  String todayDateString() {
    final now = DateTime.now();
    final year = now.year.toString().padLeft(4, '0');
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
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

  String exerciseId(dynamic exercise) {
    return exercise['id']?.toString() ?? '';
  }

  String exerciseTitle(dynamic exercise) {
    return (exercise['exercise_name'] ??
            exercise['title'] ??
            exercise['name'] ??
            'Ejercicio')
        .toString()
        .trim();
  }

  String exerciseDescription(dynamic exercise) {
    return (exercise['instructions'] ?? exercise['description'] ?? '')
        .toString()
        .trim();
  }

  String exerciseDuration(dynamic exercise) {
    return (exercise['duration'] ?? '').toString().trim();
  }

  String exerciseFrequency(dynamic exercise) {
    return (exercise['frequency'] ?? '').toString().trim();
  }

  String exerciseVideoUrl(dynamic exercise) {
    return (exercise['video_url'] ?? '').toString().trim();
  }

  String exerciseThumbnailUrl(dynamic exercise) {
    return (exercise['thumbnail_url'] ?? '').toString().trim();
  }

  String exerciseImagePath(dynamic exercise) {
    return (exercise['image_path'] ?? '').toString().trim();
  }

  String exerciseImageUrl(dynamic exercise) {
    final rawPath = exerciseImagePath(exercise);

    if (rawPath.isEmpty) return '';

    if (rawPath.startsWith('http://') || rawPath.startsWith('https://')) {
      return rawPath;
    }

    final cleanPath = rawPath.replaceFirst(RegExp(r'^/+'), '');

    return Supabase.instance.client.storage
        .from('exercise-images')
        .getPublicUrl(cleanPath);
  }

  String normalizeExerciseTitle(String value) {
    var normalized = value.trim().toLowerCase();

    const replacements = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };

    replacements.forEach((from, to) {
      normalized = normalized.replaceAll(from, to);
    });

    return normalized.replaceAll(RegExp(r'\s+'), ' ');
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

  DateTime? logDate(dynamic log) {
    final rawLogDate = log['log_date'];
    final parsedLogDate = parseDateOnly(rawLogDate);

    if (parsedLogDate != null) {
      return parsedLogDate;
    }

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

  Future<void> loadExercises() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        assignedExercises = [];
        exerciseLogs = [];
        completedTodayIds.clear();
        isLoading = false;
      });

      return;
    }

    try {
      final assigned = await Supabase.instance.client
          .from('assigned_exercises')
          .select()
          .eq('patient_id', user.id)
          .eq('is_active', true)
          .order('created_at', ascending: false);

      List<dynamic> exerciseLibrary = [];

      try {
        exerciseLibrary = await Supabase.instance.client
            .from('exercise_library')
            .select('id, title, image_path');
      } catch (_) {
        // Las imágenes son complementarias. Si la biblioteca no pudiera
        // consultarse, los ejercicios siguen funcionando sin imagen.
        exerciseLibrary = [];
      }

      final imagePathByTitle = <String, String>{};

      for (final libraryExercise in exerciseLibrary) {
        final libraryTitle = (libraryExercise['title'] ?? '').toString().trim();
        final imagePath =
            (libraryExercise['image_path'] ?? '').toString().trim();

        if (libraryTitle.isEmpty || imagePath.isEmpty) continue;

        imagePathByTitle[normalizeExerciseTitle(libraryTitle)] = imagePath;
      }

      final assignedWithImages = assigned.map((exercise) {
        final exerciseMap = Map<String, dynamic>.from(exercise as Map);
        final currentImagePath =
            (exerciseMap['image_path'] ?? '').toString().trim();

        if (currentImagePath.isEmpty) {
          final titleKey = normalizeExerciseTitle(exerciseTitle(exerciseMap));
          final libraryImagePath = imagePathByTitle[titleKey];

          if (libraryImagePath != null && libraryImagePath.isNotEmpty) {
            exerciseMap['image_path'] = libraryImagePath;
          }
        }

        return exerciseMap;
      }).toList();

      final logs = await Supabase.instance.client
          .from('exercise_logs')
          .select()
          .eq('patient_id', user.id)
          .order('created_at', ascending: false);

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

      final completed = <String>{};

      latestLogByExerciseId.forEach((assignedId, log) {
        final status = log['status']?.toString() ?? '';

        if (status == 'COMPLETED') {
          completed.add(assignedId);
        }
      });

      final activeTodayExercises = assignedWithImages.where((exercise) {
        return isExerciseActiveToday(exercise);
      }).toList();

      if (!mounted) return;

      setState(() {
        assignedExercises = activeTodayExercises;
        exerciseLogs = logs;
        completedTodayIds
          ..clear()
          ..addAll(completed);
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar ejercicios: $error'),
        ),
      );
    }
  }

  bool wasCompletedToday(dynamic exercise) {
    final id = exerciseId(exercise);
    if (id.isEmpty) return false;

    return completedTodayIds.contains(id);
  }

  Future<void> completeExercise(dynamic exercise) async {
    if (isSaving) return;

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    final id = exerciseId(exercise);
    final title = exerciseTitle(exercise);

    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo identificar este ejercicio.'),
        ),
      );
      return;
    }

    setState(() {
      isSaving = true;
      completedTodayIds.add(id);
    });

    try {
      await Supabase.instance.client.from('exercise_logs').insert({
        'patient_id': user.id,
        'assigned_exercise_id': id,
        'exercise_name': title,
        'started_at': DateTime.now().toIso8601String(),
        'finished_at': DateTime.now().toIso8601String(),
        'log_date': todayDateString(),
        'status': 'COMPLETED',
      });

      await loadExercises();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$title marcado como realizado'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        completedTodayIds.remove(id);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  Future<void> uncompleteExercise(dynamic exercise) async {
    if (isSaving) return;

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    final id = exerciseId(exercise);
    final title = exerciseTitle(exercise);

    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo identificar este ejercicio.'),
        ),
      );
      return;
    }

    setState(() {
      isSaving = true;
      completedTodayIds.remove(id);
    });

    try {
      await Supabase.instance.client.from('exercise_logs').insert({
        'patient_id': user.id,
        'assigned_exercise_id': id,
        'exercise_name': title,
        'started_at': DateTime.now().toIso8601String(),
        'log_date': todayDateString(),
        'status': 'PENDING',
      });

      await loadExercises();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$title regresó a pendientes'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        completedTodayIds.add(id);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al desmarcar: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  String exerciseDateRangeText(dynamic exercise) {
    final startDate = exercise['start_date']?.toString();
    final endDate = exercise['end_date']?.toString();

    if ((startDate == null || startDate.isEmpty) &&
        (endDate == null || endDate.isEmpty)) {
      return '';
    }

    if (startDate != null &&
        startDate.isNotEmpty &&
        endDate != null &&
        endDate.isNotEmpty) {
      return 'Programa: $startDate al $endDate';
    }

    if (startDate != null && startDate.isNotEmpty) {
      return 'Inicio: $startDate';
    }

    return 'Termina: $endDate';
  }

  double completionProgress() {
    if (assignedExercises.isEmpty) return 0;

    final completed = assignedExercises.where(wasCompletedToday).length;

    return completed / assignedExercises.length;
  }

  void openExerciseImageViewer(String imageUrl) {
    if (imageUrl.trim().isEmpty) return;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar imagen',
      barrierColor: Colors.black.withOpacity(0.96),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return Material(
          color: Colors.black,
          child: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                  child: InteractiveViewer(
                    minScale: 0.7,
                    maxScale: 8.0,
                    boundaryMargin: const EdgeInsets.all(120),
                    panEnabled: true,
                    scaleEnabled: true,
                    child: Center(
                      child: Image.network(
                        imageUrl,
                        width: MediaQuery.of(dialogContext).size.width,
                        height: MediaQuery.of(dialogContext).size.height,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white,
                              size: 72,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void openExerciseDetail(dynamic exercise) {
    final title = exerciseTitle(exercise);
    final description = exerciseDescription(exercise);
    final duration = exerciseDuration(exercise);
    final frequency = exerciseFrequency(exercise);
    final videoUrl = exerciseVideoUrl(exercise);
    final thumbnailUrl = exerciseThumbnailUrl(exercise);
    final imageUrl = exerciseImageUrl(exercise);
    final completed = wasCompletedToday(exercise);
    final dateRange = exerciseDateRangeText(exercise);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return Container(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 18,
            bottom: MediaQuery.of(bottomSheetContext).viewInsets.bottom + 24,
          ),
          decoration: const BoxDecoration(
            color: AppTheme.background,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(30),
            ),
          ),
          child: SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: AppTheme.softBlue,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                _VideoPreview(
                  thumbnailUrl: thumbnailUrl,
                  imageUrl: imageUrl,
                  videoUrl: videoUrl,
                  large: true,
                ),
                if (imageUrl.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () => openExerciseImageViewer(imageUrl),
                      icon: const Icon(Icons.open_in_full_rounded),
                      label: const Text('Ver imagen completa'),
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textDark,
                    letterSpacing: -0.3,
                    height: 1.12,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    if (duration.isNotEmpty)
                      _ExerciseBadge(
                        icon: Icons.timer_outlined,
                        text: duration,
                      ),
                    if (frequency.isNotEmpty)
                      _ExerciseBadge(
                        icon: Icons.repeat_rounded,
                        text: frequency,
                      ),
                    if (dateRange.isNotEmpty)
                      _ExerciseBadge(
                        icon: Icons.calendar_month_outlined,
                        text: dateRange,
                      ),
                    if (videoUrl.isNotEmpty)
                      const _ExerciseBadge(
                        icon: Icons.play_circle_outline,
                        text: 'Video disponible',
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.94),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: AppTheme.softBlue.withOpacity(0.95),
                      width: 1.1,
                    ),
                  ),
                  child: Text(
                    description.isEmpty
                        ? 'Sin indicaciones registradas.'
                        : description,
                    style: const TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 15,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: isSaving
                        ? null
                        : () async {
                            Navigator.pop(bottomSheetContext);

                            if (completed) {
                              await uncompleteExercise(exercise);
                            } else {
                              await completeExercise(exercise);
                            }
                          },
                    icon: Icon(
                      completed ? Icons.undo : Icons.task_alt,
                    ),
                    label: Text(
                      completed
                          ? 'Regresar a pendientes'
                          : 'Marcar como realizado',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingExercises = assignedExercises
        .where((exercise) => !wasCompletedToday(exercise))
        .toList();

    final completedExercises = assignedExercises
        .where((exercise) => wasCompletedToday(exercise))
        .toList();

    final progress = completionProgress();

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          const _SoftBackground(),
          SafeArea(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : RefreshIndicator(
                    onRefresh: loadExercises,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                      children: [
                        const Text(
                          'Rutina vestibular',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.textDark,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          pendingExercises.isEmpty
                              ? 'No tienes ejercicios pendientes por hoy.'
                              : 'Completa los ejercicios indicados por tu médico.',
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppTheme.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _DailyProgressCard(
                          total: assignedExercises.length,
                          pending: pendingExercises.length,
                          completed: completedExercises.length,
                          progress: progress,
                        ),
                        const SizedBox(height: 24),
                        if (assignedExercises.isEmpty)
                          const _EmptyStateCard(
                            text: 'No tienes ejercicios activos para hoy.',
                            icon: Icons.fitness_center_outlined,
                          )
                        else ...[
                          const _SectionLabel(
                            text: 'Pendientes',
                            icon: Icons.pending_actions_outlined,
                          ),
                          const SizedBox(height: 12),
                          if (pendingExercises.isEmpty)
                            const _EmptyMiniCard(
                              text:
                                  'Todos los ejercicios de hoy están realizados.',
                            )
                          else
                            ...pendingExercises.map((exercise) {
                              return _ExerciseChecklistCard(
                                completed: false,
                                title: exerciseTitle(exercise),
                                duration: exerciseDuration(exercise),
                                frequency: exerciseFrequency(exercise),
                                dateRange: exerciseDateRangeText(exercise),
                                thumbnailUrl: exerciseThumbnailUrl(exercise),
                                imageUrl: exerciseImageUrl(exercise),
                                videoUrl: exerciseVideoUrl(exercise),
                                onTap: () => openExerciseDetail(exercise),
                                onCheck: () => completeExercise(exercise),
                              );
                            }),
                          const SizedBox(height: 28),
                          const _SectionLabel(
                            text: 'Realizados hoy',
                            icon: Icons.check_circle_outline,
                          ),
                          const SizedBox(height: 12),
                          if (completedExercises.isEmpty)
                            const _EmptyMiniCard(
                              text:
                                  'Aún no has marcado ejercicios como realizados.',
                            )
                          else
                            ...completedExercises.map((exercise) {
                              return _ExerciseChecklistCard(
                                completed: true,
                                title: exerciseTitle(exercise),
                                duration: exerciseDuration(exercise),
                                frequency: exerciseFrequency(exercise),
                                dateRange: exerciseDateRangeText(exercise),
                                thumbnailUrl: exerciseThumbnailUrl(exercise),
                                imageUrl: exerciseImageUrl(exercise),
                                videoUrl: exerciseVideoUrl(exercise),
                                onTap: () => openExerciseDetail(exercise),
                                onCheck: () => uncompleteExercise(exercise),
                              );
                            }),
                        ],
                        const SizedBox(height: 40),
                      ],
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
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _DailyProgressCard extends StatelessWidget {
  final int total;
  final int pending;
  final int completed;
  final double progress;

  const _DailyProgressCard({
    required this.total,
    required this.pending,
    required this.completed,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppTheme.mainGradient,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.18),
            blurRadius: 20,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.white24,
                child: Icon(
                  Icons.directions_walk_outlined,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Avance de hoy',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: Colors.white24,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '$percent% completado',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ProgressBadge(
                text: '$total activos',
              ),
              _ProgressBadge(
                text: '$pending pendientes',
              ),
              _ProgressBadge(
                text: '$completed realizados',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressBadge extends StatelessWidget {
  final String text;

  const _ProgressBadge({
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ExerciseChecklistCard extends StatelessWidget {
  final bool completed;
  final String title;
  final String duration;
  final String frequency;
  final String dateRange;
  final String thumbnailUrl;
  final String imageUrl;
  final String videoUrl;
  final VoidCallback onTap;
  final VoidCallback onCheck;

  const _ExerciseChecklistCard({
    required this.completed,
    required this.title,
    required this.duration,
    required this.frequency,
    required this.dateRange,
    required this.thumbnailUrl,
    required this.imageUrl,
    required this.videoUrl,
    required this.onTap,
    required this.onCheck,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: completed ? 0.66 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.94),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: completed
                ? AppTheme.success.withOpacity(0.35)
                : AppTheme.softBlue.withOpacity(0.95),
            width: 1.1,
          ),
          boxShadow: [
            AppTheme.cardShadow,
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onCheck,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 35,
                    height: 35,
                    decoration: BoxDecoration(
                      color: completed ? AppTheme.success : Colors.white,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color:
                            completed ? AppTheme.success : AppTheme.lightText,
                        width: 2,
                      ),
                    ),
                    child: completed
                        ? const Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 22,
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 2,
                      horizontal: 4,
                    ),
                    child: Row(
                      children: [
                        _VideoPreview(
                          thumbnailUrl: thumbnailUrl,
                          imageUrl: imageUrl,
                          videoUrl: videoUrl,
                          large: false,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: completed
                                      ? AppTheme.textMuted
                                      : AppTheme.textDark,
                                  height: 1.18,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                frequency.isNotEmpty
                                    ? frequency
                                    : 'Sin frecuencia registrada',
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (duration.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  duration,
                                  style: const TextStyle(
                                    color: AppTheme.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                              if (dateRange.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  dateRange,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          completed ? Icons.undo : Icons.chevron_right,
                          color:
                              completed ? AppTheme.success : AppTheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoPreview extends StatelessWidget {
  final String thumbnailUrl;
  final String imageUrl;
  final String videoUrl;
  final bool large;

  const _VideoPreview({
    required this.thumbnailUrl,
    required this.imageUrl,
    required this.videoUrl,
    required this.large,
  });

  void _openImageViewer(BuildContext context, String url) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.92),
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          backgroundColor: Colors.transparent,
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 6.0,
                  boundaryMargin: const EdgeInsets.all(80),
                  child: Center(
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white,
                            size: 72,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Material(
                  color: Colors.black54,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasVideo = videoUrl.isNotEmpty;
    final displayImageUrl = thumbnailUrl.isNotEmpty ? thumbnailUrl : imageUrl;
    final hasImage = displayImageUrl.isNotEmpty;
    final isExerciseImage = thumbnailUrl.isEmpty && imageUrl.isNotEmpty;

    final height = large ? (isExerciseImage ? 380.0 : 170.0) : 78.0;

    Widget preview = ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: large ? double.infinity : 78,
        height: height,
        color: isExerciseImage ? Colors.white : AppTheme.softBlue,
        child: Stack(
          fit: StackFit.expand,
          alignment: Alignment.center,
          children: [
            if (hasImage)
              Image.network(
                displayImageUrl,
                fit: large && isExerciseImage ? BoxFit.contain : BoxFit.cover,
                filterQuality: FilterQuality.high,
                errorBuilder: (context, error, stackTrace) {
                  return Center(
                    child: Icon(
                      hasVideo
                          ? Icons.play_circle_fill
                          : Icons.fitness_center_outlined,
                      color: AppTheme.primary.withOpacity(0.8),
                      size: large ? 64 : 38,
                    ),
                  );
                },
              )
            else
              Center(
                child: Icon(
                  hasVideo
                      ? Icons.play_circle_fill
                      : Icons.fitness_center_outlined,
                  color: AppTheme.primary.withOpacity(0.8),
                  size: large ? 64 : 38,
                ),
              ),
            if (hasImage && hasVideo)
              Container(
                color: Colors.black.withOpacity(0.18),
              ),
            if (hasImage && hasVideo)
              Center(
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: large ? 64 : 38,
                ),
              ),
            if (large && hasImage)
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.50),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.zoom_in_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (large && hasImage) {
      preview = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _openImageViewer(context, displayImageUrl),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: preview,
        ),
      );
    }

    return preview;
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final IconData icon;

  const _SectionLabel({
    required this.text,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          backgroundColor: AppTheme.softBlue,
          child: Icon(
            icon,
            color: AppTheme.primary,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          text,
          style: const TextStyle(
            color: AppTheme.textDark,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _EmptyMiniCard extends StatelessWidget {
  final String text;

  const _EmptyMiniCard({
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.95),
          width: 1.1,
        ),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppTheme.textMuted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  final String text;
  final IconData icon;

  const _EmptyStateCard({
    required this.text,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.90),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          AppTheme.cardShadow,
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppTheme.softBlue,
            child: Icon(
              icon,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseBadge extends StatelessWidget {
  final IconData icon;
  final String text;

  const _ExerciseBadge({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: AppTheme.softBlue,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 18,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
