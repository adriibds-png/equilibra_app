import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import 'patient_detail_screen.dart';
import 'profile_screen.dart';
import 'questionnaire_detail_screen.dart';

class DoctorDashboardScreen extends StatefulWidget {
  const DoctorDashboardScreen({super.key});

  @override
  State<DoctorDashboardScreen> createState() => _DoctorDashboardScreenState();
}

class _DoctorDashboardScreenState extends State<DoctorDashboardScreen> {
  bool isLoading = true;

  List<dynamic> patients = [];
  List<dynamic> exerciseLibrary = [];
  List<dynamic> crisisAlerts = [];
  List<dynamic> questionnaires = [];
  Map<String, String> patientAvatarUrls = {};

  final List<Map<String, dynamic>> defaultQuestionnaires = const [
    {
      'code': 'DHI',
      'title': 'DHI',
      'name': 'Dizziness Handicap Inventory',
      'description':
          'Escala para evaluar el impacto funcional, emocional y físico del mareo.',
      'is_active': true,
    },
    {
      'code': 'ABC',
      'title': 'ABC',
      'name': 'Activities-specific Balance Confidence Scale',
      'description':
          'Escala para evaluar confianza del paciente en actividades de equilibrio.',
      'is_active': true,
    },
    {
      'code': 'HADS',
      'title': 'HADS',
      'name': 'Hospital Anxiety and Depression Scale',
      'description':
          'Escala de tamizaje para ansiedad y depresión en contexto clínico.',
      'is_active': true,
    },
    {
      'code': 'EVA',
      'title': 'EVA',
      'name': 'Escala Visual Análoga',
      'description': 'Escala visual para cuantificar intensidad de síntomas.',
      'is_active': true,
    },
    {
      'code': 'VRBQ',
      'title': 'VRBQ',
      'name': 'Vestibular Rehabilitation Benefit Questionnaire',
      'description':
          'Cuestionario para seguimiento del beneficio de rehabilitación vestibular.',
      'is_active': true,
    },
  ];

  @override
  void initState() {
    super.initState();
    loadDashboard();
  }

