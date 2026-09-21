import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class AssignExerciseScreen extends StatefulWidget {
  final String patientId;
  final String patientName;

  const AssignExerciseScreen({
    super.key,
    required this.patientId,
    required this.patientName,
  });

  @override
  State<AssignExerciseScreen> createState() => _AssignExerciseScreenState();
}

class _AssignExerciseScreenState extends State<AssignExerciseScreen> {
  bool isLoading = true;
  bool isSaving = false;

  List<dynamic> exerciseLibrary = [];

  @override
  void initState() {
    super.initState();
    loadExerciseLibrary();
  }

  bool get canManageExerciseMedia {
    final email =
        Supabase.instance.client.auth.currentUser?.email?.toLowerCase().trim();

    return email == 'aof.benavides@gmail.com';
  }

  String? get currentUserId {
    return Supabase.instance.client.auth.currentUser?.id;
  }

  String normalizeText(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  String formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  String cleanText(dynamic value) {
    return value?.toString().trim() ?? '';
  }

  String cleanUrl(dynamic value) {
    final text = cleanText(value);

    if (text.isEmpty) return '';
    if (text.startsWith('http://') || text.startsWith('https://')) return text;

    return text;
  }

  String exerciseVideoUrl(dynamic exercise) {
    return cleanUrl(exercise['video_url']);
  }

  String exerciseThumbnailUrl(dynamic exercise) {
    return cleanUrl(exercise['thumbnail_url']);
  }

  String sanitizeFileSegment(String value) {
    final normalized = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[áàäâ]'), 'a')
        .replaceAll(RegExp(r'[éèëê]'), 'e')
        .replaceAll(RegExp(r'[íìïî]'), 'i')
        .replaceAll(RegExp(r'[óòöô]'), 'o')
        .replaceAll(RegExp(r'[úùüû]'), 'u')
        .replaceAll('ñ', 'n')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');

    if (normalized.isEmpty) return 'ejercicio';

    return normalized;
  }

  String contentTypeForFile({
    required String extension,
    required bool isVideo,
  }) {
    final ext = extension.toLowerCase();

    if (isVideo) {
      if (ext == 'mov') return 'video/quicktime';
      if (ext == 'webm') return 'video/webm';
      if (ext == 'm4v') return 'video/x-m4v';
      return 'video/mp4';
    }

    if (ext == 'jpg' || ext == 'jpeg') return 'image/jpeg';
    if (ext == 'webp') return 'image/webp';
    if (ext == 'gif') return 'image/gif';
    return 'image/png';
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  Future<String?> pickAndUploadExerciseMedia({
    required bool isVideo,
    required String exerciseTitle,
  }) async {
    if (!canManageExerciseMedia) {
      showMessage('Solo la cuenta administradora puede subir archivos.');
      return null;
    }

    try {
      final result = await FilePicker.platform.pickFiles(
        type: isVideo ? FileType.video : FileType.image,
        allowMultiple: false,
        withData: true,
      );

      if (result == null || result.files.isEmpty) return null;

      final file = result.files.single;
      final bytes = file.bytes;

      if (bytes == null) {
        showMessage('No se pudo leer el archivo seleccionado.');
        return null;
      }

      final extension = (file.extension ?? (isVideo ? 'mp4' : 'png'))
          .toLowerCase()
          .replaceAll('.', '');

      final safeTitle = sanitizeFileSegment(exerciseTitle);
      final folder = isVideo ? 'videos' : 'images';
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final path = '$folder/${timestamp}_$safeTitle.$extension';

      await Supabase.instance.client.storage
          .from('exercise-media')
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: contentTypeForFile(
                extension: extension,
                isVideo: isVideo,
              ),
              upsert: false,
            ),
          );

      final publicUrl = Supabase.instance.client.storage
          .from('exercise-media')
          .getPublicUrl(path);

      showMessage(isVideo ? 'Video subido.' : 'Imagen subida.');

      return publicUrl;
    } catch (error) {
      showMessage('No se pudo subir el archivo: $error');
      return null;
    }
  }

