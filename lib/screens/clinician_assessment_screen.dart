import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class ClinicianAssessmentScreen extends StatefulWidget {
  final String patientId;
  final String patientName;

  const ClinicianAssessmentScreen({
    super.key,
    required this.patientId,
    required this.patientName,
  });

  @override
  State<ClinicianAssessmentScreen> createState() =>
      _ClinicianAssessmentScreenState();
}

class _ClinicianAssessmentScreenState extends State<ClinicianAssessmentScreen> {
  bool isLoading = true;
  bool isSaving = false;

  List<dynamic> assessments = [];
  List<dynamic> fields = [];
  List<dynamic> savedRecords = [];

  dynamic selectedAssessment;

  final List<String> phases = [
    'Inicial',
    'Intermedia',
    'Final',
  ];

  String selectedPhase = 'Inicial';
  DateTime selectedDate = DateTime.now();

  final Map<String, TextEditingController> controllers = {};

  @override
  void initState() {
    super.initState();
    loadInitialData();
  }

  Future<void> loadInitialData() async {
    await Future.wait([
      loadAssessments(),
      loadSavedRecords(),
    ]);

    if (!mounted) return;

    setState(() {
      isLoading = false;
    });
  }

  Future<void> loadAssessments() async {
    final response = await Supabase.instance.client
        .from('clinician_assessment_templates')
        .select()
        .eq('is_active', true)
        .order('title', ascending: true);

    assessments = response;
  }

  Future<void> loadSavedRecords() async {
    final response = await Supabase.instance.client
        .from('clinician_assessment_records')
        .select('''
          *,
          clinician_assessment_templates (
            code,
            title,
            description
          )
        ''')
        .eq('patient_id', widget.patientId)
        .order('assessment_date', ascending: true);

    savedRecords = response;
  }

  Future<void> loadFieldsForAssessment(dynamic assessment) async {
    for (final controller in controllers.values) {
      controller.dispose();
    }

    controllers.clear();

    final response = await Supabase.instance.client
        .from('clinician_assessment_fields')
        .select()
        .eq('assessment_id', assessment['id'])
        .order('field_order', ascending: true);

    for (final field in response) {
      controllers[field['id'].toString()] = TextEditingController();
    }

    if (!mounted) return;

    setState(() {
      selectedAssessment = assessment;
      fields = response;
    });
  }

  Future<void> pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;

