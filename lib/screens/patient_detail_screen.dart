import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import 'assign_exercise_screen.dart';
import 'assign_questionnaire_screen.dart';
import 'clinician_assessment_screen.dart';
import 'clinical_notes_screen.dart';
import 'edit_patient_screen.dart';
import 'patient_study_files_screen.dart';

enum SymptomViewMode { daily, weekly, monthly }

enum PatientDetailSection {
  overview,
  personalInfo,
  clinicalHistory,
  symptoms,
  exercises,
  questionnaires,
  clinicalScales,
  studies,
}

class PatientDetailScreen extends StatefulWidget {
  final String patientId;
  final String patientName;
  final String patientEmail;

  const PatientDetailScreen({
    super.key,
    required this.patientId,
    required this.patientName,
    required this.patientEmail,
  });

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> {
  bool isLoading = true;
  bool isRemovingPatient = false;

  Map<String, dynamic>? patientProfile;
  List<dynamic> symptomEntries = [];
  List<dynamic> exerciseLogs = [];
  List<dynamic> assignedExercises = [];
  List<dynamic> questionnaireResponses = [];

  SymptomViewMode symptomViewMode = SymptomViewMode.daily;
  PatientDetailSection selectedSection = PatientDetailSection.overview;

  @override
  void initState() {
    super.initState();
    loadPatientData();
  }

  Future<void> loadPatientData() async {
    final profile = await Supabase.instance.client
        .from('user_profiles')
        .select()
        .eq('id', widget.patientId)
        .maybeSingle();

    final symptoms = await Supabase.instance.client
        .from('symptom_diary_entries')
        .select()
        .eq('patient_id', widget.patientId)
        .order('created_at', ascending: false);

    final exercises = await Supabase.instance.client
        .from('exercise_logs')
        .select()
        .eq('patient_id', widget.patientId)
        .order('created_at', ascending: false);

    final assigned = await Supabase.instance.client
        .from('assigned_exercises')
        .select()
        .eq('patient_id', widget.patientId)
        .order('created_at', ascending: false);

    final questionnaires = await Supabase.instance.client
        .from('questionnaire_responses')
        .select('''
          *,
          questionnaire_templates (
            code,
            title,
            description
          )
        ''')
        .eq('patient_id', widget.patientId)
        .order('created_at', ascending: true);

    if (!mounted) return;

    setState(() {
      patientProfile = profile;
      symptomEntries = symptoms;
      exerciseLogs = exercises;
      assignedExercises = assigned;
      questionnaireResponses = questionnaires;
      isLoading = false;
    });
  }

  String get patientName {
    return patientProfile?['full_name'] ?? widget.patientName;
  }

  String get diagnosis {
    return patientProfile?['diagnosis'] ?? 'Sin diagnóstico registrado';
  }

  String get treatingDoctor {
    return patientProfile?['doctor_name'] ?? 'Médico tratante';
  }

  String get patientPhone {
    return patientProfile?['phone'] ??
        patientProfile?['phone_number'] ??
        patientProfile?['telefono'] ??
        'Sin teléfono registrado';
  }

  String get birthDate {
    return patientProfile?['birth_date'] ??
        patientProfile?['date_of_birth'] ??
        patientProfile?['fecha_nacimiento'] ??
        'Sin fecha registrada';
  }

  String get patientRole {
    return patientProfile?['role'] ?? 'Paciente';
  }

  int get completedExercises {
    return exerciseLogs.where((log) => log['status'] == 'COMPLETED').length;
  }

  int get assignedCount {
    return assignedExercises.length;
  }

  int get completedQuestionnaires {
    return questionnaireResponses
        .where((response) => response['status'] == 'COMPLETED')
        .length;
  }

  int get pendingQuestionnaires {
    return questionnaireResponses
        .where((response) => response['status'] == 'PENDING')
        .length;
  }

  double get adherence {
    if (assignedCount == 0) return 0;
    final value = completedExercises / assignedCount;
    return value > 1 ? 1 : value;
  }

  int get adherencePercent => (adherence * 100).round();

  String readableDate(dynamic dateText) {
    if (dateText == null) return '';

    final date = DateTime.tryParse(dateText.toString());
    if (date == null) return dateText.toString();

    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();

    return '$day/$month/$year';
  }

  String readableDateTime(dynamic dateText) {
    if (dateText == null) return '';

    final date = DateTime.tryParse(dateText.toString());
    if (date == null) return '';

    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');

    return '$day/$month/$year $hour:$minute';
  }

  Map<String, List<dynamic>> get exercisesByName {
    final Map<String, List<dynamic>> grouped = {};

    for (final log in exerciseLogs) {
      final name =
          log['exercise_name'] ?? log['title'] ?? log['name'] ?? 'Ejercicio';

      grouped.putIfAbsent(name, () => []);
      grouped[name]!.add(log);
    }

    return grouped;
  }

  String questionnaireTitle(dynamic response) {
    final template = response['questionnaire_templates'];

    if (template is Map && template['title'] != null) {
      return template['title'].toString();
    }

    return response['questionnaire_name'] ??
        response['scale_name'] ??
        response['type'] ??
        'Escala';
  }

  String questionnaireCode(dynamic response) {
    final template = response['questionnaire_templates'];

    if (template is Map && template['code'] != null) {
      return template['code'].toString();
    }

    return response['questionnaire_code'] ??
        response['code'] ??
        response['type'] ??
        '';
  }

  String questionnaireStatus(dynamic response) {
    return response['status']?.toString() ?? 'PENDING';
  }

  String questionnaireStatusLabel(dynamic response) {
    final status = questionnaireStatus(response);

    switch (status) {
      case 'COMPLETED':
        return 'Completado';
      case 'PENDING':
        return 'Pendiente';
      default:
        return status;
    }
  }

  Color questionnaireStatusColor(dynamic response) {
    final status = questionnaireStatus(response);

    switch (status) {
      case 'COMPLETED':
        return Colors.teal;
      case 'PENDING':
        return Colors.orange;
      default:
        return AppTheme.textMuted;
    }
  }

  Map<String, List<dynamic>> get questionnairesByName {
    final Map<String, List<dynamic>> grouped = {};

    for (final response in questionnaireResponses) {
      final name = questionnaireTitle(response);

      grouped.putIfAbsent(name, () => []);
      grouped[name]!.add(response);
    }

    return grouped;
  }

  double questionnaireScore(dynamic response) {
    final value = response['score'] ??
        response['total_score'] ??
        response['result'] ??
        response['total'];

    if (value == null) return 0;
    if (value is int) return value.toDouble();
    if (value is double) return value;

    return double.tryParse(value.toString()) ?? 0;
  }

  String formatClinicalNumber(dynamic value) {
    if (value == null) return '0';

    if (value is int) return value.toString();

    if (value is double) {
      if (value == value.roundToDouble()) {
        return value.toInt().toString();
      }

      return value.toStringAsFixed(1);
    }

    final parsed = double.tryParse(value.toString());

    if (parsed == null) return value.toString();

    if (parsed == parsed.roundToDouble()) {
      return parsed.toInt().toString();
    }

    return parsed.toStringAsFixed(1);
  }

  String questionnaireScoreText(dynamic response) {
    return formatClinicalNumber(questionnaireScore(response));
  }

  List<String> symptomsFromEntry(dynamic entry) {
    final raw = entry['symptoms'];

    if (raw is List) {
      return raw.map((item) => item.toString()).toList();
    }

    return [];
  }

  String lastSymptomSummary() {
    if (symptomEntries.isEmpty) return 'Sin registros recientes';

    final latest = symptomEntries.first;
    final symptoms = symptomsFromEntry(latest)
        .map(normalizedSymptom)
        .where((item) => item.trim().isNotEmpty)
        .toList();

    if (symptoms.isEmpty) return 'Registro sin síntomas seleccionados';

    return symptoms.take(3).join(', ');
  }

  String lastQuestionnaireSummary() {
    final completed = questionnaireResponses
        .where((response) => response['status'] == 'COMPLETED')
        .toList();

    if (completed.isEmpty) return 'Sin cuestionarios completados';

    final latest = completed.last;
    return '${questionnaireTitle(latest)} · ${questionnaireScoreText(latest)} pts';
  }

  Future<void> openEditPatient() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditPatientScreen(
          patientId: widget.patientId,
          currentName: patientName,
          currentEmail: widget.patientEmail,
          currentDiagnosis: diagnosis,
        ),
      ),
    );

    if (result == true) {
      loadPatientData();
    }
  }

  Future<void> removePatientFromRoster() async {
    if (isRemovingPatient) return;

    final currentUser = Supabase.instance.client.auth.currentUser;

    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tu sesión terminó. Vuelve a iniciar sesión.'),
        ),
      );
      return;
    }

    final shouldContinue = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Eliminar paciente de tu lista'),
          content: Text(
            '$patientName dejará de aparecer entre tus pacientes. '
            'Su cuenta y su historial clínico no serán borrados.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Continuar'),
            ),
          ],
        );
      },
    );

    if (shouldContinue != true || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(
            Icons.person_remove_outlined,
            color: Colors.red,
            size: 38,
          ),
          title: const Text('Confirmar eliminación'),
          content: Text(
            '¿Quieres eliminar a $patientName de tu lista de pacientes?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('No, conservar'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.person_remove_outlined),
              label: const Text('Sí, eliminar'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      isRemovingPatient = true;
    });

    try {
      await Supabase.instance.client.rpc(
        'remove_patient_from_my_roster',
        params: {'p_patient_id': widget.patientId},
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isRemovingPatient = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo eliminar al paciente: $error'),
        ),
      );
    }
  }

  Future<void> openAssignExercise() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AssignExerciseScreen(
          patientId: widget.patientId,
          patientName: patientName,
        ),
      ),
    );

    if (result == true) {
      loadPatientData();
    }
  }

  Future<void> openAssignScale() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AssignQuestionnaireScreen(
          patientId: widget.patientId,
          patientName: patientName,
        ),
      ),
    );

    if (result == true) {
      loadPatientData();
    }
  }

  Future<void> openClinicianAssessment() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ClinicianAssessmentScreen(
          patientId: widget.patientId,
          patientName: patientName,
        ),
      ),
    );

    if (result == true) {
      loadPatientData();
    }
  }

  Future<void> openStudyFiles() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PatientStudyFilesScreen(
          patientId: widget.patientId,
          patientName: patientName,
        ),
      ),
    );
  }

  Future<void> openClinicalNotes() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ClinicalNotesScreen(
          patientId: widget.patientId,
          patientName: patientName,
        ),
      ),
    );

    if (mounted) {
      loadPatientData();
    }
  }

  Future<void> openQuestionnaireAnswers(dynamic response) async {
    final answers = await Supabase.instance.client
        .from('questionnaire_response_answers')
        .select('''
          *,
          questionnaire_questions (
            question_order,
            question_text,
            question_type
          )
        ''').eq('response_id', response['id']);

    answers.sort((a, b) {
      final aQuestion = a['questionnaire_questions'];
      final bQuestion = b['questionnaire_questions'];

      final aOrder = aQuestion is Map ? aQuestion['question_order'] ?? 0 : 0;
      final bOrder = bQuestion is Map ? bQuestion['question_order'] ?? 0 : 0;

      return aOrder.compareTo(bOrder);
    });

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return Container(
          padding: const EdgeInsets.all(24),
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
                Text(
                  questionnaireTitle(response),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Detalle de respuestas',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 18),
                _QuestionnaireResultSummary(
                  score: questionnaireScoreText(response),
                  interpretation: response['interpretation'] ?? '',
                  completedAt: readableDateTime(response['completed_at']),
                  phase: response['assigned_phase'] ?? '',
                  statusLabel: questionnaireStatusLabel(response),
                  statusColor: questionnaireStatusColor(response),
                ),
                const SizedBox(height: 18),
                if (answers.isEmpty)
                  const _EmptyCard(
                    text:
                        'No hay respuestas registradas para este cuestionario.',
                  )
                else
                  ...answers.map((answer) {
                    final question = answer['questionnaire_questions'];

                    final questionOrder = question is Map
                        ? question['question_order']?.toString() ?? ''
                        : '';

                    final questionText = question is Map
                        ? question['question_text']?.toString() ?? ''
                        : '';

                    final answerText = answer['answer_text']?.toString() ?? '';

                    final answerNumeric = answer['answer_numeric'];

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$questionOrder. $questionText',
                            style: const TextStyle(
                              color: AppTheme.textDark,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  answerText,
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.softBlue,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '$answerNumeric pts',
                                  style: const TextStyle(
                                    color: AppTheme.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  void selectSection(PatientDetailSection section) {
    setState(() {
      selectedSection = section;
    });
  }

  String sectionTitle(PatientDetailSection section) {
    switch (section) {
      case PatientDetailSection.overview:
        return 'Resumen';
      case PatientDetailSection.personalInfo:
        return 'Información personal';
      case PatientDetailSection.clinicalHistory:
        return 'Historial clínico';
      case PatientDetailSection.symptoms:
        return 'Bitácora de síntomas';
      case PatientDetailSection.exercises:
        return 'Ejercicios asignados';
      case PatientDetailSection.questionnaires:
        return 'Cuestionarios';
      case PatientDetailSection.clinicalScales:
        return 'Escalas clínicas';
      case PatientDetailSection.studies:
        return 'Estudios realizados';
    }
  }

  IconData sectionIcon(PatientDetailSection section) {
    switch (section) {
      case PatientDetailSection.overview:
        return Icons.dashboard_outlined;
      case PatientDetailSection.personalInfo:
        return Icons.person_outline;
      case PatientDetailSection.clinicalHistory:
        return Icons.history_edu_outlined;
      case PatientDetailSection.symptoms:
        return Icons.favorite_outline;
      case PatientDetailSection.exercises:
        return Icons.directions_walk_outlined;
      case PatientDetailSection.questionnaires:
        return Icons.assignment_outlined;
      case PatientDetailSection.clinicalScales:
        return Icons.fact_check_outlined;
      case PatientDetailSection.studies:
        return Icons.folder_copy_outlined;
    }
  }

  Widget buildSelectedContent() {
    switch (selectedSection) {
      case PatientDetailSection.overview:
        return buildOverviewSection();
      case PatientDetailSection.personalInfo:
        return buildPersonalInfoSection();
      case PatientDetailSection.clinicalHistory:
        return buildClinicalHistorySection();
      case PatientDetailSection.symptoms:
        return buildSymptomsSection();
      case PatientDetailSection.exercises:
        return buildExercisesSection();
      case PatientDetailSection.questionnaires:
        return buildQuestionnairesSection();
      case PatientDetailSection.clinicalScales:
        return buildClinicalScalesSection();
      case PatientDetailSection.studies:
        return buildStudiesSection();
    }
  }

  Widget buildOverviewSection() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _PatientHeader(
          name: patientName,
          email: widget.patientEmail,
          diagnosis: diagnosis,
          doctor: treatingDoctor,
          adherencePercent: adherencePercent,
          adherence: adherence,
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 760;

            final cards = [
              _MetricCard(
                title: 'Ejercicios',
                value: assignedExercises.length.toString(),
                subtitle: 'asignados',
                icon: Icons.directions_walk_outlined,
                color: Colors.teal,
              ),
              _MetricCard(
                title: 'Realizados',
                value: completedExercises.toString(),
                subtitle: 'registros',
                icon: Icons.check_circle_outline,
                color: AppTheme.success,
              ),
              _MetricCard(
                title: 'Cuestionarios',
                value: completedQuestionnaires.toString(),
                subtitle: 'completados',
                icon: Icons.assignment_turned_in_outlined,
                color: Colors.deepPurple,
              ),
              _MetricCard(
                title: 'Síntomas',
                value: symptomEntries.length.toString(),
                subtitle: 'registros',
                icon: Icons.favorite_outline,
                color: Colors.pink,
              ),
            ];

            if (isWide) {
              return Row(
                children: cards
                    .map(
                      (card) => Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: card,
                        ),
                      ),
                    )
                    .toList(),
              );
            }

            return Column(
              children: cards
                  .map(
                    (card) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: card,
                    ),
                  )
                  .toList(),
            );
          },
        ),
        const SizedBox(height: 18),
        _SectionContentHeader(
          title: 'Resumen clínico rápido',
          subtitle:
              'Vista general del paciente sin saturar el expediente. El detalle está organizado en la barra lateral.',
          icon: Icons.insights_outlined,
        ),
        const SizedBox(height: 12),
        _SummaryGrid(
          children: [
            _InfoTile(
              title: 'Diagnóstico principal',
              value: diagnosis,
              icon: Icons.medical_information_outlined,
            ),
            _InfoTile(
              title: 'Médico tratante',
              value: treatingDoctor,
              icon: Icons.badge_outlined,
            ),
            _InfoTile(
              title: 'Últimos síntomas',
              value: lastSymptomSummary(),
              icon: Icons.favorite_outline,
            ),
            _InfoTile(
              title: 'Último cuestionario',
              value: lastQuestionnaireSummary(),
              icon: Icons.assignment_outlined,
            ),
          ],
        ),
        const SizedBox(height: 24),
        _SectionContentHeader(
          title: 'Acciones frecuentes',
          subtitle: 'Asignación y revisión clínica rápida.',
          icon: Icons.bolt_outlined,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _ActionPill(
              label: 'Asignar ejercicio',
              icon: Icons.fitness_center_outlined,
              color: AppTheme.primary,
              onTap: openAssignExercise,
            ),
            _ActionPill(
              label: 'Asignar cuestionario',
              icon: Icons.assignment_outlined,
              color: Colors.deepPurple,
              onTap: openAssignScale,
            ),
            _ActionPill(
              label: 'Escala clínica',
              icon: Icons.fact_check_outlined,
              color: Colors.teal,
              onTap: openClinicianAssessment,
            ),
            _ActionPill(
              label: 'Estudios/PDFs',
              icon: Icons.folder_copy_outlined,
              color: Colors.orange,
              onTap: openStudyFiles,
            ),
          ],
        ),
      ],
    );
  }

  Widget buildPersonalInfoSection() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _SectionContentHeader(
          title: 'Información personal',
          subtitle: 'Datos básicos del paciente y diagnóstico registrado.',
          icon: Icons.person_outline,
          trailing: OutlinedButton.icon(
            onPressed: openEditPatient,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Editar'),
          ),
        ),
        const SizedBox(height: 16),
        _SummaryGrid(
          children: [
            _InfoTile(
              title: 'Nombre',
              value: patientName,
              icon: Icons.person_outline,
            ),
            _InfoTile(
              title: 'Correo',
              value: widget.patientEmail,
              icon: Icons.email_outlined,
            ),
            _InfoTile(
              title: 'Teléfono',
              value: patientPhone,
              icon: Icons.phone_outlined,
            ),
            _InfoTile(
              title: 'Fecha de nacimiento',
              value: readableDate(birthDate),
              icon: Icons.cake_outlined,
            ),
            _InfoTile(
              title: 'Rol',
              value: patientRole,
              icon: Icons.verified_user_outlined,
            ),
            _InfoTile(
              title: 'Médico tratante',
              value: treatingDoctor,
              icon: Icons.badge_outlined,
            ),
            _InfoTile(
              title: 'Diagnóstico principal',
              value: diagnosis,
              icon: Icons.medical_information_outlined,
            ),
          ],
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red,
            side: const BorderSide(color: Colors.red),
            padding: const EdgeInsets.symmetric(vertical: 18),
          ),
          onPressed: isRemovingPatient ? null : removePatientFromRoster,
          icon: isRemovingPatient
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.person_remove_outlined),
          label: Text(
            isRemovingPatient
                ? 'Eliminando paciente...'
                : 'Eliminar paciente de mi lista',
          ),
        ),
      ],
    );
  }

  Widget buildClinicalHistorySection() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _SectionContentHeader(
          title: 'Historial clínico',
          subtitle:
              'Notas de evolución médico-legales con fecha y hora automática.',
          icon: Icons.history_edu_outlined,
        ),
        const SizedBox(height: 16),
        _ActionWideCard(
          title: 'Notas de evolución',
          subtitle:
              'Abrir módulo de notas clínicas con fecha y hora automática, guardado en Supabase, listado cronológico e impresión.',
          icon: Icons.edit_note_outlined,
          color: AppTheme.primary,
          onTap: openClinicalNotes,
        ),
        const SizedBox(height: 16),
        _InfoTile(
          title: 'Diagnóstico principal actual',
          value: diagnosis,
          icon: Icons.medical_information_outlined,
        ),
      ],
    );
  }

  Widget buildSymptomsSection() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const _SectionContentHeader(
          title: 'Bitácora de síntomas',
          subtitle:
              'Registros agrupados por día, semana o mes para seguimiento clínico.',
          icon: Icons.favorite_outline,
        ),
        const SizedBox(height: 12),
        _SymptomModeSelector(
          value: symptomViewMode,
          onChanged: (value) {
            setState(() {
              symptomViewMode = value;
            });
          },
        ),
        const SizedBox(height: 12),
        if (symptomEntries.isEmpty)
          const _EmptyCard(
            text: 'Aún no hay registros de síntomas.',
          )
        else
          _SymptomClinicalTimeline(
            entries: symptomEntries,
            mode: symptomViewMode,
            dateBuilder: readableDate,
            dateTimeBuilder: readableDateTime,
            symptomsBuilder: symptomsFromEntry,
          ),
        const SizedBox(height: 32),
        const _SectionContentHeader(
          title: 'Bitácora reciente',
          subtitle: 'Últimos síntomas reportados por el paciente.',
          icon: Icons.event_note_outlined,
        ),
        const SizedBox(height: 12),
        if (symptomEntries.isEmpty)
          const _EmptyCard(
            text: 'Aún no hay bitácora registrada.',
          )
        else
          ...symptomEntries.take(8).map((entry) {
            return _SymptomCard(
              date: readableDateTime(entry['created_at']),
              symptoms: symptomsFromEntry(entry),
              otherText: entry['other_text'] ?? '',
              notes: entry['notes'] ?? '',
            );
          }),
      ],
    );
  }

  Widget buildExercisesSection() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _SectionContentHeader(
          title: 'Ejercicios asignados',
          subtitle:
              'Ejercicios activos, frecuencia, periodo indicado y registros de cumplimiento.',
          icon: Icons.directions_walk_outlined,
          trailing: FilledButton.icon(
            onPressed: openAssignExercise,
            icon: const Icon(Icons.add),
            label: const Text('Asignar'),
          ),
        ),
        const SizedBox(height: 16),
        if (assignedExercises.isEmpty && exerciseLogs.isEmpty)
          const _EmptyCard(
            text: 'Aún no hay ejercicios registrados.',
          )
        else
          ..._buildExerciseCards(),
      ],
    );
  }

  Widget buildQuestionnairesSection() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _SectionContentHeader(
          title: 'Cuestionarios',
          subtitle:
              'Cuestionarios asignados al paciente, puntajes e interpretación visibles solo para médico.',
          icon: Icons.assignment_outlined,
          trailing: FilledButton.icon(
            onPressed: openAssignScale,
            icon: const Icon(Icons.add),
            label: const Text('Asignar'),
          ),
        ),
        const SizedBox(height: 16),
        if (questionnaireResponses.isEmpty)
          const _EmptyCard(
            text: 'Aún no hay cuestionarios asignados o respondidos.',
          )
        else
          ...questionnairesByName.entries.map((entry) {
            return _QuestionnaireEvolutionCard(
              title: entry.key,
              responses: entry.value,
              scoreBuilder: questionnaireScore,
              scoreTextBuilder: questionnaireScoreText,
              dateBuilder: readableDate,
              statusLabelBuilder: questionnaireStatusLabel,
              statusColorBuilder: questionnaireStatusColor,
              onOpenAnswers: openQuestionnaireAnswers,
            );
          }),
      ],
    );
  }

  Widget buildClinicalScalesSection() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _SectionContentHeader(
          title: 'Escalas clínicas',
          subtitle:
              'Pruebas aplicadas por el médico: TUG, DGI, Berg, marcha, estancia unipodal e integración sensorial.',
          icon: Icons.fact_check_outlined,
          trailing: FilledButton.icon(
            onPressed: openClinicianAssessment,
            icon: const Icon(Icons.add),
            label: const Text('Aplicar'),
          ),
        ),
        const SizedBox(height: 16),
        const _PlaceholderModuleCard(
          icon: Icons.fact_check_outlined,
          title: 'Módulo de escalas clínicas',
          body:
              'Este apartado queda separado de cuestionarios. Aquí se irán mostrando las escalas aplicadas por el médico y su evolución por fechas.',
        ),
        const SizedBox(height: 12),
        _ActionWideCard(
          title: 'Abrir captura de escala clínica',
          subtitle: 'Registrar una prueba aplicada por el médico.',
          icon: Icons.open_in_new_outlined,
          color: Colors.teal,
          onTap: openClinicianAssessment,
        ),
      ],
    );
  }

  Widget buildStudiesSection() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _SectionContentHeader(
          title: 'Estudios realizados',
          subtitle:
              'Carga y consulta de PDFs: audiometría, VNG, VEMP, VHIT, posturografía o reportes externos.',
          icon: Icons.folder_copy_outlined,
          trailing: FilledButton.icon(
            onPressed: openStudyFiles,
            icon: const Icon(Icons.folder_open_outlined),
            label: const Text('Abrir'),
          ),
        ),
        const SizedBox(height: 16),
        _ActionWideCard(
          title: 'Gestionar estudios/PDFs',
          subtitle: 'Subir, visualizar o descargar documentos del expediente.',
          icon: Icons.picture_as_pdf_outlined,
          color: Colors.orange,
          onTap: openStudyFiles,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sections = PatientDetailSection.values;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Expediente del paciente'),
        actions: [
          IconButton(
            tooltip: 'Eliminar paciente de mi lista',
            onPressed: isRemovingPatient ? null : removePatientFromRoster,
            icon: isRemovingPatient
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.person_remove_outlined,
                    color: Colors.red,
                  ),
          ),
          IconButton(
            tooltip: 'Editar paciente',
            icon: const Icon(Icons.edit_outlined),
            onPressed: openEditPatient,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 900;

                if (isWide) {
                  return Row(
                    children: [
                      _PatientSidebar(
                        patientName: patientName,
                        patientEmail: widget.patientEmail,
                        selectedSection: selectedSection,
                        sections: sections,
                        sectionTitle: sectionTitle,
                        sectionIcon: sectionIcon,
                        onSelect: selectSection,
                        onGoHome: () => Navigator.pop(context),
                      ),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: loadPatientData,
                          child: buildSelectedContent(),
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  children: [
                    _CompactSectionSelector(
                      selectedSection: selectedSection,
                      sections: sections,
                      sectionTitle: sectionTitle,
                      sectionIcon: sectionIcon,
                      onSelect: selectSection,
                      onGoHome: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: loadPatientData,
                        child: buildSelectedContent(),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  List<Widget> _buildExerciseCards() {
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

      final local = parsed.toLocal();
      return DateTime(local.year, local.month, local.day);
    }

    String dateKey(DateTime date) {
      final year = date.year.toString().padLeft(4, '0');
      final month = date.month.toString().padLeft(2, '0');
      final day = date.day.toString().padLeft(2, '0');

      return '$year-$month-$day';
    }

    String readableKeyDate(String key) {
      final parsed = DateTime.tryParse(key);
      if (parsed == null) return key;

      final day = parsed.day.toString().padLeft(2, '0');
      final month = parsed.month.toString().padLeft(2, '0');

      return '$day/$month';
    }

    DateTime? dateFromLog(dynamic log) {
      final logDate = parseDateOnly(log['log_date']);

      if (logDate != null) return logDate;

      final startedAt = parseDateOnly(log['started_at']);

      if (startedAt != null) return startedAt;

      return parseDateOnly(log['created_at']);
    }

    bool isWithinRange(DateTime date, DateTime start, DateTime end) {
      return !date.isBefore(start) && !date.isAfter(end);
    }

    int inclusiveDays(DateTime start, DateTime end) {
      if (end.isBefore(start)) return 0;

      return end.difference(start).inDays + 1;
    }

    final assignedNames = assignedExercises
        .map(
          (exercise) =>
              exercise['exercise_name'] ??
              exercise['title'] ??
              exercise['name'] ??
              'Ejercicio',
        )
        .toSet()
        .toList();

    final logNames = exercisesByName.keys.toList();

    final allNames = {
      ...assignedNames,
      ...logNames,
    }.toList();

    return allNames.map((name) {
      final assigned = assignedExercises.where((exercise) {
        final exerciseName =
            exercise['exercise_name'] ?? exercise['title'] ?? exercise['name'];

        return exerciseName == name;
      }).toList();

      final assignedExercise = assigned.isNotEmpty ? assigned.first : null;
      final assignedId = assignedExercise?['id']?.toString() ?? '';

      final logs = exerciseLogs.where((log) {
        final logAssignedId = log['assigned_exercise_id']?.toString() ?? '';
        final logName =
            log['exercise_name'] ?? log['title'] ?? log['name'] ?? '';

        if (assignedId.isNotEmpty && logAssignedId.isNotEmpty) {
          return logAssignedId == assignedId;
        }

        return logName.toString() == name.toString();
      }).toList();

      final frequency = assignedExercise != null
          ? assignedExercise['frequency'] ??
              assignedExercise['dosage'] ??
              assignedExercise['indications'] ??
              'Frecuencia no especificada'
          : 'Sin indicación registrada';

      final startDateText =
          assignedExercise != null ? assignedExercise['start_date'] : '';
      final endDateText =
          assignedExercise != null ? assignedExercise['end_date'] : '';
      final isActive =
          assignedExercise != null ? assignedExercise['is_active'] : true;

      final today = todayOnly();

      final startDate = parseDateOnly(startDateText);
      final endDate = parseDateOnly(endDateText);

      final datedLogs = logs.where((log) => dateFromLog(log) != null).toList();

      DateTime? earliestLogDate;

      for (final log in datedLogs) {
        final date = dateFromLog(log);
        if (date == null) continue;

        if (earliestLogDate == null || date.isBefore(earliestLogDate!)) {
          earliestLogDate = date;
        }
      }

      final effectiveStart = startDate ?? earliestLogDate ?? today;
      final rawEnd = endDate ?? today;
      final effectiveEnd = rawEnd.isAfter(today) ? today : rawEnd;

      final expectedDays = inclusiveDays(effectiveStart, effectiveEnd);

      final Map<String, dynamic> latestLogByDate = {};

      for (final log in logs) {
        final date = dateFromLog(log);
        if (date == null) continue;

        if (expectedDays > 0 &&
            !isWithinRange(date, effectiveStart, effectiveEnd)) {
          continue;
        }

        final key = dateKey(date);

        if (!latestLogByDate.containsKey(key)) {
          latestLogByDate[key] = log;
        }
      }

      final completedDays = latestLogByDate.values.where((log) {
        return log['status']?.toString() == 'COMPLETED';
      }).length;

      final pendingDays = math.max(expectedDays - completedDays, 0);

      final adherencePercent = expectedDays == 0
          ? 0
          : ((completedDays / expectedDays) * 100).round();

      final recentKeys = latestLogByDate.keys.toList()
        ..sort((a, b) => b.compareTo(a));

      final recentLogs = recentKeys.take(5).map((key) {
        final log = latestLogByDate[key];
        final status = log['status']?.toString() ?? '';

        final label = status == 'COMPLETED' ? 'Realizado' : 'Pendiente';

        return '${readableKeyDate(key)} · $label';
      }).toList();

      return _ExerciseTrackingCard(
        name: name.toString(),
        frequency: frequency.toString(),
        completed: completedDays,
        totalLogs: logs.length,
        expectedDays: expectedDays,
        pendingDays: pendingDays,
        adherencePercent: adherencePercent,
        recentLogs: recentLogs,
        startDate: startDateText?.toString() ?? '',
        endDate: endDateText?.toString() ?? '',
        isActive: isActive == true,
      );
    }).toList();
  }
}

class _PatientSidebar extends StatelessWidget {
  final String patientName;
  final String patientEmail;
  final PatientDetailSection selectedSection;
  final List<PatientDetailSection> sections;
  final String Function(PatientDetailSection section) sectionTitle;
  final IconData Function(PatientDetailSection section) sectionIcon;
  final ValueChanged<PatientDetailSection> onSelect;
  final VoidCallback onGoHome;

  const _PatientSidebar({
    required this.patientName,
    required this.patientEmail,
    required this.selectedSection,
    required this.sections,
    required this.sectionTitle,
    required this.sectionIcon,
    required this.onSelect,
    required this.onGoHome,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 292,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          right: BorderSide(
            color: AppTheme.softBlue.withOpacity(0.8),
          ),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 22,
                backgroundColor: AppTheme.softBlue,
                child: Icon(
                  Icons.fact_check_outlined,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Equilibra',
                  style: TextStyle(
                    color: AppTheme.primaryDark,
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onGoHome,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.home_outlined,
                    color: AppTheme.primary,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Inicio',
                      style: TextStyle(
                        color: AppTheme.textDark,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.logout_outlined,
                    color: AppTheme.textMuted,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  AppTheme.primary,
                  AppTheme.secondary,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: Colors.white24,
                  child: Icon(
                    Icons.person,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Perfil del paciente',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        patientName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        patientEmail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: ListView(
              children: sections.map((section) {
                return _SidebarItem(
                  icon: sectionIcon(section),
                  title: sectionTitle(section),
                  selected: selectedSection == section,
                  onTap: () => onSelect(section),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactSectionSelector extends StatelessWidget {
  final PatientDetailSection selectedSection;
  final List<PatientDetailSection> sections;
  final String Function(PatientDetailSection section) sectionTitle;
  final IconData Function(PatientDetailSection section) sectionIcon;
  final ValueChanged<PatientDetailSection> onSelect;
  final VoidCallback onGoHome;

  const _CompactSectionSelector({
    required this.selectedSection,
    required this.sections,
    required this.sectionTitle,
    required this.sectionIcon,
    required this.onSelect,
    required this.onGoHome,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        children: [
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: onGoHome,
                icon: const Icon(Icons.home_outlined),
                label: const Text('Inicio'),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Perfil del paciente',
                  style: TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemBuilder: (context, index) {
                final section = sections[index];
                final selected = selectedSection == section;

                return ChoiceChip(
                  selected: selected,
                  avatar: Icon(
                    sectionIcon(section),
                    size: 17,
                    color: selected ? AppTheme.primary : AppTheme.textMuted,
                  ),
                  label: Text(sectionTitle(section)),
                  onSelected: (_) => onSelect(section),
                  selectedColor: AppTheme.softBlue,
                  backgroundColor: AppTheme.background,
                  side: BorderSide(
                    color: selected ? AppTheme.primary : Colors.transparent,
                  ),
                  labelStyle: TextStyle(
                    color: selected ? AppTheme.primaryDark : AppTheme.textMuted,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                  ),
                );
              },
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemCount: sections.length,
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppTheme.softBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? AppTheme.primary.withOpacity(0.25)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: selected ? AppTheme.primary : AppTheme.textMuted,
                size: 21,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: selected ? AppTheme.primaryDark : AppTheme.textDark,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                    fontSize: 14,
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

class _SectionContentHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget? trailing;

  const _SectionContentHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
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
                title,
                style: const TextStyle(
                  color: AppTheme.textDark,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 14,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 14),
          trailing!,
        ],
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withOpacity(0.13),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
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

class _SummaryGrid extends StatelessWidget {
  final List<Widget> children;

  const _SummaryGrid({
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 760;

        if (!isWide) {
          return Column(
            children: children
                .map(
                  (child) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: child,
                  ),
                )
                .toList(),
          );
        }

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: children.map((child) {
            return SizedBox(
              width: (constraints.maxWidth - 12) / 2,
              child: child,
            );
          }).toList(),
        );
      },
    );
  }
}

class _InfoTile extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _InfoTile({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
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
                  title,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value.toString().trim().isEmpty
                      ? 'Sin dato registrado'
                      : value,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    height: 1.25,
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

class _ActionPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionPill({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      onPressed: onTap,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

class _ActionWideCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionWideCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withOpacity(0.13),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppTheme.textDark,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: AppTheme.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaceholderModuleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const _PlaceholderModuleCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.softBlue,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppTheme.primary.withOpacity(0.18),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: Colors.white,
            child: Icon(icon, color: AppTheme.primary),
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
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  body,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    height: 1.35,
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

class SymptomStyle {
  final Color color;
  final int lane;

  const SymptomStyle({
    required this.color,
    required this.lane,
  });
}

String normalizedSymptom(String symptom) {
  final text = symptom.trim();

  switch (text) {
    case 'VÃ©rtigo':
      return 'Vértigo';
    case 'Cambios en la audiciÃ³n':
      return 'Cambios en la audición';
    case 'PresiÃ³n Ã³tica':
      return 'Presión ótica';
    default:
      return text;
  }
}

SymptomStyle symptomStyle(String symptom) {
  final normalized = normalizedSymptom(symptom);

  switch (normalized) {
    case 'Vértigo':
      return const SymptomStyle(color: Color(0xFF2F6F8F), lane: 0);
    case 'Mareo':
      return const SymptomStyle(color: Color(0xFFF2A65A), lane: 1);
    case 'Inestabilidad al caminar':
      return const SymptomStyle(color: Color(0xFF4CAF88), lane: 2);
    case 'Cambios en la audición':
      return const SymptomStyle(color: Color(0xFF5D8AA8), lane: 3);
    case 'Zumbidos':
      return const SymptomStyle(color: Color(0xFF9575CD), lane: 4);
    case 'Presión ótica':
      return const SymptomStyle(color: Color(0xFF8D6E63), lane: 5);
    case 'Dolor de cabeza':
      return const SymptomStyle(color: Color(0xFFE57373), lane: 6);
    case 'Otro':
      return const SymptomStyle(color: Color(0xFF78909C), lane: 7);
    default:
      return const SymptomStyle(color: AppTheme.primary, lane: 7);
  }
}

class _PatientHeader extends StatelessWidget {
  final String name;
  final String email;
  final String diagnosis;
  final String doctor;
  final int adherencePercent;
  final double adherence;

  const _PatientHeader({
    required this.name,
    required this.email,
    required this.diagnosis,
    required this.doctor,
    required this.adherencePercent,
    required this.adherence,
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
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 38,
                backgroundColor: Colors.white24,
                child: Icon(
                  Icons.person,
                  color: Colors.white,
                  size: 42,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _HeaderChip(
                  icon: Icons.medical_information_outlined,
                  label: diagnosis,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeaderChip(
                  icon: Icons.badge_outlined,
                  label: doctor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              SizedBox(
                width: 82,
                height: 82,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: adherence,
                      strokeWidth: 9,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppTheme.accent,
                      ),
                    ),
                    Text(
                      '$adherencePercent%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 19,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              const Expanded(
                child: Text(
                  'Adherencia global según ejercicios realizados.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeaderChip({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SymptomModeSelector extends StatelessWidget {
  final SymptomViewMode value;
  final ValueChanged<SymptomViewMode> onChanged;

  const _SymptomModeSelector({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<SymptomViewMode>(
      selected: {value},
      onSelectionChanged: (selection) {
        onChanged(selection.first);
      },
      segments: const [
        ButtonSegment(
          value: SymptomViewMode.daily,
          label: Text('Diario'),
        ),
        ButtonSegment(
          value: SymptomViewMode.weekly,
          label: Text('Semanal'),
        ),
        ButtonSegment(
          value: SymptomViewMode.monthly,
          label: Text('Mensual'),
        ),
      ],
    );
  }
}

class _SymptomClinicalTimeline extends StatelessWidget {
  final List<dynamic> entries;
  final SymptomViewMode mode;
  final String Function(dynamic dateText) dateBuilder;
  final String Function(dynamic dateText) dateTimeBuilder;
  final List<String> Function(dynamic entry) symptomsBuilder;

  const _SymptomClinicalTimeline({
    required this.entries,
    required this.mode,
    required this.dateBuilder,
    required this.dateTimeBuilder,
    required this.symptomsBuilder,
  });

  DateTime? parsedDate(dynamic entry) {
    return DateTime.tryParse(entry['created_at']?.toString() ?? '')?.toLocal();
  }

  DateTime startOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  DateTime startOfWeek(DateTime date) {
    final day = startOfDay(date);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  DateTime startOfMonth(DateTime date) {
    return DateTime(date.year, date.month, 1);
  }

  String shortDay(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month';
  }

  String shortMonth(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    return '$month/${date.year}';
  }

  String titleForMode() {
    switch (mode) {
      case SymptomViewMode.daily:
        return 'Registros por día';
      case SymptomViewMode.weekly:
        return 'Registros por semana';
      case SymptomViewMode.monthly:
        return 'Registros por mes';
    }
  }

  String subtitleForMode() {
    switch (mode) {
      case SymptomViewMode.daily:
        return 'Últimos 14 días. Útil para identificar crisis o exacerbaciones recientes.';
      case SymptomViewMode.weekly:
        return 'Últimas 8 semanas. Útil para ver tendencia clínica semanal.';
      case SymptomViewMode.monthly:
        return 'Últimos 6 meses. Útil para seguimiento longitudinal.';
    }
  }

  List<_SymptomBucket> buildBuckets() {
    final now = DateTime.now();
    final List<_SymptomBucket> buckets = [];

    switch (mode) {
      case SymptomViewMode.daily:
        for (int i = 13; i >= 0; i--) {
          final start = startOfDay(now.subtract(Duration(days: i)));
          final end = start.add(const Duration(days: 1));
          buckets.add(
            _SymptomBucket(
              label: shortDay(start),
              fullLabel: dateBuilder(start.toIso8601String()),
              start: start,
              end: end,
              entries: [],
            ),
          );
        }
        break;
      case SymptomViewMode.weekly:
        final currentWeek = startOfWeek(now);
        for (int i = 7; i >= 0; i--) {
          final start = currentWeek.subtract(Duration(days: i * 7));
          final end = start.add(const Duration(days: 7));
          final endLabel = end.subtract(const Duration(days: 1));
          buckets.add(
            _SymptomBucket(
              label: '${shortDay(start)}',
              fullLabel: '${shortDay(start)} - ${shortDay(endLabel)}',
              start: start,
              end: end,
              entries: [],
            ),
          );
        }
        break;
      case SymptomViewMode.monthly:
        final currentMonth = startOfMonth(now);
        for (int i = 5; i >= 0; i--) {
          final start = DateTime(currentMonth.year, currentMonth.month - i, 1);
          final end = DateTime(start.year, start.month + 1, 1);
          buckets.add(
            _SymptomBucket(
              label: shortMonth(start),
              fullLabel: shortMonth(start),
              start: start,
              end: end,
              entries: [],
            ),
          );
        }
        break;
    }

    for (final entry in entries) {
      final date = parsedDate(entry);
      if (date == null) continue;

      for (final bucket in buckets) {
        if (!date.isBefore(bucket.start) && date.isBefore(bucket.end)) {
          bucket.entries.add(entry);
          break;
        }
      }
    }

    return buckets;
  }

  List<dynamic> sortedEntries() {
    final valid = entries.where((entry) => parsedDate(entry) != null).toList();

    valid.sort((a, b) {
      final aDate = parsedDate(a)!;
      final bDate = parsedDate(b)!;
      return bDate.compareTo(aDate);
    });

    return valid;
  }

  int totalSymptomsInEntries(List<dynamic> items) {
    int total = 0;

    for (final entry in items) {
      total += symptomsBuilder(entry).length;
    }

    return total;
  }

  void showBucketDetail(BuildContext context, _SymptomBucket bucket) {
    final bucketEntries = [...bucket.entries];

    bucketEntries.sort((a, b) {
      final aDate = parsedDate(a)!;
      final bDate = parsedDate(b)!;
      return bDate.compareTo(aDate);
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
          decoration: const BoxDecoration(
            color: AppTheme.background,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(30),
            ),
          ),
          child: SafeArea(
            child: DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.78,
              minChildSize: 0.45,
              maxChildSize: 0.92,
              builder: (context, scrollController) {
                return ListView(
                  controller: scrollController,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            bucket.fullLabel,
                            style: const TextStyle(
                              color: AppTheme.textDark,
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${bucket.entries.length} registro(s) · ${totalSymptomsInEntries(bucket.entries)} síntoma(s) reportado(s)',
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (bucketEntries.isEmpty)
                      const _EmptyCard(
                        text: 'No hay síntomas registrados en este periodo.',
                      )
                    else
                      ...bucketEntries.map((entry) {
                        return _SymptomClinicalCard(
                          entry: entry,
                          dateTimeBuilder: dateTimeBuilder,
                          symptomsBuilder: symptomsBuilder,
                        );
                      }),
                    const SizedBox(height: 20),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final buckets = buildBuckets();
    final recentEntries = sortedEntries().take(8).toList();
    final totalRegisters = entries.length;
    final totalSymptoms = totalSymptomsInEntries(entries);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titleForMode(),
                style: const TextStyle(
                  color: AppTheme.textDark,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitleForMode(),
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MiniBadge(
                    label: '$totalRegisters registro(s)',
                    color: AppTheme.primary,
                  ),
                  _MiniBadge(
                    label: '$totalSymptoms síntoma(s)',
                    color: AppTheme.success,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 260,
                child: _SymptomReadableChart(
                  buckets: buckets,
                  onTapBucket: (bucket) => showBucketDetail(context, bucket),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Toca una barra para ver los registros de ese periodo.',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Detalle clínico reciente',
          style: TextStyle(
            color: AppTheme.textDark,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        ...recentEntries.map((entry) {
          return _SymptomClinicalCard(
            entry: entry,
            dateTimeBuilder: dateTimeBuilder,
            symptomsBuilder: symptomsBuilder,
          );
        }),
      ],
    );
  }
}

class _SymptomBucket {
  final String label;
  final String fullLabel;
  final DateTime start;
  final DateTime end;
  final List<dynamic> entries;

  const _SymptomBucket({
    required this.label,
    required this.fullLabel,
    required this.start,
    required this.end,
    required this.entries,
  });
}

class _SymptomReadableChart extends StatelessWidget {
  final List<_SymptomBucket> buckets;
  final void Function(_SymptomBucket bucket) onTapBucket;

  const _SymptomReadableChart({
    required this.buckets,
    required this.onTapBucket,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final chartHeight = constraints.maxHeight;
        final chartWidth = constraints.maxWidth;

        return Stack(
          children: [
            CustomPaint(
              size: Size(chartWidth, chartHeight),
              painter: _SymptomReadableChartPainter(
                buckets: buckets,
              ),
            ),
            ..._buildTapZones(chartWidth, chartHeight),
          ],
        );
      },
    );
  }

  List<Widget> _buildTapZones(double width, double height) {
    if (buckets.isEmpty) return [];

    const leftPadding = 40.0;
    const rightPadding = 16.0;
    const topPadding = 18.0;
    const bottomPadding = 54.0;

    final usableWidth = width - leftPadding - rightPadding;
    final barSpace = usableWidth / buckets.length;

    return List.generate(buckets.length, (index) {
      final left = leftPadding + (barSpace * index);
      final bucket = buckets[index];

      return Positioned(
        left: left,
        top: topPadding,
        width: barSpace,
        height: height - topPadding - bottomPadding,
        child: InkWell(
          onTap: () => onTapBucket(bucket),
          child: const SizedBox.expand(),
        ),
      );
    });
  }
}

class _SymptomReadableChartPainter extends CustomPainter {
  final List<_SymptomBucket> buckets;

  _SymptomReadableChartPainter({
    required this.buckets,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;

    const leftPadding = 40.0;
    const rightPadding = 16.0;
    const topPadding = 18.0;
    const bottomPadding = 54.0;

    final chartLeft = leftPadding;
    final chartRight = size.width - rightPadding;
    final chartTop = topPadding;
    final chartBottom = size.height - bottomPadding;

    final axisPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1;

    final gridPaint = Paint()
      ..color = Colors.grey.shade200
      ..strokeWidth = 1;

    final barPaint = Paint()
      ..color = AppTheme.primary.withOpacity(0.72)
      ..style = PaintingStyle.fill;

    final emptyBarPaint = Paint()
      ..color = AppTheme.softBlue
      ..style = PaintingStyle.fill;

    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );

    final maxCount = math.max(
      buckets.map((bucket) => bucket.entries.length).fold<int>(0, math.max),
      1,
    );

    final roundedMax = math.max(maxCount, 1);

    for (int i = 0; i <= roundedMax; i++) {
      final y = chartBottom -
          ((chartBottom - chartTop) * (i / math.max(roundedMax, 1)));

      canvas.drawLine(
        Offset(chartLeft, y),
        Offset(chartRight, y),
        gridPaint,
      );

      textPainter.text = TextSpan(
        text: '$i',
        style: const TextStyle(
          color: AppTheme.textMuted,
          fontSize: 10,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(chartLeft - textPainter.width - 6, y - 6),
      );
    }

    canvas.drawLine(
      Offset(chartLeft, chartBottom),
      Offset(chartRight, chartBottom),
      axisPaint,
    );

    canvas.drawLine(
      Offset(chartLeft, chartTop),
      Offset(chartLeft, chartBottom),
      axisPaint,
    );

    final barSpace = (chartRight - chartLeft) / buckets.length;
    final barWidth = math.min(24.0, barSpace * 0.55);

    for (int i = 0; i < buckets.length; i++) {
      final bucket = buckets[i];
      final count = bucket.entries.length;

      final centerX = chartLeft + (barSpace * i) + (barSpace / 2);
      final barHeight =
          count == 0 ? 3.0 : (chartBottom - chartTop) * (count / roundedMax);

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          centerX - (barWidth / 2),
          chartBottom - barHeight,
          barWidth,
          barHeight,
        ),
        const Radius.circular(8),
      );

      canvas.drawRRect(
        rect,
        count == 0 ? emptyBarPaint : barPaint,
      );

      textPainter.text = TextSpan(
        text: count.toString(),
        style: TextStyle(
          color: count == 0 ? AppTheme.textMuted : AppTheme.primaryDark,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(centerX - (textPainter.width / 2), chartBottom - barHeight - 18),
      );

      textPainter.text = TextSpan(
        text: bucket.label,
        style: const TextStyle(
          color: AppTheme.textMuted,
          fontSize: 10,
        ),
      );
      textPainter.layout(maxWidth: barSpace);
      textPainter.paint(
        canvas,
        Offset(centerX - (textPainter.width / 2), chartBottom + 8),
      );
    }

    textPainter.text = const TextSpan(
      text: 'Registros',
      style: TextStyle(
        color: AppTheme.textMuted,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    canvas.save();
    canvas.translate(4, chartTop + ((chartBottom - chartTop) / 2));
    canvas.rotate(-math.pi / 2);
    textPainter.paint(canvas, Offset(-textPainter.width / 2, 0));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _SymptomClinicalCard extends StatelessWidget {
  final dynamic entry;
  final String Function(dynamic dateText) dateTimeBuilder;
  final List<String> Function(dynamic entry) symptomsBuilder;

  const _SymptomClinicalCard({
    required this.entry,
    required this.dateTimeBuilder,
    required this.symptomsBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final symptoms = symptomsBuilder(entry)
        .map(normalizedSymptom)
        .where((item) => item.trim().isNotEmpty)
        .toList();

    final otherText = entry['other_text']?.toString().trim() ?? '';
    final notes = entry['notes']?.toString().trim() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            backgroundColor: AppTheme.softBlue,
            child: Icon(
              Icons.event_note_outlined,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dateTimeBuilder(entry['created_at']),
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                if (symptoms.isEmpty)
                  const Text(
                    'Sin síntomas seleccionados.',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13,
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: symptoms.map((symptom) {
                      final style = symptomStyle(symptom);

                      return _SymptomChip(
                        label: symptom,
                        color: style.color,
                      );
                    }).toList(),
                  ),
                if (otherText.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Otro: $otherText',
                    style: const TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ],
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Notas: $notes',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseTrackingCard extends StatelessWidget {
  final String name;
  final String frequency;
  final int completed;
  final int totalLogs;
  final int expectedDays;
  final int pendingDays;
  final int adherencePercent;
  final List<String> recentLogs;
  final String startDate;
  final String endDate;
  final bool isActive;

  const _ExerciseTrackingCard({
    required this.name,
    required this.frequency,
    required this.completed,
    required this.totalLogs,
    required this.expectedDays,
    required this.pendingDays,
    required this.adherencePercent,
    required this.recentLogs,
    required this.startDate,
    required this.endDate,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final progress = expectedDays == 0 ? 0.0 : completed / expectedDays;

    String periodText = '';

    if (startDate.isNotEmpty && endDate.isNotEmpty) {
      periodText = 'Programa: $startDate al $endDate';
    } else if (startDate.isNotEmpty) {
      periodText = 'Inicio: $startDate';
    } else if (endDate.isNotEmpty) {
      periodText = 'Termina: $endDate';
    }

    Color adherenceColor = AppTheme.success;

    if (adherencePercent < 50) {
      adherenceColor = Colors.red;
    } else if (adherencePercent < 80) {
      adherenceColor = Colors.orange;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: adherenceColor.withOpacity(0.10),
        ),
        boxShadow: [
          BoxShadow(
            color: adherenceColor.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: adherenceColor.withOpacity(0.12),
            child: Icon(
              Icons.directions_walk,
              color: adherenceColor,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                    ),
                    _MiniBadge(
                      label: isActive ? 'Activo' : 'Inactivo',
                      color: isActive ? AppTheme.success : AppTheme.textMuted,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  frequency,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                    height: 1.3,
                  ),
                ),
                if (periodText.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    periodText,
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        value: progress.clamp(0.0, 1.0),
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(99),
                        backgroundColor: AppTheme.background,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          adherenceColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '$adherencePercent%',
                      style: TextStyle(
                        color: adherenceColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _MiniBadge(
                      label: '$completed realizado(s)',
                      color: AppTheme.success,
                    ),
                    _MiniBadge(
                      label: '$pendingDays pendiente(s)',
                      color:
                          pendingDays == 0 ? AppTheme.success : Colors.orange,
                    ),
                    _MiniBadge(
                      label: '$expectedDays día(s) esperados',
                      color: AppTheme.primary,
                    ),
                    _MiniBadge(
                      label: '$totalLogs registro(s)',
                      color: Colors.deepPurple,
                    ),
                  ],
                ),
                if (recentLogs.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Últimos registros',
                    style: TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: recentLogs.map((item) {
                      final isCompleted = item.contains('Realizado');

                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isCompleted
                              ? AppTheme.success.withOpacity(0.10)
                              : Colors.orange.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          item,
                          style: TextStyle(
                            color: isCompleted
                                ? AppTheme.success
                                : Colors.orange.shade800,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestionnaireResultSummary extends StatelessWidget {
  final String score;
  final String interpretation;
  final String completedAt;
  final String phase;
  final String statusLabel;
  final Color statusColor;

  const _QuestionnaireResultSummary({
    required this.score,
    required this.interpretation,
    required this.completedAt,
    required this.phase,
    required this.statusLabel,
    required this.statusColor,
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MiniBadge(
                label: statusLabel,
                color: statusColor,
              ),
              if (phase.toString().trim().isNotEmpty)
                _MiniBadge(
                  label: 'Fase: $phase',
                  color: AppTheme.primary,
                ),
              if (completedAt.toString().trim().isNotEmpty)
                _MiniBadge(
                  label: completedAt,
                  color: AppTheme.textMuted,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Puntaje: $score',
            style: const TextStyle(
              color: AppTheme.textDark,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (interpretation.toString().trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              interpretation,
              style: const TextStyle(
                color: AppTheme.textMuted,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuestionnaireEvolutionCard extends StatelessWidget {
  final String title;
  final List<dynamic> responses;
  final double Function(dynamic response) scoreBuilder;
  final String Function(dynamic response) scoreTextBuilder;
  final String Function(dynamic dateText) dateBuilder;
  final String Function(dynamic response) statusLabelBuilder;
  final Color Function(dynamic response) statusColorBuilder;
  final void Function(dynamic response) onOpenAnswers;

  const _QuestionnaireEvolutionCard({
    required this.title,
    required this.responses,
    required this.scoreBuilder,
    required this.scoreTextBuilder,
    required this.dateBuilder,
    required this.statusLabelBuilder,
    required this.statusColorBuilder,
    required this.onOpenAnswers,
  });

  List<dynamic> sortedResponses() {
    final sorted = [...responses];

    sorted.sort((a, b) {
      final aDate = DateTime.tryParse(
            (a['created_at'] ?? a['completed_at'] ?? '').toString(),
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0);

      final bDate = DateTime.tryParse(
            (b['created_at'] ?? b['completed_at'] ?? '').toString(),
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0);

      return aDate.compareTo(bDate);
    });

    return sorted;
  }

  List<dynamic> completedResponses(List<dynamic> sorted) {
    return sorted
        .where((item) => item['status']?.toString() == 'COMPLETED')
        .toList();
  }

  String dateForResponse(dynamic response) {
    return dateBuilder(response['created_at'] ?? response['completed_at']);
  }

  @override
  Widget build(BuildContext context) {
    final sorted = sortedResponses();
    final completed = completedResponses(sorted);

    final latest = completed.isNotEmpty ? completed.last : null;

    final scores = completed.map(scoreBuilder).toList();

    final latestScore = latest == null ? '—' : scoreTextBuilder(latest);

    final maxScore = scores.isEmpty
        ? '—'
        : scores.reduce(math.max).toStringAsFixed(
              scores.reduce(math.max) == scores.reduce(math.max).roundToDouble()
                  ? 0
                  : 1,
            );

    final minScore = scores.isEmpty
        ? '—'
        : scores.reduce(math.min).toStringAsFixed(
              scores.reduce(math.min) == scores.reduce(math.min).roundToDouble()
                  ? 0
                  : 1,
            );

    final pendingCount =
        sorted.where((item) => item['status']?.toString() == 'PENDING').length;

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white,
            AppTheme.softBlue.withOpacity(0.45),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppTheme.primary.withOpacity(0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: Colors.deepPurple.withOpacity(0.12),
                child: const Icon(
                  Icons.assignment_turned_in_outlined,
                  color: Colors.deepPurple,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${completed.length} completado(s)'
                      '${pendingCount > 0 ? ' · $pendingCount pendiente(s)' : ''}',
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (latest != null)
                _MiniBadge(
                  label: 'Último: $latestScore pts',
                  color: Colors.teal,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MiniBadge(
                label: '${sorted.length} registro(s)',
                color: AppTheme.primary,
              ),
              if (completed.isNotEmpty)
                _MiniBadge(
                  label: 'Máx: $maxScore pts',
                  color: AppTheme.success,
                ),
              if (completed.isNotEmpty)
                _MiniBadge(
                  label: 'Mín: $minScore pts',
                  color: Colors.orange,
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (completed.length >= 2)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.deepPurple.withOpacity(0.08),
                    Colors.teal.withOpacity(0.06),
                    Colors.white,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppTheme.primary.withOpacity(0.10),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: AppTheme.softBlue,
                        child: Icon(
                          Icons.show_chart_outlined,
                          color: AppTheme.primary,
                          size: 20,
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Evolución del puntaje',
                              style: TextStyle(
                                color: AppTheme.primaryDark,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Cada punto muestra el puntaje registrado por fecha.',
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 185,
                    child: _QuestionnaireLineChart(
                      responses: completed,
                      scoreBuilder: scoreBuilder,
                      scoreTextBuilder: scoreTextBuilder,
                      dateTextBuilder: dateForResponse,
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.75),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppTheme.primary.withOpacity(0.06),
                ),
              ),
              child: const Text(
                'Se mostrará gráfica cuando existan al menos dos respuestas completadas.',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 13,
                ),
              ),
            ),
          const SizedBox(height: 16),
          ...sorted.reversed.map((response) {
            final statusLabel = statusLabelBuilder(response);
            final statusColor = statusColorBuilder(response);
            final status = response['status']?.toString() ?? '';

            final phase = response['assigned_phase']?.toString() ?? '';
            final interpretation = response['interpretation']?.toString() ?? '';

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.86),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: statusColor.withOpacity(0.12),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: statusColor.withOpacity(0.12),
                        child: Icon(
                          status == 'COMPLETED'
                              ? Icons.check_circle_outline
                              : Icons.schedule_outlined,
                          color: statusColor,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          dateForResponse(response),
                          style: const TextStyle(
                            color: AppTheme.textDark,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      _MiniBadge(
                        label: statusLabel,
                        color: statusColor,
                      ),
                    ],
                  ),
                  if (phase.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.flag_outlined,
                          color: AppTheme.primary,
                          size: 17,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          phase,
                          style: const TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (status == 'COMPLETED') ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${scoreTextBuilder(response)} puntos',
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => onOpenAnswers(response),
                          icon: const Icon(Icons.visibility_outlined),
                          label: const Text('Ver detalle'),
                        ),
                      ],
                    ),
                    if (interpretation.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          interpretation,
                          style: const TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniBadge({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _SymptomCard extends StatelessWidget {
  final String date;
  final List<String> symptoms;
  final String otherText;
  final String notes;

  const _SymptomCard({
    required this.date,
    required this.symptoms,
    required this.otherText,
    required this.notes,
  });

  @override
  Widget build(BuildContext context) {
    final visibleSymptoms = symptoms
        .map(normalizedSymptom)
        .where((s) => s.trim().isNotEmpty)
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            date,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          if (visibleSymptoms.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: visibleSymptoms.map((symptom) {
                final style = symptomStyle(symptom);

                return _SymptomChip(
                  label: symptom,
                  color: style.color,
                );
              }).toList(),
            ),
          ],
          if (otherText.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              otherText,
              style: const TextStyle(
                color: AppTheme.textDark,
                fontSize: 13,
              ),
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              notes,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SymptomChip extends StatelessWidget {
  final String label;
  final Color color;

  const _SymptomChip({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final String text;

  const _EmptyCard({
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppTheme.textMuted,
        ),
      ),
    );
  }
}

class _QuestionnaireLineChart extends StatelessWidget {
  final List<dynamic> responses;
  final double Function(dynamic response) scoreBuilder;
  final String Function(dynamic response) scoreTextBuilder;
  final String Function(dynamic response) dateTextBuilder;

  const _QuestionnaireLineChart({
    required this.responses,
    required this.scoreBuilder,
    required this.scoreTextBuilder,
    required this.dateTextBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final points = responses.map((response) {
      return _QuestionnaireChartPoint(
        score: scoreBuilder(response),
        scoreText: scoreTextBuilder(response),
        dateText: _shortDate(dateTextBuilder(response)),
      );
    }).toList();

    return CustomPaint(
      painter: _QuestionnaireLinePainter(points: points),
      child: Container(),
    );
  }

  String _shortDate(String value) {
    final parts = value.split('/');

    if (parts.length >= 2) {
      return '${parts[0]}/${parts[1]}';
    }

    return value;
  }
}

class _QuestionnaireChartPoint {
  final double score;
  final String scoreText;
  final String dateText;

  const _QuestionnaireChartPoint({
    required this.score,
    required this.scoreText,
    required this.dateText,
  });
}

class _QuestionnaireLinePainter extends CustomPainter {
  final List<_QuestionnaireChartPoint> points;

  _QuestionnaireLinePainter({
    required this.points,
  });

  String formatAxisNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }

    return value.toStringAsFixed(1);
  }

  double niceStep(double range) {
    if (range <= 5) return 1;
    if (range <= 10) return 2;
    if (range <= 25) return 5;
    if (range <= 50) return 10;
    return 20;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    const leftPadding = 44.0;
    const rightPadding = 16.0;
    const topPadding = 34.0;
    const bottomPadding = 38.0;

    final chartLeft = leftPadding;
    final chartRight = size.width - rightPadding;
    final chartTop = topPadding;
    final chartBottom = size.height - bottomPadding;
    final chartWidth = chartRight - chartLeft;
    final chartHeight = chartBottom - chartTop;

    final scores = points.map((point) => point.score).toList();
    final rawMin = scores.reduce(math.min);
    final rawMax = scores.reduce(math.max);
    final rawRange = math.max(rawMax - rawMin, 1.0);

    final step = niceStep(rawRange);
    final minValue = math.max(0.0, (rawMin / step).floor() * step);
    final maxValue = math.max(
      minValue + step,
      (rawMax / step).ceil() * step,
    );
    final range = math.max(maxValue - minValue, 1.0);

    final gridPaint = Paint()
      ..color = Colors.grey.shade200
      ..strokeWidth = 1;

    final axisPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1;

    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );

    final tickCount = math.max((range / step).round(), 1);

    for (int i = 0; i <= tickCount; i++) {
      final value = minValue + (step * i);
      final ratio = (value - minValue) / range;
      final y = chartBottom - (chartHeight * ratio);

      canvas.drawLine(
        Offset(chartLeft, y),
        Offset(chartRight, y),
        gridPaint,
      );

      textPainter.text = TextSpan(
        text: formatAxisNumber(value),
        style: const TextStyle(
          color: AppTheme.textMuted,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(chartLeft - textPainter.width - 7, y - 7),
      );
    }

    canvas.drawLine(
      Offset(chartLeft, chartBottom),
      Offset(chartRight, chartBottom),
      axisPaint,
    );

    canvas.drawLine(
      Offset(chartLeft, chartTop),
      Offset(chartLeft, chartBottom),
      axisPaint,
    );

    final dx = chartWidth / math.max(points.length - 1, 1);
    final offsets = <Offset>[];

    for (int i = 0; i < points.length; i++) {
      final point = points[i];
      final x = chartLeft + (dx * i);
      final ratio = (point.score - minValue) / range;
      final y = chartBottom - (chartHeight * ratio);
      offsets.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);

    final fillPath = Path()
      ..moveTo(offsets.first.dx, chartBottom)
      ..lineTo(offsets.first.dx, offsets.first.dy);

    for (int i = 1; i < offsets.length; i++) {
      final previous = offsets[i - 1];
      final current = offsets[i];
      final controlX = (previous.dx + current.dx) / 2;

      linePath.quadraticBezierTo(
        controlX,
        previous.dy,
        current.dx,
        current.dy,
      );

      fillPath.quadraticBezierTo(
        controlX,
        previous.dy,
        current.dx,
        current.dy,
      );
    }

    fillPath
      ..lineTo(offsets.last.dx, chartBottom)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.deepPurple.withOpacity(0.22),
          Colors.teal.withOpacity(0.09),
          Colors.white.withOpacity(0.02),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(
        Rect.fromLTWH(chartLeft, chartTop, chartWidth, chartHeight),
      );

    final shadowPaint = Paint()
      ..color = AppTheme.primary.withOpacity(0.11)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

    final linePaint = Paint()
      ..shader = LinearGradient(
        colors: const [
          Color(0xFF6A4C93),
          Color(0xFF2E6F95),
          Color(0xFF35B5A6),
        ],
      ).createShader(
        Rect.fromLTWH(chartLeft, chartTop, chartWidth, chartHeight),
      )
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(linePath, shadowPaint);
    canvas.drawPath(linePath, linePaint);

    for (int i = 0; i < offsets.length; i++) {
      final point = points[i];
      final offset = offsets[i];

      final isLast = i == offsets.length - 1;

      final haloPaint = Paint()
        ..color = (isLast ? Colors.teal : Colors.deepPurple).withOpacity(0.16);

      final dotPaint = Paint()
        ..color = isLast ? Colors.teal : Colors.deepPurple;

      final innerDotPaint = Paint()..color = Colors.white;

      canvas.drawCircle(offset, 10, haloPaint);
      canvas.drawCircle(offset, 5.5, dotPaint);
      canvas.drawCircle(offset, 2.3, innerDotPaint);

      final scoreLabel = '${point.scoreText} pts';

      textPainter.text = TextSpan(
        text: scoreLabel,
        style: const TextStyle(
          color: AppTheme.primaryDark,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();

      final bubbleWidth = textPainter.width + 14;
      final bubbleHeight = textPainter.height + 8;

      final bubbleTop = math.max(
        chartTop - 8,
        offset.dy - bubbleHeight - 12,
      );

      final bubbleLeft = (offset.dx - (bubbleWidth / 2)).clamp(
        chartLeft,
        chartRight - bubbleWidth,
      );

      final bubbleRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          bubbleLeft.toDouble(),
          bubbleTop,
          bubbleWidth,
          bubbleHeight,
        ),
        const Radius.circular(10),
      );

      final bubblePaint = Paint()..color = Colors.white;

      final bubbleBorderPaint = Paint()
        ..color = (isLast ? Colors.teal : Colors.deepPurple).withOpacity(0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;

      canvas.drawRRect(bubbleRect, bubblePaint);
      canvas.drawRRect(bubbleRect, bubbleBorderPaint);

      textPainter.paint(
        canvas,
        Offset(
          bubbleRect.left + ((bubbleWidth - textPainter.width) / 2),
          bubbleRect.top + 4,
        ),
      );

      textPainter.text = TextSpan(
        text: point.dateText,
        style: const TextStyle(
          color: AppTheme.textMuted,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      );
      textPainter.layout();

      textPainter.paint(
        canvas,
        Offset(
          offset.dx - (textPainter.width / 2),
          chartBottom + 10,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _QuestionnaireLinePainter oldDelegate) {
    return oldDelegate.points != points;
  }
}