  Future<void> loadExerciseLibrary() async {
    try {
      final response = await Supabase.instance.client
          .from('exercise_library')
          .select()
          .eq('is_active', true)
          .order('title');

      if (!mounted) return;

      setState(() {
        exerciseLibrary = response;
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      showMessage('Error al cargar biblioteca de ejercicios: $error');
    }
  }

  Future<void> saveExerciseLibraryData({
    required Map<String, dynamic> extendedData,
    required Map<String, dynamic> fallbackData,
  }) async {
    try {
      await Supabase.instance.client
          .from('exercise_library')
          .insert(extendedData);
    } catch (_) {
      await Supabase.instance.client
          .from('exercise_library')
          .insert(fallbackData);
    }
  }

  Future<void> saveAssignedExerciseData({
    required dynamic existingAssignment,
    required Map<String, dynamic> extendedData,
    required Map<String, dynamic> fallbackData,
  }) async {
    try {
      if (existingAssignment != null) {
        await Supabase.instance.client
            .from('assigned_exercises')
            .update(extendedData)
            .eq('id', existingAssignment['id']);
      } else {
        await Supabase.instance.client
            .from('assigned_exercises')
            .insert(extendedData);
      }
    } catch (_) {
      if (existingAssignment != null) {
        await Supabase.instance.client
            .from('assigned_exercises')
            .update(fallbackData)
            .eq('id', existingAssignment['id']);
      } else {
        await Supabase.instance.client
            .from('assigned_exercises')
            .insert(fallbackData);
      }
    }
  }

  Future<void> assignExercise(dynamic exercise) async {
    final titleController = TextEditingController(
      text: cleanText(exercise['title']),
    );

    final descriptionController = TextEditingController(
      text: cleanText(exercise['description']),
    );

    final frequencyController = TextEditingController(
      text: cleanText(exercise['frequency']),
    );

    final durationController = TextEditingController(
      text: cleanText(exercise['duration']),
    );

    final videoUrlController = TextEditingController(
      text: exerciseVideoUrl(exercise),
    );

    final thumbnailUrlController = TextEditingController(
      text: exerciseThumbnailUrl(exercise),
    );

    final programDaysController = TextEditingController(text: '14');

    DateTime selectedStartDate = DateTime.now();

    try {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (bottomSheetContext) {
          return StatefulBuilder(
            builder: (context, setModalState) {
              int getProgramDays() {
                final value = int.tryParse(programDaysController.text.trim());
                if (value == null || value <= 0) return 1;

                return value;
              }

              DateTime getEndDate() {
                return selectedStartDate.add(
                  Duration(days: getProgramDays() - 1),
                );
              }

              Future<void> pickStartDate() async {
                final pickedDate = await showDatePicker(
                  context: context,
                  initialDate: selectedStartDate,
                  firstDate: DateTime.now().subtract(
                    const Duration(days: 365),
                  ),
                  lastDate: DateTime.now().add(
                    const Duration(days: 365 * 5),
                  ),
                );

                if (pickedDate == null) return;

                setModalState(() {
                  selectedStartDate = pickedDate;
                });
              }

              Future<void> uploadVideo() async {
                final url = await pickAndUploadExerciseMedia(
                  isVideo: true,
                  exerciseTitle: titleController.text.trim(),
                );

                if (url == null) return;

                setModalState(() {
                  videoUrlController.text = url;
                });
              }

              Future<void> uploadImage() async {
                final url = await pickAndUploadExerciseMedia(
                  isVideo: false,
                  exerciseTitle: titleController.text.trim(),
                );

                if (url == null) return;

                setModalState(() {
                  thumbnailUrlController.text = url;
                });
              }

              Future<void> saveAssignment() async {
                final title = titleController.text.trim();
                final description = descriptionController.text.trim();
                final frequency = frequencyController.text.trim();
                final duration = durationController.text.trim();
                final videoUrl = videoUrlController.text.trim();
                final thumbnailUrl = thumbnailUrlController.text.trim();
                final programDays = getProgramDays();

                if (title.isEmpty) {
                  showMessage('Escribe el nombre del ejercicio.');
                  return;
                }

                if (programDays <= 0) {
                  showMessage('La duración del programa debe ser válida.');
                  return;
                }

                setModalState(() {
                  isSaving = true;
                });

                try {
                  final normalizedNewTitle = normalizeText(title);

                  final existingAssignments = await Supabase.instance.client
                      .from('assigned_exercises')
                      .select('id, exercise_name, title')
                      .eq('patient_id', widget.patientId);

                  dynamic existingAssignment;

                  for (final assignment in existingAssignments) {
                    final existingExerciseName = normalizeText(
                      (assignment['exercise_name'] ?? '').toString(),
                    );

                    final existingTitle = normalizeText(
                      (assignment['title'] ?? '').toString(),
                    );

                    if (existingExerciseName == normalizedNewTitle ||
                        existingTitle == normalizedNewTitle) {
                      existingAssignment = assignment;
                      break;
                    }
                  }

                  final startDate = selectedStartDate;
                  final endDate = getEndDate();

                  final fallbackAssignmentData = {
                    'patient_id': widget.patientId,
                    'exercise_name': title,
                    'title': title,
                    'instructions': description,
                    'description': description,
                    'frequency': frequency,
                    'duration': duration,
                    'start_date': formatDate(startDate),
                    'end_date': formatDate(endDate),
                    'is_active': true,
                    'updated_at': DateTime.now().toIso8601String(),
                  };

                  final extendedAssignmentData = {
                    ...fallbackAssignmentData,
                    'video_url': videoUrl.isEmpty ? null : videoUrl,
                    'thumbnail_url': thumbnailUrl.isEmpty ? null : thumbnailUrl,
                  };

                  await saveAssignedExerciseData(
                    existingAssignment: existingAssignment,
                    extendedData: extendedAssignmentData,
                    fallbackData: fallbackAssignmentData,
                  );

                  if (!mounted) return;

                  Navigator.pop(bottomSheetContext);
                  Navigator.pop(context, true);
                } catch (error) {
                  if (!mounted) return;

                  setModalState(() {
                    isSaving = false;
                  });

                  showMessage('Error al asignar ejercicio: $error');
                }
              }

              final currentThumbnail = thumbnailUrlController.text.trim();
              final currentVideo = videoUrlController.text.trim();

              return Container(
                padding: EdgeInsets.only(
                  left: 24,
                  right: 24,
                  top: 18,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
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
                      const _SheetHandle(),
                      const Text(
                        'Individualizar ejercicio',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.textDark,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Define las indicaciones y el periodo durante el cual el paciente deberá realizarlo.',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppTheme.textMuted,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 20),
                      _VideoPreview(
                        thumbnailUrl: currentThumbnail,
                        videoUrl: currentVideo,
                        large: true,
                      ),
                      if (canManageExerciseMedia) ...[
                        const SizedBox(height: 14),
                        _MediaUploadPanel(
                          videoUrl: currentVideo,
                          thumbnailUrl: currentThumbnail,
                          onUploadVideo: uploadVideo,
                          onUploadImage: uploadImage,
                          onClearVideo: () {
                            setModalState(() {
                              videoUrlController.clear();
                            });
                          },
                          onClearImage: () {
                            setModalState(() {
                              thumbnailUrlController.clear();
                            });
                          },
                        ),
                      ],
                      const SizedBox(height: 20),
                      _InputCard(
                        controller: titleController,
                        label: 'Nombre del ejercicio',
                        icon: Icons.fitness_center_outlined,
                        textInputAction: TextInputAction.next,
                        onSubmitted: (_) {
                          FocusScope.of(context).nextFocus();
                        },
                      ),
                      const SizedBox(height: 14),
                      _InputCard(
                        controller: descriptionController,
                        label: 'Indicaciones',
                        icon: Icons.description_outlined,
                        maxLines: 6,
                        textInputAction: TextInputAction.newline,
                      ),
                      const SizedBox(height: 14),
                      _InputCard(
                        controller: frequencyController,
                        label: 'Frecuencia',
                        icon: Icons.repeat_rounded,
                        textInputAction: TextInputAction.next,
                        onSubmitted: (_) {
                          FocusScope.of(context).nextFocus();
                        },
                      ),
                      const SizedBox(height: 14),
                      _InputCard(
                        controller: durationController,
                        label: 'Duración por sesión',
                        icon: Icons.timer_outlined,
                        textInputAction: TextInputAction.next,
                        onSubmitted: (_) {
                          FocusScope.of(context).nextFocus();
                        },
                      ),
                      const SizedBox(height: 14),
                      _InputCard(
                        controller: programDaysController,
                        label: 'Días que deberá realizarlo',
                        icon: Icons.calendar_month_outlined,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        onChanged: (_) {
                          setModalState(() {});
                        },
                        onSubmitted: (_) {
                          if (!isSaving) {
                            saveAssignment();
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      _DateCard(
                        label: 'Fecha de inicio',
                        value: formatDate(selectedStartDate),
                        icon: Icons.today_outlined,
                        onTap: pickStartDate,
                      ),
                      const SizedBox(height: 14),
                      _ReadOnlyInfoCard(
                        icon: Icons.event_available_outlined,
                        title: 'Fecha estimada de término',
                        value: formatDate(getEndDate()),
                      ),
                      const SizedBox(height: 18),
                      _ReadOnlyInfoCard(
                        icon: Icons.info_outline_rounded,
                        title: 'Seguimiento diario',
                        value:
                            'El ejercicio aparecerá como pendiente cada día dentro del periodo asignado, hasta que el paciente lo marque como realizado.',
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 54,
                        child: FilledButton.icon(
                          icon: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check),
                          label: Text(
                            isSaving ? 'Guardando...' : 'Asignar al paciente',
                          ),
                          onPressed: isSaving ? null : saveAssignment,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      titleController.dispose();
      descriptionController.dispose();
      frequencyController.dispose();
      durationController.dispose();
      videoUrlController.dispose();
      thumbnailUrlController.dispose();
      programDaysController.dispose();

      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  Future<void> createNewExercise() async {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    final frequencyController = TextEditingController();
    final durationController = TextEditingController();
    final videoUrlController = TextEditingController();
    final thumbnailUrlController = TextEditingController();

    bool isCreating = false;

    try {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (bottomSheetContext) {
          return StatefulBuilder(
            builder: (context, setModalState) {
              Future<void> uploadVideo() async {
                final url = await pickAndUploadExerciseMedia(
                  isVideo: true,
                  exerciseTitle: titleController.text.trim(),
                );

                if (url == null) return;

                setModalState(() {
                  videoUrlController.text = url;
                });
              }

              Future<void> uploadImage() async {
                final url = await pickAndUploadExerciseMedia(
                  isVideo: false,
                  exerciseTitle: titleController.text.trim(),
                );

                if (url == null) return;

                setModalState(() {
                  thumbnailUrlController.text = url;
                });
              }

              Future<void> saveNewExercise() async {
                final title = titleController.text.trim();
                final description = descriptionController.text.trim();
                final frequency = frequencyController.text.trim();
                final duration = durationController.text.trim();
                final videoUrl = videoUrlController.text.trim();
                final thumbnailUrl = thumbnailUrlController.text.trim();

                if (title.isEmpty) {
                  showMessage('Escribe el nombre del ejercicio.');
                  return;
                }

                final userId = currentUserId;

                if (userId == null || userId.isEmpty) {
                  showMessage('No se encontró la sesión del médico.');
                  return;
                }

                setModalState(() {
                  isCreating = true;
                });

                try {
                  final fallbackExerciseData = {
                    'title': title,
                    'description': description,
                    'frequency': frequency,
                    'duration': duration,
                    'is_global': false,
                    'created_by_doctor_id': userId,
                    'is_active': true,
                  };

                  final extendedExerciseData = {
                    ...fallbackExerciseData,
                    'video_url': videoUrl.isEmpty ? null : videoUrl,
                    'thumbnail_url': thumbnailUrl.isEmpty ? null : thumbnailUrl,
                  };

                  await saveExerciseLibraryData(
                    extendedData: extendedExerciseData,
                    fallbackData: fallbackExerciseData,
                  );

                  if (!mounted) return;

                  Navigator.pop(bottomSheetContext);
                  loadExerciseLibrary();
                } catch (error) {
                  if (!mounted) return;

                  setModalState(() {
                    isCreating = false;
                  });

                  showMessage('Error al guardar ejercicio: $error');
                }
              }

              final currentThumbnail = thumbnailUrlController.text.trim();
              final currentVideo = videoUrlController.text.trim();

              return Container(
                padding: EdgeInsets.only(
                  left: 24,
                  right: 24,
                  top: 18,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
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
                      const _SheetHandle(),
                      const Text(
                        'Crear ejercicio nuevo',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.textDark,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Guárdalo en tu biblioteca para usarlo después con otros pacientes.',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppTheme.textMuted,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 20),
                      _VideoPreview(
                        thumbnailUrl: currentThumbnail,
                        videoUrl: currentVideo,
                        large: true,
                      ),
                      if (canManageExerciseMedia) ...[
                        const SizedBox(height: 14),
                        _MediaUploadPanel(
                          videoUrl: currentVideo,
                          thumbnailUrl: currentThumbnail,
                          onUploadVideo: uploadVideo,
                          onUploadImage: uploadImage,
                          onClearVideo: () {
                            setModalState(() {
                              videoUrlController.clear();
                            });
                          },
                          onClearImage: () {
                            setModalState(() {
                              thumbnailUrlController.clear();
                            });
                          },
                        ),
                      ],
                      const SizedBox(height: 20),
                      _InputCard(
                        controller: titleController,
                        label: 'Nombre del ejercicio',
                        icon: Icons.fitness_center_outlined,
                        textInputAction: TextInputAction.next,
                        onSubmitted: (_) {
                          FocusScope.of(context).nextFocus();
                        },
                      ),
                      const SizedBox(height: 14),
                      _InputCard(
                        controller: descriptionController,
                        label: 'Indicaciones',
                        icon: Icons.description_outlined,
                        maxLines: 6,
                        textInputAction: TextInputAction.newline,
                      ),
                      const SizedBox(height: 14),
                      _InputCard(
                        controller: frequencyController,
                        label: 'Frecuencia sugerida',
                        icon: Icons.repeat_rounded,
                        textInputAction: TextInputAction.next,
                        onSubmitted: (_) {
                          FocusScope.of(context).nextFocus();
                        },
                      ),
                      const SizedBox(height: 14),
                      _InputCard(
                        controller: durationController,
                        label: 'Duración sugerida',
                        icon: Icons.timer_outlined,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) {
                          if (!isCreating) {
                            saveNewExercise();
                          }
                        },
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 54,
                        child: FilledButton.icon(
                          icon: isCreating
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save_outlined),
                          label: Text(
                            isCreating
                                ? 'Guardando...'
                                : 'Guardar en biblioteca',
                          ),
                          onPressed: isCreating ? null : saveNewExercise,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      titleController.dispose();
      descriptionController.dispose();
      frequencyController.dispose();
      durationController.dispose();
      videoUrlController.dispose();
      thumbnailUrlController.dispose();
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
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : Column(
                    children: [
                      _TopBar(
                        patientName: widget.patientName,
                        onBack: () => Navigator.pop(context),
                        onNewExercise: createNewExercise,
                      ),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: loadExerciseLibrary,
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                            children: [
                              const Text(
                                'Biblioteca de ejercicios',
                                style: TextStyle(
                                  color: AppTheme.textDark,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Selecciona un ejercicio e individualiza las indicaciones antes de asignarlo.',
                                style: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 18),
                              if (exerciseLibrary.isEmpty)
                                const _EmptyStateCard()
                              else
                                ...exerciseLibrary.map((exercise) {
                                  final title = cleanText(exercise['title']);
                                  final description = cleanText(
                                    exercise['description'],
                                  );
                                  final frequency = cleanText(
                                    exercise['frequency'],
                                  );
                                  final duration = cleanText(
                                    exercise['duration'],
                                  );
                                  final videoUrl = exerciseVideoUrl(exercise);
                                  final thumbnailUrl =
                                      exerciseThumbnailUrl(exercise);

                                  return _ExerciseLibraryCard(
                                    title: title.isEmpty
                                        ? 'Ejercicio sin título'
                                        : title,
                                    description: description,
                                    frequency: frequency,
                                    duration: duration,
                                    videoUrl: videoUrl,
                                    thumbnailUrl: thumbnailUrl,
                                    onTap: () => assignExercise(exercise),
                                  );
                                }),
                              const SizedBox(height: 36),
                            ],
                          ),
                        ),
                      ),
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

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 48,
        height: 5,
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: AppTheme.softBlue,
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final String patientName;
  final VoidCallback onBack;
  final VoidCallback onNewExercise;

  const _TopBar({
    required this.patientName,
    required this.onBack,
    required this.onNewExercise,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Row(
        children: [
          Material(
            color: Colors.white.withOpacity(0.78),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onBack,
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
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Asignar ejercicio',
                  style: TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  patientName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: AppTheme.primary,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onNewExercise,
              child: const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add,
                      color: Colors.white,
                      size: 18,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Nuevo',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseLibraryCard extends StatelessWidget {
  final String title;
  final String description;
  final String frequency;
  final String duration;
  final String videoUrl;
  final String thumbnailUrl;
  final VoidCallback onTap;

  const _ExerciseLibraryCard({
    required this.title,
    required this.description,
    required this.frequency,
    required this.duration,
    required this.videoUrl,
    required this.thumbnailUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.92),
      borderRadius: BorderRadius.circular(26),
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: AppTheme.softBlue.withOpacity(0.95),
              width: 1.1,
            ),
            boxShadow: [
              AppTheme.cardShadow,
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _VideoPreview(
                thumbnailUrl: thumbnailUrl,
                videoUrl: videoUrl,
                large: false,
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CircleAvatar(
                    radius: 24,
                    backgroundColor: AppTheme.softBlue,
                    child: Icon(
                      Icons.fitness_center_outlined,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.textDark,
                        height: 1.15,
                      ),
                    ),
                  ),
                ],
              ),
              if (description.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppTheme.textMuted,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (frequency.trim().isNotEmpty)
                    _Badge(
                      icon: Icons.repeat_rounded,
                      text: frequency,
                    ),
                  if (duration.trim().isNotEmpty)
                    _Badge(
                      icon: Icons.timer_outlined,
                      text: duration,
                    ),
                  if (videoUrl.trim().isNotEmpty)
                    const _Badge(
                      icon: Icons.play_circle_outline,
                      text: 'Video',
                    ),
                  if (thumbnailUrl.trim().isNotEmpty)
                    const _Badge(
                      icon: Icons.image_outlined,
                      text: 'Imagen',
                    ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  onPressed: onTap,
                  icon: const Icon(Icons.check),
                  label: const Text('Seleccionar'),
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
  final String videoUrl;
  final bool large;

  const _VideoPreview({
    required this.thumbnailUrl,
    required this.videoUrl,
    required this.large,
  });

  @override
  Widget build(BuildContext context) {
    final hasThumbnail = thumbnailUrl.trim().isNotEmpty;
    final hasVideo = videoUrl.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      height: large ? 172 : 132,
      decoration: BoxDecoration(
        color: AppTheme.softBlue,
        borderRadius: BorderRadius.circular(22),
        image: hasThumbnail
            ? DecorationImage(
                image: NetworkImage(thumbnailUrl),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (!hasThumbnail)
            Icon(
              hasVideo ? Icons.play_circle_fill : Icons.fitness_center_outlined,
              color: AppTheme.primary.withOpacity(0.78),
              size: large ? 64 : 48,
            ),
          if (hasThumbnail)
            Container(
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.18),
                borderRadius: BorderRadius.circular(22),
              ),
            ),
          if (hasThumbnail)
            Icon(
              hasVideo ? Icons.play_arrow_rounded : Icons.image_outlined,
              color: Colors.white,
              size: large ? 64 : 48,
            ),
        ],
      ),
    );
  }
}

class _MediaUploadPanel extends StatelessWidget {
  final String videoUrl;
  final String thumbnailUrl;
  final VoidCallback onUploadVideo;
  final VoidCallback onUploadImage;
  final VoidCallback onClearVideo;
  final VoidCallback onClearImage;

  const _MediaUploadPanel({
    required this.videoUrl,
    required this.thumbnailUrl,
    required this.onUploadVideo,
    required this.onUploadImage,
    required this.onClearVideo,
    required this.onClearImage,
  });

  @override
  Widget build(BuildContext context) {
    final hasVideo = videoUrl.trim().isNotEmpty;
    final hasImage = thumbnailUrl.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.95),
          width: 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Material del ejercicio',
            style: TextStyle(
              color: AppTheme.textDark,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Solo visible para la cuenta administradora.',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onUploadVideo,
                  icon: const Icon(Icons.video_call_outlined),
                  label: Text(hasVideo ? 'Cambiar video' : 'Subir video'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onUploadImage,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text(hasImage ? 'Cambiar imagen' : 'Subir imagen'),
                ),
              ),
            ],
          ),
          if (hasVideo || hasImage) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (hasVideo)
                  _SmallActionChip(
                    icon: Icons.play_circle_outline,
                    label: 'Quitar video',
                    onTap: onClearVideo,
                  ),
                if (hasImage)
                  _SmallActionChip(
                    icon: Icons.image_outlined,
                    label: 'Quitar imagen',
                    onTap: onClearImage,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SmallActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SmallActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(
        icon,
        size: 16,
        color: AppTheme.primary,
      ),
      label: Text(label),
      onPressed: onTap,
      backgroundColor: AppTheme.softBlue,
      labelStyle: const TextStyle(
        color: AppTheme.primaryDark,
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide.none,
    );
  }
}

class _InputCard extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final int maxLines;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  const _InputCard({
    required this.controller,
    required this.label,
    required this.icon,
    this.maxLines = 1,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.95),
          width: 1.1,
        ),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          prefixIcon: Icon(
            icon,
            color: AppTheme.primary,
          ),
          labelText: label,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
        ),
      ),
    );
  }
}

class _DateCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  const _DateCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.94),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 18,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppTheme.softBlue.withOpacity(0.95),
              width: 1.1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: AppTheme.primary,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.edit_calendar_outlined,
                color: AppTheme.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReadOnlyInfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _ReadOnlyInfoCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 16,
      ),
      decoration: BoxDecoration(
        color: AppTheme.softBlue,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.primaryDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Badge({
    required this.icon,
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
        color: AppTheme.softBlue,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 16,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: AppTheme.primaryDark,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard();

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
      child: const Row(
        children: [
          CircleAvatar(
            backgroundColor: AppTheme.softBlue,
            child: Icon(
              Icons.fitness_center_outlined,
              color: AppTheme.primary,
            ),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Text(
              'No hay ejercicios disponibles.',
              style: TextStyle(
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
