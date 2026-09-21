import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class SymptomDiaryScreen extends StatefulWidget {
  const SymptomDiaryScreen({super.key});

  @override
  State<SymptomDiaryScreen> createState() => _SymptomDiaryScreenState();
}

class _SymptomDiaryScreenState extends State<SymptomDiaryScreen> {
  final List<String> symptoms = [
    'Vértigo',
    'Mareo',
    'Inestabilidad al caminar',
    'Cambios en la audición',
    'Zumbidos',
    'Presión ótica',
    'Dolor de cabeza',
    'Otro',
  ];

  final Set<String> selectedSymptoms = {};
  final TextEditingController otherController = TextEditingController();
  final TextEditingController notesController = TextEditingController();

  bool isSaving = false;
  bool isLoading = true;

  List<dynamic> entries = [];

  String selectedPeriod = 'Día';

  @override
  void initState() {
    super.initState();
    loadEntries();
  }

  @override
  void dispose() {
    otherController.dispose();
    notesController.dispose();
    super.dispose();
  }

  Future<void> loadEntries() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
      });
      return;
    }

    try {
      final response = await Supabase.instance.client
          .from('symptom_diary_entries')
          .select()
          .eq('patient_id', user.id)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        entries = response;
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al cargar bitácora: $error')),
      );
    }
  }

  Future<void> saveEntry() async {
    if (selectedSymptoms.isEmpty &&
        otherController.text.trim().isEmpty &&
        notesController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Agrega al menos un síntoma o comentario.'),
        ),
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      await Supabase.instance.client.from('symptom_diary_entries').insert({
        'patient_id': user.id,
        'symptoms': selectedSymptoms.toList(),
        'other_text': otherController.text.trim(),
        'notes': notesController.text.trim(),
      });

      selectedSymptoms.clear();
      otherController.clear();
      notesController.clear();

      await loadEntries();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Registro guardado')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  DateTime? entryDate(dynamic entry) {
    final raw = entry['created_at'];
    if (raw == null) return null;

    final parsed = DateTime.tryParse(raw.toString());
    if (parsed == null) return null;

    return parsed.toLocal();
  }

  String readableDate(dynamic dateText) {
    if (dateText == null) return '';

    final date = DateTime.tryParse(dateText.toString());
    if (date == null) return '';

    final localDate = date.toLocal();

    return '${localDate.day.toString().padLeft(2, '0')}/'
        '${localDate.month.toString().padLeft(2, '0')}/'
        '${localDate.year}';
  }

  String readableTime(dynamic dateText) {
    if (dateText == null) return '';

    final date = DateTime.tryParse(dateText.toString());
    if (date == null) return '';

    final localDate = date.toLocal();

    return '${localDate.hour.toString().padLeft(2, '0')}:'
        '${localDate.minute.toString().padLeft(2, '0')}';
  }

  String periodKey(DateTime date) {
    if (selectedPeriod == 'Día') {
      return '${date.year}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
    }

    if (selectedPeriod == 'Semana') {
      final monday = date.subtract(Duration(days: date.weekday - 1));

      return 'Sem. ${monday.day.toString().padLeft(2, '0')}/'
          '${monday.month.toString().padLeft(2, '0')}';
    }

    return '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  List<_TrendPoint> trendPoints() {
    final Map<String, int> grouped = {};

    for (final entry in entries) {
      final date = entryDate(entry);
      if (date == null) continue;

      final key = periodKey(date);
      grouped[key] = (grouped[key] ?? 0) + 1;
    }

    final points = grouped.entries
        .map(
          (entry) => _TrendPoint(
            label: entry.key,
            value: entry.value,
          ),
        )
        .toList();

    points.sort((a, b) => a.label.compareTo(b.label));

    if (points.length > 8) {
      return points.sublist(points.length - 8);
    }

    return points;
  }

  Map<String, int> symptomCounts() {
    final Map<String, int> counts = {};

    for (final entry in entries) {
      final List symptomsList = entry['symptoms'] ?? [];

      for (final symptom in symptomsList) {
        final text = symptom.toString();

        if (text.trim().isEmpty) continue;

        counts[text] = (counts[text] ?? 0) + 1;
      }

      final otherText = entry['other_text']?.toString().trim() ?? '';
      if (otherText.isNotEmpty) {
        counts['Otro'] = (counts['Otro'] ?? 0) + 1;
      }
    }

    return counts;
  }

  String predominantSymptomText() {
    final counts = symptomCounts();

    if (counts.isEmpty) {
      return 'Sin datos suficientes';
    }

    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final first = sorted.first;

    return '${first.key} (${first.value})';
  }

  int totalSymptomsRegistered() {
    int total = 0;

    for (final entry in entries) {
      final List symptomsList = entry['symptoms'] ?? [];
      total += symptomsList.length;

      final otherText = entry['other_text']?.toString().trim() ?? '';
      if (otherText.isNotEmpty) total += 1;
    }

    return total;
  }

  Color symptomColor(String symptom) {
    switch (symptom) {
      case 'Vértigo':
        return const Color(0xFF2F6F8F);
      case 'Mareo':
        return const Color(0xFFF2A65A);
      case 'Inestabilidad al caminar':
        return const Color(0xFF4CAF88);
      case 'Cambios en la audición':
        return const Color(0xFF5D8AA8);
      case 'Zumbidos':
        return const Color(0xFF9575CD);
      case 'Presión ótica':
        return const Color(0xFF8D6E63);
      case 'Dolor de cabeza':
        return const Color(0xFFE57373);
      case 'Otro':
        return const Color(0xFF78909C);
      default:
        return AppTheme.primary;
    }
  }

  IconData symptomIcon(String symptom) {
    switch (symptom) {
      case 'Vértigo':
        return Icons.rotate_right_rounded;
      case 'Mareo':
        return Icons.blur_circular_rounded;
      case 'Inestabilidad al caminar':
        return Icons.directions_walk_rounded;
      case 'Cambios en la audición':
        return Icons.hearing_rounded;
      case 'Zumbidos':
        return Icons.graphic_eq_rounded;
      case 'Presión ótica':
        return Icons.radio_button_checked_rounded;
      case 'Dolor de cabeza':
        return Icons.psychology_alt_rounded;
      case 'Otro':
        return Icons.more_horiz_rounded;
      default:
        return Icons.circle;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool showOther = selectedSymptoms.contains('Otro');
    final points = trendPoints();
    final counts = symptomCounts();
    final sortedSymptoms = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Diario de síntomas'),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: loadEntries,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Container(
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
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.favorite_outline_rounded,
                          color: Colors.white,
                          size: 36,
                        ),
                        SizedBox(height: 16),
                        Text(
                          '¿Cómo te sientes hoy?',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Selecciona los síntomas que presentaste para que tu médico pueda revisar tu evolución.',
                          style: TextStyle(
                            fontSize: 15,
                            color: Colors.white70,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Síntomas de hoy',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: symptoms.map((symptom) {
                      final bool selected = selectedSymptoms.contains(symptom);
                      final Color color = symptomColor(symptom);

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (selected) {
                              selectedSymptoms.remove(symptom);
                            } else {
                              selectedSymptoms.add(symptom);
                            }
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? color.withOpacity(0.18)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: selected ? color : Colors.transparent,
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                symptomIcon(symptom),
                                color: color,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                symptom,
                                style: TextStyle(
                                  color: selected ? color : AppTheme.textDark,
                                  fontWeight: selected
                                      ? FontWeight.bold
                                      : FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  if (showOther) ...[
                    const SizedBox(height: 16),
                    _WhiteInputCard(
                      child: TextField(
                        controller: otherController,
                        decoration: const InputDecoration(
                          labelText: 'Describe el síntoma',
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  _WhiteInputCard(
                    child: TextField(
                      controller: notesController,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Notas adicionales',
                        hintText:
                            'Ejemplo: apareció al levantarme, duró pocos minutos...',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: isSaving ? null : saveEntry,
                      icon: isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined),
                      label: Text(
                        isSaving ? 'Guardando...' : 'Guardar registro',
                      ),
                    ),
                  ),
                  const SizedBox(height: 34),
                  const Text(
                    'Evolución de síntomas',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _PeriodSelector(
                    selectedPeriod: selectedPeriod,
                    onChanged: (period) {
                      setState(() {
                        selectedPeriod = period;
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  _EvolutionSummaryCard(
                    totalEntries: entries.length,
                    totalSymptoms: totalSymptomsRegistered(),
                    predominantSymptom: predominantSymptomText(),
                  ),
                  const SizedBox(height: 14),
                  _TrendChartCard(
                    title: 'Registros por $selectedPeriod',
                    points: points,
                  ),
                  if (sortedSymptoms.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _SymptomCountCard(
                      sortedSymptoms: sortedSymptoms,
                      symptomColor: symptomColor,
                    ),
                  ],
                  const SizedBox(height: 34),
                  const Text(
                    'Historial reciente',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (entries.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: const Text(
                        'Aún no hay registros.',
                        style: TextStyle(color: AppTheme.textMuted),
                      ),
                    )
                  else
                    ...entries.map((entry) {
                      final List symptomsList = entry['symptoms'] ?? [];
                      final String notes = entry['notes'] ?? '';
                      final String otherText = entry['other_text'] ?? '';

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
                            Row(
                              children: [
                                const Icon(
                                  Icons.event_note_outlined,
                                  color: AppTheme.primary,
                                  size: 19,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${readableDate(entry['created_at'])} · ${readableTime(entry['created_at'])}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textDark,
                                  ),
                                ),
                              ],
                            ),
                            if (symptomsList.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: symptomsList.map((symptom) {
                                  final String symptomText = symptom.toString();
                                  final Color color = symptomColor(symptomText);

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
                                      symptomText,
                                      style: TextStyle(
                                        color: color,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                            if (otherText.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                otherText,
                                style:
                                    const TextStyle(color: AppTheme.textDark),
                              ),
                            ],
                            if (notes.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                notes,
                                style:
                                    const TextStyle(color: AppTheme.textMuted),
                              ),
                            ],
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

class _PeriodSelector extends StatelessWidget {
  final String selectedPeriod;
  final ValueChanged<String> onChanged;

  const _PeriodSelector({
    required this.selectedPeriod,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final periods = ['Día', 'Semana', 'Mes'];

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: periods.map((period) {
        final selected = selectedPeriod == period;

        return ChoiceChip(
          selected: selected,
          label: Text(period),
          onSelected: (_) => onChanged(period),
          selectedColor: AppTheme.softBlue,
          labelStyle: TextStyle(
            color: selected ? AppTheme.primaryDark : AppTheme.textMuted,
            fontWeight: selected ? FontWeight.bold : FontWeight.w600,
          ),
          side: BorderSide(
            color: selected ? AppTheme.primary : Colors.transparent,
          ),
          backgroundColor: Colors.white,
        );
      }).toList(),
    );
  }
}

class _EvolutionSummaryCard extends StatelessWidget {
  final int totalEntries;
  final int totalSymptoms;
  final String predominantSymptom;

  const _EvolutionSummaryCard({
    required this.totalEntries,
    required this.totalSymptoms,
    required this.predominantSymptom,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: _MiniMetric(
              label: 'Registros',
              value: totalEntries.toString(),
              icon: Icons.edit_note_rounded,
            ),
          ),
          Container(
            width: 1,
            height: 52,
            color: AppTheme.softBlue,
          ),
          Expanded(
            child: _MiniMetric(
              label: 'Síntomas',
              value: totalSymptoms.toString(),
              icon: Icons.favorite_outline_rounded,
            ),
          ),
          Container(
            width: 1,
            height: 52,
            color: AppTheme.softBlue,
          ),
          Expanded(
            child: _MiniMetric(
              label: 'Predomina',
              value: predominantSymptom,
              icon: Icons.analytics_outlined,
              smallText: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final bool smallText;

  const _MiniMetric({
    required this.label,
    required this.value,
    required this.icon,
    this.smallText = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          icon,
          color: AppTheme.primary,
          size: 22,
        ),
        const SizedBox(height: 7),
        Text(
          value,
          maxLines: smallText ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.textDark,
            fontSize: smallText ? 13 : 22,
            fontWeight: FontWeight.bold,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.textMuted,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _TrendChartCard extends StatelessWidget {
  final String title;
  final List<_TrendPoint> points;

  const _TrendChartCard({
    required this.title,
    required this.points,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 245,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: points.isEmpty
          ? const Center(
              child: Text(
                'Aún no hay datos suficientes para graficar.',
                style: TextStyle(color: AppTheme.textMuted),
              ),
            )
          : Column(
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
                const SizedBox(height: 16),
                Expanded(
                  child: CustomPaint(
                    painter: _BarChartPainter(points: points),
                    child: Container(),
                  ),
                ),
              ],
            ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  final List<_TrendPoint> points;

  _BarChartPainter({
    required this.points,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final axisPaint = Paint()
      ..color = AppTheme.lightText.withOpacity(0.45)
      ..strokeWidth = 1;

    final barPaint = Paint()
      ..color = AppTheme.primary
      ..style = PaintingStyle.fill;

    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );

    const leftPadding = 30.0;
    const bottomPadding = 38.0;
    const topPadding = 24.0;
    const rightPadding = 10.0;

    final chartWidth = size.width - leftPadding - rightPadding;
    final chartHeight = size.height - topPadding - bottomPadding;

    final origin = Offset(leftPadding, topPadding + chartHeight);

    canvas.drawLine(
      Offset(leftPadding, topPadding),
      origin,
      axisPaint,
    );

    canvas.drawLine(
      origin,
      Offset(leftPadding + chartWidth, topPadding + chartHeight),
      axisPaint,
    );

    final maxValue = points
        .map((point) => point.value)
        .reduce((a, b) => a > b ? a : b)
        .clamp(1, 999);

    final spacing = chartWidth / points.length;
    final barWidth = spacing * 0.48;

    for (int i = 0; i < points.length; i++) {
      final point = points[i];

      final barHeight = (point.value / maxValue) * (chartHeight - 10);
      final left = leftPadding + (i * spacing) + ((spacing - barWidth) / 2);
      final top = origin.dy - barHeight;

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barWidth, barHeight),
        const Radius.circular(8),
      );

      canvas.drawRRect(rect, barPaint);

      textPainter.text = TextSpan(
        text: point.value.toString(),
        style: const TextStyle(
          color: AppTheme.textDark,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout(maxWidth: spacing);
      textPainter.paint(
        canvas,
        Offset(
          left + (barWidth / 2) - (textPainter.width / 2),
          top - 18,
        ),
      );

      textPainter.text = TextSpan(
        text: point.label,
        style: const TextStyle(
          color: AppTheme.textMuted,
          fontSize: 10,
        ),
      );
      textPainter.layout(maxWidth: spacing + 6);
      textPainter.paint(
        canvas,
        Offset(
          left + (barWidth / 2) - (textPainter.width / 2),
          origin.dy + 8,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) {
    return oldDelegate.points != points;
  }
}

class _SymptomCountCard extends StatelessWidget {
  final List<MapEntry<String, int>> sortedSymptoms;
  final Color Function(String symptom) symptomColor;

  const _SymptomCountCard({
    required this.sortedSymptoms,
    required this.symptomColor,
  });

  @override
  Widget build(BuildContext context) {
    final visibleSymptoms = sortedSymptoms.take(6).toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Síntomas más registrados',
            style: TextStyle(
              color: AppTheme.textDark,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 14),
          ...visibleSymptoms.map((entry) {
            final color = symptomColor(entry.key);

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      entry.key,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    entry.value.toString(),
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _WhiteInputCard extends StatelessWidget {
  final Widget child;

  const _WhiteInputCard({
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: child,
    );
  }
}

class _TrendPoint {
  final String label;
  final int value;

  const _TrendPoint({
    required this.label,
    required this.value,
  });
}