    setState(() {
      selectedDate = picked;
    });
  }

  String formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();

    return '$year-$month-$day';
  }

  String readableDate(dynamic rawDate) {
    if (rawDate == null) return '';

    final parsed = DateTime.tryParse(rawDate.toString());
    if (parsed == null) return rawDate.toString();

    final day = parsed.day.toString().padLeft(2, '0');
    final month = parsed.month.toString().padLeft(2, '0');
    final year = parsed.year.toString();

    return '$day/$month/$year';
  }

  double calculateTotalScore() {
    double total = 0;

    for (final field in fields) {
      final fieldType = field['field_type']?.toString() ?? 'number';

      if (fieldType != 'number') continue;

      final controller = controllers[field['id'].toString()];
      final value = double.tryParse(controller?.text.trim() ?? '');

      if (value != null) {
        total += value;
      }
    }

    return total;
  }

  dynamic fieldByKey(String key) {
    for (final field in fields) {
      final fieldKey = field['field_key']?.toString() ?? '';
      if (fieldKey == key) {
        return field;
      }
    }

    return null;
  }

  double? numericValueForFieldKey(String key) {
    final field = fieldByKey(key);
    if (field == null) return null;

    final fieldId = field['id']?.toString();
    if (fieldId == null) return null;

    final rawValue = controllers[fieldId]?.text.trim() ?? '';
    return double.tryParse(rawValue);
  }

  String interpretAssessment(double totalScore) {
    final code = selectedAssessment?['code']?.toString() ?? '';

    if (code == 'TUG') {
      final soloActividad =
          numericValueForFieldKey('solo_actividad_tiempo') ?? totalScore;

      if (soloActividad < 10) {
        return 'Normal: menor de 10 segundos.';
      }

      if (soloActividad <= 12) {
        return 'Riesgo de caída: 10 a 12 segundos.';
      }

      if (soloActividad <= 20) {
        return 'Imposibilidad de movilidad funcional: mayor de 12 segundos.';
      }

      if (soloActividad <= 30) {
        return 'Dependencia parcial para actividades.';
      }

      return 'Dependencia de todas las actividades.';
    }

    if (code == 'DGI') {
      if (totalScore <= 19) {
        return 'Riesgo aumentado de caída. Puntaje ≤19/24.';
      }

      return 'Sin criterio de riesgo aumentado por DGI. Puntaje >19/24.';
    }

    if (code == 'PREFERRED_GAIT_SPEED') {
      return 'Comparar velocidad preferida y máxima con valores normativos por edad y sexo.';
    }

    if (code == 'MCTSIB') {
      return 'Interpretar según tolerancia en segundos por condición sensorial.';
    }

    if (code == 'TALK_WHILE_WALKING') {
      return 'Interpretar considerando incremento de tiempo o deterioro durante tarea dual.';
    }

    if (code == 'SINGLE_LEG_STANCE') {
      return 'Interpretar según tiempo de estancia unipodal y condición visual.';
    }

    return '';
  }

  String assessmentTitleFromRecord(dynamic record) {
    final template = record['clinician_assessment_templates'];

    if (template is Map && template['title'] != null) {
      return template['title'].toString();
    }

    return record['assessment_title']?.toString() ?? 'Escala clínica';
  }

  double scoreFromRecord(dynamic record) {
    final raw = record['total_score'];

    if (raw == null) return 0;
    if (raw is int) return raw.toDouble();
    if (raw is double) return raw;

    return double.tryParse(raw.toString()) ?? 0;
  }

  String scoreText(dynamic record) {
    final score = scoreFromRecord(record);

    if (score == score.roundToDouble()) {
      return score.toInt().toString();
    }

    return score.toStringAsFixed(1);
  }

  Map<String, List<dynamic>> get recordsByAssessment {
    final Map<String, List<dynamic>> grouped = {};

    for (final record in savedRecords) {
      final title = assessmentTitleFromRecord(record);
      grouped.putIfAbsent(title, () => []);
      grouped[title]!.add(record);
    }

    return grouped;
  }

  List<dynamic> sortedRecords(List<dynamic> records) {
    final sorted = [...records];

    sorted.sort((a, b) {
      final aDate = a['assessment_date']?.toString() ?? '';
      final bDate = b['assessment_date']?.toString() ?? '';
      return aDate.compareTo(bDate);
    });

    return sorted;
  }

  Future<void> saveAssessment() async {
    if (selectedAssessment == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona una escala clínica.'),
        ),
      );
      return;
    }

    final currentUser = Supabase.instance.client.auth.currentUser;

    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('No hay sesión médica activa. Inicia sesión nuevamente.'),
        ),
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      final doctorId = currentUser.id;

      final totalScore = calculateTotalScore();
      final interpretation = interpretAssessment(totalScore);

      final insertedRecord = await Supabase.instance.client
          .from('clinician_assessment_records')
          .insert({
            'assessment_id': selectedAssessment['id'],
            'patient_id': widget.patientId,
            'doctor_id': doctorId,
            'phase': selectedPhase,
            'assessment_date': formatDate(selectedDate),
            'total_score': totalScore,
            'interpretation': interpretation,
          })
          .select()
          .single();

      for (final field in fields) {
        final fieldId = field['id'].toString();
        final fieldType = field['field_type']?.toString() ?? 'number';
        final text = controllers[fieldId]?.text.trim() ?? '';

        if (text.isEmpty) continue;

        await Supabase.instance.client
            .from('clinician_assessment_values')
            .insert({
          'record_id': insertedRecord['id'],
          'field_id': field['id'],
          'value_text': text,
          'value_numeric': fieldType == 'number' ? double.tryParse(text) : null,
        });
      }

      await loadSavedRecords();

      for (final controller in controllers.values) {
        controller.clear();
      }

      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escala clínica guardada correctamente.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar escala clínica: $error'),
        ),
      );
    }
  }

  Widget buildAssessmentCard(dynamic assessment) {
    final isSelected = selectedAssessment?['id'] == assessment['id'];

    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () {
        loadFieldsForAssessment(assessment);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary.withOpacity(0.08) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected ? AppTheme.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppTheme.softBlue,
              child: Icon(
                Icons.assignment_outlined,
                color: isSelected ? AppTheme.primaryDark : AppTheme.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    assessment['title'] ?? '',
                    style: const TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    assessment['description'] ?? '',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected ? Icons.check_circle : Icons.chevron_right,
              color: isSelected ? AppTheme.primary : AppTheme.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget buildFieldInput(dynamic field) {
    final fieldId = field['id'].toString();
    final fieldType = field['field_type']?.toString() ?? 'number';
    final unit = field['unit']?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: TextField(
        controller: controllers[fieldId],
        maxLines: fieldType == 'text' ? 4 : 1,
        keyboardType: fieldType == 'number'
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: unit == null || unit.isEmpty
              ? field['label']
              : '${field['label']} ($unit)',
          icon: Icon(
            fieldType == 'text' ? Icons.notes_outlined : Icons.speed_outlined,
            color: AppTheme.primary,
          ),
          border: InputBorder.none,
        ),
      ),
    );
  }

  void showHistorySheet(String title, List<dynamic> records) {
    final orderedRecords = sortedRecords(records);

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
                            title,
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
                    const Text(
                      'Historial completo de resultados guardados.',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (orderedRecords.length >= 2)
                      Container(
                        padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppTheme.softBlue.withOpacity(0.55),
                              Colors.white,
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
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
                              children: [
                                const CircleAvatar(
                                  radius: 18,
                                  backgroundColor: AppTheme.softBlue,
                                  child: Icon(
                                    Icons.show_chart_outlined,
                                    color: AppTheme.primary,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                              child: _AssessmentLineChart(
                                records: orderedRecords,
                                scoreBuilder: scoreFromRecord,
                                scoreTextBuilder: scoreText,
                                dateTextBuilder: (record) =>
                                    readableDate(record['assessment_date']),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Text(
                          'La gráfica aparecerá cuando existan al menos dos registros.',
                          style: TextStyle(
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columnSpacing: 22,
                          columns: const [
                            DataColumn(label: Text('Fecha')),
                            DataColumn(label: Text('Fase')),
                            DataColumn(label: Text('Puntaje')),
                            DataColumn(label: Text('Interpretación')),
                          ],
                          rows: orderedRecords.map((record) {
                            final interpretation =
                                record['interpretation']?.toString() ?? '';

                            return DataRow(
                              cells: [
                                DataCell(
                                  Text(
                                    readableDate(record['assessment_date']),
                                  ),
                                ),
                                DataCell(
                                  Text(record['phase']?.toString() ?? ''),
                                ),
                                DataCell(
                                  Text('${scoreText(record)} pts'),
                                ),
                                DataCell(
                                  SizedBox(
                                    width: 260,
                                    child: Text(
                                      interpretation.isEmpty
                                          ? '—'
                                          : interpretation,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    ...orderedRecords.map((record) {
                      final interpretation =
                          record['interpretation']?.toString().trim() ?? '';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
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
                                Icons.insights_outlined,
                                color: AppTheme.primary,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                '${readableDate(record['assessment_date'])} · ${record['phase'] ?? ''} · ${scoreText(record)} puntos'
                                '${interpretation.isEmpty ? '' : '\n$interpretation'}',
                                style: const TextStyle(
                                  color: AppTheme.textDark,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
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

  Widget buildSavedResultsSection() {
    if (savedRecords.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Text(
          'Aún no hay escalas clínicas guardadas.',
          style: TextStyle(
            color: AppTheme.textMuted,
          ),
        ),
      );
    }

    return Column(
      children: recordsByAssessment.entries.map((entry) {
        final records = sortedRecords(entry.value);
        final lastRecord = records.last;
        final interpretation =
            lastRecord['interpretation']?.toString().trim() ?? '';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                backgroundColor: AppTheme.softBlue,
                child: Icon(
                  Icons.fact_check_outlined,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.key,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Último registro: ${lastRecord['phase'] ?? ''} · ${readableDate(lastRecord['assessment_date'])} · ${scoreText(lastRecord)} puntos',
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (interpretation.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        interpretation,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _SmallBadge(
                          label: '${records.length} registro(s)',
                          icon: Icons.history_outlined,
                        ),
                        if (records.length >= 2)
                          const _SmallBadge(
                            label: 'Con evolución',
                            icon: Icons.show_chart_outlined,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: () {
                  showHistorySheet(entry.key, records);
                },
                child: const Text('Ver historial'),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Escalas clínicas'),
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : RefreshIndicator(
              onRefresh: () async {
                await loadInitialData();
              },
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    widget.patientName,
                    style: const TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Registra escalas aplicadas por el médico durante la exploración física.',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 15,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Escala clínica',
                    style: TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (assessments.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: const Text(
                        'No hay escalas clínicas configuradas.',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                        ),
                      ),
                    )
                  else
                    ...assessments.map(buildAssessmentCard),
                  if (selectedAssessment != null) ...[
                    const SizedBox(height: 28),
                    const Text(
                      'Sesión',
                      style: TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedPhase,
                          isExpanded: true,
                          items: phases.map((phase) {
                            return DropdownMenuItem(
                              value: phase,
                              child: Text(phase),
                            );
                          }).toList(),
                          onChanged: (value) {
                            if (value == null) return;

                            setState(() {
                              selectedPhase = value;
                            });
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: pickDate,
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_month_outlined,
                              color: AppTheme.primary,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                'Fecha: ${readableDate(formatDate(selectedDate))}',
                                style: const TextStyle(
                                  color: AppTheme.textDark,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              color: AppTheme.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      selectedAssessment['title'] ?? '',
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (fields.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: const Text(
                          'Esta escala aún no tiene campos configurados.',
                          style: TextStyle(
                            color: AppTheme.textMuted,
                          ),
                        ),
                      )
                    else
                      ...fields.map(buildFieldInput),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 56,
                      child: FilledButton.icon(
                        onPressed: isSaving ? null : saveAssessment,
                        icon: isSaving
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
                          isSaving ? 'Guardando...' : 'Guardar escala clínica',
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 36),
                  const Text(
                    'Resultados guardados',
                    style: TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Vista compacta por escala. Toca “Ver historial” para revisar tabla y gráfica.',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 14),
                  buildSavedResultsSection(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }
}

class _SmallBadge extends StatelessWidget {
  final String label;
  final IconData icon;

  const _SmallBadge({
    required this.label,
    required this.icon,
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
            color: AppTheme.primary,
            size: 14,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.primary,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _AssessmentLineChart extends StatelessWidget {
  final List<dynamic> records;
  final double Function(dynamic record) scoreBuilder;
  final String Function(dynamic record) scoreTextBuilder;
  final String Function(dynamic record) dateTextBuilder;

  const _AssessmentLineChart({
    required this.records,
    required this.scoreBuilder,
    required this.scoreTextBuilder,
    required this.dateTextBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final points = records.map((record) {
      return _AssessmentChartPoint(
        score: scoreBuilder(record),
        scoreText: scoreTextBuilder(record),
        dateText: _shortDate(dateTextBuilder(record)),
      );
    }).toList();

    return CustomPaint(
      painter: _AssessmentLinePainter(points: points),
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

class _AssessmentChartPoint {
  final double score;
  final String scoreText;
  final String dateText;

  const _AssessmentChartPoint({
    required this.score,
    required this.scoreText,
    required this.dateText,
  });
}

class _AssessmentLinePainter extends CustomPainter {
  final List<_AssessmentChartPoint> points;

  _AssessmentLinePainter({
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
          AppTheme.primary.withOpacity(0.24),
          AppTheme.primary.withOpacity(0.03),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(
        Rect.fromLTWH(chartLeft, chartTop, chartWidth, chartHeight),
      );

    final shadowPaint = Paint()
      ..color = AppTheme.primary.withOpacity(0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

    final linePaint = Paint()
      ..shader = LinearGradient(
        colors: const [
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

      final haloPaint = Paint()..color = AppTheme.primary.withOpacity(0.15);
      final dotPaint = Paint()..color = AppTheme.primary;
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
        ..color = AppTheme.primary.withOpacity(0.18)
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
  bool shouldRepaint(covariant _AssessmentLinePainter oldDelegate) {
    return oldDelegate.points != points;
  }
}