  String generateUuidV4() {
    final random = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));

    bytes[6] = (bytes[6] & 0x0F) | 0x40;
    bytes[8] = (bytes[8] & 0x3F) | 0x80;

    String hex(int value) => value.toRadixString(16).padLeft(2, '0');

    final buffer = StringBuffer();

    for (int i = 0; i < bytes.length; i++) {
      buffer.write(hex(bytes[i]));

      if (i == 3 || i == 5 || i == 7 || i == 9) {
        buffer.write('-');
      }
    }

    return buffer.toString();
  }

  Future<String> currentDoctorName() async {
    final currentUser = Supabase.instance.client.auth.currentUser;

    if (currentUser == null) return 'Médico tratante';

    try {
      final profile = await Supabase.instance.client
          .from('user_profiles')
          .select('full_name, email')
          .eq('id', currentUser.id)
          .maybeSingle();

      final fullName = profile?['full_name']?.toString().trim() ?? '';
      final email = profile?['email']?.toString().trim() ?? '';

      if (fullName.isNotEmpty) return fullName;
      if (email.isNotEmpty) return email;
    } catch (_) {}

    return currentUser.email ?? 'Médico tratante';
  }

  Future<void> loadDashboard() async {
    final currentUser = Supabase.instance.client.auth.currentUser;

    if (currentUser == null) {
      if (!mounted) return;

      setState(() {
        patients = [];
        exerciseLibrary = [];
        crisisAlerts = [];
        questionnaires = defaultQuestionnaires;
        isLoading = false;
      });

      return;
    }

    List<dynamic> patientsResponse = [];
    List<dynamic> exercisesResponse = [];
    List<dynamic> questionnairesResponse = [];
    List<dynamic> crisisResponse = [];
    Map<String, String> avatarUrlsResponse = {};

    try {
      patientsResponse = await Supabase.instance.client
          .from('user_profiles')
          .select()
          .eq('role', 'Paciente')
          .eq('doctor_id', currentUser.id)
          .order('full_name');
    } catch (_) {
      patientsResponse = [];
    }

    try {
      exercisesResponse = await Supabase.instance.client
          .from('exercise_library')
          .select()
          .order('title');
    } catch (_) {
      exercisesResponse = [];
    }

    try {
      questionnairesResponse = await Supabase.instance.client
          .from('questionnaire_templates')
          .select()
          .order('title');
    } catch (_) {
      questionnairesResponse = [];
    }

    try {
      crisisResponse = await Supabase.instance.client
          .from('crisis_alerts')
          .select()
          .eq('status', 'ACTIVE')
          .order('created_at', ascending: false);
    } catch (_) {
      crisisResponse = [];
    }

    try {
      avatarUrlsResponse = await loadPatientAvatarUrls(patientsResponse);
    } catch (_) {
      avatarUrlsResponse = {};
    }

    if (!mounted) return;

    setState(() {
      patients = patientsResponse;
      exerciseLibrary = exercisesResponse;
      crisisAlerts = crisisResponse;
      patientAvatarUrls = avatarUrlsResponse;
      questionnaires = questionnairesResponse.isNotEmpty
          ? questionnairesResponse
          : defaultQuestionnaires;

      isLoading = false;
    });
  }

  int get patientCount => patients.length;

  String get questionnairesSubtitle {
    final codes = questionnaires
        .map((questionnaire) {
          final code = questionnaire['code'] ??
              questionnaire['questionnaire_code'] ??
              questionnaire['title'] ??
              '';

          return code.toString();
        })
        .where((code) => code.trim().isNotEmpty)
        .toList();

    if (codes.isEmpty) {
      return '${questionnaires.length} instrumentos disponibles';
    }

    return '${questionnaires.length} instrumentos disponibles: ${codes.join(', ')}';
  }

  Future<Map<String, String>> loadPatientAvatarUrls(
    List<dynamic> patientList,
  ) async {
    final Map<String, String> urls = {};

    for (final patient in patientList) {
      final patientId = patient['id']?.toString() ?? '';
      final avatarPath = patient['avatar_url']?.toString() ?? '';

      if (patientId.isEmpty || avatarPath.trim().isEmpty) continue;

      try {
        final signedUrl = await Supabase.instance.client.storage
            .from('profile-photos')
            .createSignedUrl(avatarPath, 60 * 60);

        urls[patientId] = signedUrl;
      } catch (_) {
        urls[patientId] = '';
      }
    }

    return urls;
  }

  dynamic patientForId(dynamic patientId) {
    if (patientId == null) return null;

    for (final patient in patients) {
      if (patient['id']?.toString() == patientId.toString()) {
        return patient;
      }
    }

    return null;
  }

  String patientNameForAlert(dynamic alert) {
    final patient = patientForId(alert['patient_id']);

    if (patient != null) {
      return patient['full_name']?.toString() ??
          patient['email']?.toString() ??
          'Paciente';
    }

    final alertName = alert['patient_name']?.toString();

    if (alertName != null && alertName.trim().isNotEmpty) {
      return alertName;
    }

    return 'Paciente';
  }

  String patientEmailForAlert(dynamic alert) {
    final patient = patientForId(alert['patient_id']);

    if (patient != null) {
      return patient['email']?.toString() ?? '';
    }

    return '';
  }

  Future<void> openPatient(dynamic patient) async {
    final patientRemoved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PatientDetailScreen(
          patientId: patient['id'],
          patientName: patient['full_name'] ?? patient['email'] ?? 'Paciente',
          patientEmail: patient['email'] ?? '',
        ),
      ),
    );

    if (patientRemoved != true || !mounted) return;

    await loadDashboard();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('El paciente fue eliminado de tu lista.'),
      ),
    );
  }

  void openPatientFromAlert(dynamic alert) {
    final patient = patientForId(alert['patient_id']);

    if (patient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se encontró el expediente del paciente para esta alerta.',
          ),
        ),
      );
      return;
    }

    openPatient(patient);
  }

  Future<void> resolveCrisisAlert(dynamic alert) async {
    try {
      await Supabase.instance.client.from('crisis_alerts').update({
        'status': 'RESOLVED',
        'resolved_at': DateTime.now().toIso8601String(),
      }).eq('id', alert['id']);
    } catch (_) {
      await Supabase.instance.client
          .from('crisis_alerts')
          .update({'status': 'RESOLVED'}).eq('id', alert['id']);
    }

    await loadDashboard();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Alerta marcada como resuelta.')),
    );
  }

  Future<void> createManualPatient() async {
    final currentUser = Supabase.instance.client.auth.currentUser;

    if (currentUser == null) return;

    final nameController = TextEditingController();
    DateTime? selectedBirthDate;
    final phoneController = TextEditingController();
    final diagnosisController = TextEditingController();

    bool isSavingManualPatient = false;

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> pickBirthDate() async {
              final today = DateUtils.dateOnly(DateTime.now());
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedBirthDate ?? today,
                firstDate: DateTime(1900),
                lastDate: today,
                initialDatePickerMode: DatePickerMode.year,
                helpText: 'Fecha de nacimiento',
              );
              if (picked == null || !context.mounted) return;
              setSheetState(() => selectedBirthDate = picked);
            }

            Future<void> saveManualPatient() async {
              final name = nameController.text.trim();
              final birthDate = selectedBirthDate?.toIso8601String().split('T').first;
              final phone = phoneController.text.trim();
              final diagnosis = diagnosisController.text.trim();

              if (name.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Escribe el nombre del paciente.'),
                  ),
                );
                return;
              }

              setSheetState(() {
                isSavingManualPatient = true;
              });

              try {
                final doctorName = await currentDoctorName();
                final manualPatientId = generateUuidV4();

                await Supabase.instance.client.from('user_profiles').insert({
                  'id': manualPatientId,
                  'full_name': name,
                  'email': null,
                  'role': 'Paciente',
                  'phone': phone.isEmpty ? null : phone,
                  'birth_date': birthDate,
                  'diagnosis': diagnosis.isEmpty ? null : diagnosis,
                  'doctor_id': currentUser.id,
                  'doctor_name': doctorName,
                  'created_by_doctor_id': currentUser.id,
                  'has_patient_account': false,
                  'account_status': 'created_by_doctor',
                });

                if (sheetContext.mounted) {
                  Navigator.pop(sheetContext, true);
                }
              } catch (error) {
                if (!context.mounted) return;

                setSheetState(() {
                  isSavingManualPatient = false;
                });

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('No se pudo crear el paciente: $error'),
                  ),
                );
              }
            }

            return Container(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 18,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: SafeArea(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    const _SheetHandle(),
                    const Text(
                      'Nuevo paciente',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.textDark,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Crea un expediente clínico interno sin cuenta de acceso para el paciente.',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _InputCard(
                      controller: nameController,
                      label: 'Nombre completo *',
                      icon: Icons.person_outline,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: isSavingManualPatient ? null : pickBirthDate,
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text(
                              selectedBirthDate == null
                                  ? 'Fecha de nacimiento (opcional)'
                                  : 'Fecha de nacimiento: ${MaterialLocalizations.of(context).formatCompactDate(selectedBirthDate!)}',
                            ),
                          ),
                        ),
                        if (selectedBirthDate != null)
                          IconButton(
                            tooltip: 'Quitar fecha de nacimiento',
                            onPressed: isSavingManualPatient
                                ? null
                                : () => setSheetState(() => selectedBirthDate = null),
                            icon: const Icon(Icons.clear),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _InputCard(
                      controller: phoneController,
                      label: 'Teléfono',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 14),
                    _InputCard(
                      controller: diagnosisController,
                      label: 'Diagnóstico principal',
                      icon: Icons.medical_information_outlined,
                      maxLines: 4,
                      textInputAction: TextInputAction.newline,
                    ),
                    const SizedBox(height: 18),
                    const _InfoNoticeCard(
                      text:
                          'Este paciente aparecerá en tu dashboard y podrá tener expediente, notas, estudios y escalas. No podrá iniciar sesión hasta vincular una cuenta en el futuro.',
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 54,
                      child: FilledButton.icon(
                        onPressed: isSavingManualPatient
                            ? null
                            : () => saveManualPatient(),
                        icon: isSavingManualPatient
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.person_add_alt_1_outlined),
                        label: Text(
                          isSavingManualPatient
                              ? 'Creando...'
                              : 'Crear expediente',
                        ),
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

    nameController.dispose();
    phoneController.dispose();
    diagnosisController.dispose();

    if (created == true) {
      await loadDashboard();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Expediente creado correctamente.')),
      );
    }
  }

  Future<void> linkManualPatient(dynamic manualPatient) async {
    final manualPatientId = manualPatient['id']?.toString() ?? '';
    final manualPatientName =
        manualPatient['full_name']?.toString() ?? 'Paciente';

    if (manualPatientId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se encontró el ID del expediente manual.'),
        ),
      );
      return;
    }

    final emailController = TextEditingController();
    bool isSearching = false;
    Map<String, dynamic>? foundPatient;

    final linked = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> searchPatientByEmail() async {
              final email = emailController.text.trim().toLowerCase();

              if (email.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Escribe el correo de la cuenta del paciente.',
                    ),
                  ),
                );
                return;
              }

              setSheetState(() {
                isSearching = true;
                foundPatient = null;
              });

              try {
                final result = await Supabase.instance.client
                    .from('user_profiles')
                    .select()
                    .eq('role', 'Paciente')
                    .ilike('email', email)
                    .maybeSingle();

                setSheetState(() {
                  foundPatient = result;
                  isSearching = false;
                });

                if (result == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No se encontró una cuenta de paciente con ese correo.',
                      ),
                    ),
                  );
                }
              } catch (error) {
                setSheetState(() {
                  isSearching = false;
                });

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error al buscar cuenta: $error')),
                );
              }
            }

            Future<void> confirmAndLink() async {
              final target = foundPatient;
              if (target == null) return;

              final targetId = target['id']?.toString() ?? '';
              final targetEmail = target['email']?.toString() ?? '';
              final targetName = target['full_name']?.toString() ?? targetEmail;

              if (targetId.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('La cuenta encontrada no tiene ID válido.'),
                  ),
                );
                return;
              }

              if (targetId == manualPatientId) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'No puedes vincular el expediente con el mismo registro.',
                    ),
                  ),
                );
                return;
              }

              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) {
                  return AlertDialog(
                    title: const Text('Vincular cuenta'),
                    content: Text(
                      'Se fusionará el expediente manual de:\n\n'
                      '$manualPatientName\n\n'
                      'con la cuenta:\n\n'
                      '$targetName\n$targetEmail\n\n'
                      'Después de esto, el expediente manual dejará de aparecer como duplicado.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton.icon(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        icon: const Icon(Icons.link),
                        label: const Text('Vincular'),
                      ),
                    ],
                  );
                },
              );

              if (confirmed != true) return;

              setSheetState(() {
                isSearching = true;
              });

              try {
                await Supabase.instance.client.rpc(
                  'link_manual_patient_to_auth_user',
                  params: {
                    'p_manual_patient_id': manualPatientId,
                    'p_auth_patient_id': targetId,
                  },
                );

                if (sheetContext.mounted) {
                  Navigator.pop(sheetContext, true);
                }
              } catch (error) {
                setSheetState(() {
                  isSearching = false;
                });

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('No se pudo vincular la cuenta: $error'),
                  ),
                );
              }
            }

            return Container(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 18,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: SafeArea(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    const _SheetHandle(),
                    const Text(
                      'Vincular cuenta de paciente',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.textDark,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Expediente manual: $manualPatientName',
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _InputCard(
                      controller: emailController,
                      label: 'Correo de la cuenta real',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => searchPatientByEmail(),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: isSearching ? null : searchPatientByEmail,
                        icon: isSearching
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.search),
                        label: Text(
                          isSearching ? 'Buscando...' : 'Buscar cuenta',
                        ),
                      ),
                    ),
                    if (foundPatient != null) ...[
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.94),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppTheme.primary.withOpacity(0.18),
                          ),
                        ),
                        child: Row(
                          children: [
                            const CircleAvatar(
                              backgroundColor: AppTheme.softBlue,
                              child: Icon(
                                Icons.person_outline,
                                color: AppTheme.primary,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    foundPatient?['full_name']?.toString() ??
                                        'Paciente',
                                    style: const TextStyle(
                                      color: AppTheme.textDark,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    foundPatient?['email']?.toString() ?? '',
                                    style: const TextStyle(
                                      color: AppTheme.textMuted,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 54,
                        child: FilledButton.icon(
                          onPressed: isSearching ? null : confirmAndLink,
                          icon: const Icon(Icons.link),
                          label: const Text('Vincular con esta cuenta'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: Colors.orange.shade800,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Primero el paciente debe crear su cuenta en la app. Después podrás escribir aquí ese correo para fusionar ambos registros.',
                              style: TextStyle(
                                color: AppTheme.textDark,
                                fontSize: 13,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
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

    emailController.dispose();

    if (linked == true) {
      await loadDashboard();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cuenta vinculada correctamente.')),
      );
    }
  }

  Future<void> editExercise(dynamic exercise) async {
    final titleController = TextEditingController(
      text: exercise['title']?.toString() ?? '',
    );

    final descriptionController = TextEditingController(
      text: exercise['description']?.toString() ?? '',
    );

    final frequencyController = TextEditingController(
      text: exercise['frequency']?.toString() ?? '',
    );

    final durationController = TextEditingController(
      text: exercise['duration']?.toString() ?? '',
    );

    bool isSavingExercise = false;

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> saveExercise() async {
              final title = titleController.text.trim();

              if (title.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Escribe el nombre del ejercicio.'),
                  ),
                );
                return;
              }

              setSheetState(() {
                isSavingExercise = true;
              });

              try {
                await Supabase.instance.client.from('exercise_library').update({
                  'title': title,
                  'description': descriptionController.text.trim(),
                  'frequency': frequencyController.text.trim(),
                  'duration': durationController.text.trim(),
                }).eq('id', exercise['id']);

                if (sheetContext.mounted) {
                  Navigator.pop(sheetContext, true);
                }
              } catch (error) {
                setSheetState(() {
                  isSavingExercise = false;
                });

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('No se pudo guardar ejercicio: $error'),
                  ),
                );
              }
            }

            return Container(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 18,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: SafeArea(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    const _SheetHandle(),
                    const Text(
                      'Editar ejercicio',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.textDark,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Modifica la información base de este ejercicio. Los cambios aplicarán para futuras asignaciones.',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _InputCard(
                      controller: titleController,
                      label: 'Nombre del ejercicio',
                      icon: Icons.fitness_center_outlined,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 14),
                    _InputCard(
                      controller: descriptionController,
                      label: 'Indicaciones',
                      icon: Icons.description_outlined,
                      maxLines: 7,
                      textInputAction: TextInputAction.newline,
                    ),
                    const SizedBox(height: 14),
                    _InputCard(
                      controller: frequencyController,
                      label: 'Frecuencia sugerida',
                      icon: Icons.repeat_rounded,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 14),
                    _InputCard(
                      controller: durationController,
                      label: 'Duración sugerida',
                      icon: Icons.timer_outlined,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => saveExercise(),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 54,
                      child: FilledButton.icon(
                        icon: isSavingExercise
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
                          isSavingExercise ? 'Guardando...' : 'Guardar cambios',
                        ),
                        onPressed: isSavingExercise ? null : saveExercise,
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

    titleController.dispose();
    descriptionController.dispose();
    frequencyController.dispose();
    durationController.dispose();

    if (result == true) {
      await loadDashboard();
    }
  }

  void showExercisesLibrary() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return _LibrarySheet(
          title: 'Biblioteca de ejercicios',
          subtitle: 'Toca un ejercicio para editarlo.',
          items: exerciseLibrary.map((exercise) {
            return _LibraryItem(
              title: exercise['title']?.toString() ?? 'Ejercicio',
              subtitle: exercise['description']?.toString() ?? '',
              footer:
                  '${exercise['frequency'] ?? 'Sin frecuencia'} · ${exercise['duration'] ?? 'Sin duración'}',
              icon: Icons.fitness_center_outlined,
              onTap: () {
                Navigator.pop(context);
                editExercise(exercise);
              },
            );
          }).toList(),
        );
      },
    );
  }

  void showQuestionnairesLibrary() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return _LibrarySheet(
          title: 'Biblioteca de cuestionarios',
          subtitle: 'Instrumentos clínicos disponibles para asignación.',
          items: questionnaires.map((questionnaire) {
            final title = questionnaire['title'] ??
                questionnaire['code'] ??
                questionnaire['questionnaire_code'] ??
                '';

            final subtitle = questionnaire['description'] ??
                questionnaire['name'] ??
                questionnaire['questionnaire_name'] ??
                '';

            final isActive = questionnaire['is_active'] != false;

            return _LibraryItem(
              title: title.toString(),
              subtitle: subtitle.toString(),
              footer: isActive ? 'Activo' : 'Inactivo',
              icon: Icons.assignment_outlined,
              onTap: () async {
                Navigator.pop(context);

                final hasDatabaseId = questionnaire['id'] != null;

                if (!hasDatabaseId) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Este instrumento está disponible. Asígnalo desde el expediente del paciente.',
                      ),
                    ),
                  );
                  return;
                }

                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        QuestionnaireDetailScreen(questionnaire: questionnaire),
                  ),
                );

                if (result == true) {
                  loadDashboard();
                }
              },
            );
          }).toList(),
        );
      },
    );
  }

  void showPatientsByDiagnosis() {
    final Map<String, int> grouped = {};

    for (final patient in patients) {
      final diagnosis = patient['diagnosis']?.toString().trim();
      final key = diagnosis == null || diagnosis.isEmpty
          ? 'Sin diagnóstico'
          : diagnosis;

      grouped[key] = (grouped[key] ?? 0) + 1;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) {
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
          decoration: const BoxDecoration(
            color: AppTheme.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                const _SheetHandle(),
                const Text(
                  'Pacientes por diagnóstico',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textDark,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 18),
                if (grouped.isEmpty)
                  const _EmptyStateCard(
                    text: 'Aún no hay pacientes asignados.',
                    icon: Icons.people_outline,
                  )
                else
                  ...grouped.entries.map((entry) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.94),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppTheme.softBlue.withOpacity(0.95),
                          width: 1.1,
                        ),
                        boxShadow: [AppTheme.cardShadow],
                      ),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            backgroundColor: AppTheme.softBlue,
                            child: Icon(
                              Icons.medical_information_outlined,
                              color: AppTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              entry.key,
                              style: const TextStyle(
                                color: AppTheme.textDark,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          Text(
                            '${entry.value}',
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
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
      },
    );
  }

  String formatCreatedAt(dynamic value) {
    if (value == null) return 'Fecha no disponible';

    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return value.toString();

    final local = parsed.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');

    return '$day/$month/$year $hour:$minute';
  }

  Widget buildCrisisAlertsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Alertas de crisis',
          icon: Icons.warning_amber_rounded,
        ),
        const SizedBox(height: 6),
        Text(
          crisisAlerts.isEmpty
              ? 'Sin alertas activas en este momento.'
              : 'Hay ${crisisAlerts.length} alerta(s) activa(s) que requieren revisión.',
          style: TextStyle(
            color: crisisAlerts.isEmpty ? AppTheme.textMuted : Colors.red,
            fontSize: 14,
            fontWeight:
                crisisAlerts.isEmpty ? FontWeight.w600 : FontWeight.w900,
          ),
        ),
        const SizedBox(height: 16),
        if (crisisAlerts.isEmpty)
          const _EmptyStateCard(
            text: 'No hay alertas activas.',
            icon: Icons.check_circle_outline,
          )
        else
          ...crisisAlerts.map((alert) {
            final patientName = patientNameForAlert(alert);
            final patientEmail = patientEmailForAlert(alert);
            final message = alert['message']?.toString() ??
                alert['notes']?.toString() ??
                '';

            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFF0F0), Color(0xFFFFFAFA)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFFFB8B8)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.red.withOpacity(0.08),
                    blurRadius: 14,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: Color(0xFFFFD6D6),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.red,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              patientName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 17,
                                color: AppTheme.textDark,
                              ),
                            ),
                            if (patientEmail.trim().isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                patientEmail,
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              'Enviada: ${formatCreatedAt(alert['created_at'])}',
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Text(
                          'ACTIVA',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (message.trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      message,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => openPatientFromAlert(alert),
                          icon: const Icon(Icons.folder_open_outlined),
                          label: const Text('Abrir expediente'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.red,
                          ),
                          onPressed: () => resolveCrisisAlert(alert),
                          icon: const Icon(Icons.check_circle),
                          label: const Text('Resolver'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasCrisisAlerts = crisisAlerts.isNotEmpty;

    return Scaffold(
      backgroundColor: AppTheme.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: createManualPatient,
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text('Nuevo paciente'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          const _SoftBackground(),
          SafeArea(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: loadDashboard,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 100),
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Dashboard clínico',
                                    style: TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w900,
                                      color: AppTheme.textDark,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'Rehabilitación vestibular y seguimiento clínico',
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: AppTheme.textMuted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton.filledTonal(
                              tooltip: 'Mi perfil',
                              icon: const Icon(Icons.person_outline),
                              onPressed: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const ProfileScreen(),
                                  ),
                                );

                                if (mounted) {
                                  loadDashboard();
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: _StatCard(
                                title: 'Pacientes',
                                value: patientCount.toString(),
                                icon: Icons.people_outline,
                                backgroundColor: AppTheme.primary,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _StatCard(
                                title: 'Alertas activas',
                                value: crisisAlerts.length.toString(),
                                icon: Icons.warning_amber_rounded,
                                backgroundColor: hasCrisisAlerts
                                    ? Colors.red
                                    : AppTheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 30),
                        buildCrisisAlertsSection(),
                        const SizedBox(height: 30),
                        const _SectionHeader(
                          title: 'Centro clínico',
                          icon: Icons.dashboard_customize_outlined,
                        ),
                        const SizedBox(height: 14),
                        _ActionCard(
                          title: 'Nuevo paciente',
                          subtitle:
                              'Crear expediente interno sin cuenta de acceso',
                          icon: Icons.person_add_alt_1_outlined,
                          onTap: createManualPatient,
                        ),
                        const SizedBox(height: 12),
                        _ActionCard(
                          title: 'Biblioteca de ejercicios',
                          subtitle:
                              '${exerciseLibrary.length} ejercicios disponibles para asignar',
                          icon: Icons.fitness_center_outlined,
                          onTap: showExercisesLibrary,
                        ),
                        const SizedBox(height: 12),
                        _ActionCard(
                          title: 'Cuestionarios y escalas',
                          subtitle: questionnairesSubtitle,
                          icon: Icons.assignment_outlined,
                          onTap: showQuestionnairesLibrary,
                        ),
                        const SizedBox(height: 12),
                        _ActionCard(
                          title: 'Pacientes por diagnóstico',
                          subtitle:
                              'Ver tu base organizada por diagnóstico clínico',
                          icon: Icons.folder_copy_outlined,
                          onTap: showPatientsByDiagnosis,
                        ),
                        const SizedBox(height: 32),
                        const _SectionHeader(
                          title: 'Mis pacientes',
                          icon: Icons.people_outline,
                        ),
                        const SizedBox(height: 16),
                        if (patients.isEmpty)
                          const _EmptyStateCard(
                            text: 'No tienes pacientes asignados.',
                            icon: Icons.people_outline,
                          )
                        else
                          ...patients.map(buildPatientCard),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget buildPatientCard(dynamic patient) {
    final name = patient['full_name'] ?? patient['email'] ?? 'Paciente';
    final email = patient['email']?.toString() ?? '';
    final diagnosis = patient['diagnosis'] ?? 'Sin diagnóstico registrado';
    final hasPatientAccount = patient['has_patient_account'] != false;
    final patientId = patient['id']?.toString() ?? '';

    final avatarUrl = patientAvatarUrls[patientId] ?? '';
    final hasAvatar = avatarUrl.trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.95),
          width: 1.1,
        ),
        boxShadow: [AppTheme.cardShadow],
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => openPatient(patient),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppTheme.softBlue,
                  backgroundImage: hasAvatar ? NetworkImage(avatarUrl) : null,
                  child: hasAvatar
                      ? null
                      : Text(
                          name.toString().isNotEmpty
                              ? name.toString()[0].toUpperCase()
                              : 'P',
                          style: const TextStyle(
                            color: AppTheme.primaryDark,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name.toString(),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.textDark,
                              ),
                            ),
                          ),
                          if (!hasPatientAccount)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.orange.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'Sin cuenta',
                                style: TextStyle(
                                  color: Colors.orange.shade800,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (email.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          email,
                          style: const TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        diagnosis.toString(),
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppTheme.textMuted),
              ],
            ),
          ),
          if (!hasPatientAccount) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => linkManualPatient(patient),
                icon: const Icon(Icons.link),
                label: const Text('Vincular cuenta'),
              ),
            ),
          ],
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

class _InputCard extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final int maxLines;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  const _InputCard({
    required this.controller,
    required this.label,
    required this.icon,
    this.maxLines = 1,
    this.keyboardType,
    this.textInputAction,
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
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: AppTheme.primary),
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

class _InfoNoticeCard extends StatelessWidget {
  final String text;

  const _InfoNoticeCard({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppTheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppTheme.textDark,
                fontSize: 13,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          backgroundColor: AppTheme.softBlue,
          child: Icon(icon, color: AppTheme.primary),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: AppTheme.textDark,
          ),
        ),
      ],
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  final String text;
  final IconData icon;

  const _EmptyStateCard({required this.text, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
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
            backgroundColor: AppTheme.softBlue,
            child: Icon(icon, color: AppTheme.primary),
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

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color backgroundColor;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            backgroundColor,
            backgroundColor == Colors.red
                ? const Color(0xFFB71C1C)
                : AppTheme.primaryDark,
          ],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: backgroundColor.withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white, size: 28),
          const SizedBox(height: 18),
          Text(
            value,
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.white70,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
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
          padding: const EdgeInsets.all(18),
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
                radius: 26,
                backgroundColor: AppTheme.softBlue,
                child: Icon(icon, color: AppTheme.primary),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppTheme.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _LibrarySheet extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> items;

  const _LibrarySheet({
    required this.title,
    required this.subtitle,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
      decoration: const BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const _SheetHandle(),
            Text(
              title,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: AppTheme.textDark,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 20),
            if (items.isEmpty)
              const _EmptyStateCard(
                text: 'No hay elementos disponibles.',
                icon: Icons.inventory_2_outlined,
              )
            else
              ...items,
          ],
        ),
      ),
    );
  }
}

class _LibraryItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final String footer;
  final IconData icon;
  final VoidCallback onTap;

  const _LibraryItem({
    required this.title,
    required this.subtitle,
    required this.footer,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: AppTheme.softBlue.withOpacity(0.95),
                width: 1.1,
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppTheme.softBlue,
                  child: Icon(icon, color: AppTheme.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.isEmpty ? 'Instrumento' : title,
                        style: const TextStyle(
                          color: AppTheme.textDark,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 13,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        footer,
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppTheme.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
