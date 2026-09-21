import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class AssignQuestionnaireScreen extends StatefulWidget {
  final String patientId;
  final String patientName;

  const AssignQuestionnaireScreen({
    super.key,
    required this.patientId,
    required this.patientName,
  });

  @override
  State<AssignQuestionnaireScreen> createState() =>
      _AssignQuestionnaireScreenState();
}

class _AssignQuestionnaireScreenState extends State<AssignQuestionnaireScreen> {
  bool isLoading = true;
  bool isSaving = false;

  List<dynamic> questionnaires = [];

  final Set<String> selectedQuestionnaireIds = {};

  final List<String> phases = [
    'Inicial',
    '5 semanas',
    '10 semanas',
    '3 meses',
    'Seguimiento',
  ];

  final List<String> preferredQuestionnaireOrder = [
    'DHI',
    'ABC',
    'HADS',
    'EVA',
    'VAS',
    'VISUAL_VERTIGO',
    'VRBQ',
    'SHEPARD_DISABILITY',
    'POST_THERAPY_SYMPTOMS',
  ];

  String selectedPhase = 'Inicial';

  @override
  void initState() {
    super.initState();
    loadQuestionnaires();
  }

  KeyEventResult handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final isEnter = key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;

    if (!isEnter) return KeyEventResult.ignored;
    if (isLoading || isSaving) return KeyEventResult.handled;
    if (selectedQuestionnaireIds.isEmpty) return KeyEventResult.ignored;

    assignQuestionnaires();
    return KeyEventResult.handled;
  }

  String questionnaireCode(dynamic questionnaire) {
    final rawCode = questionnaire['code'] ??
        questionnaire['questionnaire_code'] ??
        questionnaire['title'] ??
        '';

    return rawCode.toString().trim().toUpperCase();
  }

  String questionnaireTitle(dynamic questionnaire) {
    return (questionnaire['title'] ??
            questionnaire['name'] ??
            questionnaire['code'] ??
            'Cuestionario')
        .toString()
        .trim();
  }

  String questionnaireDescription(dynamic questionnaire) {
    return questionnaire['description']?.toString().trim() ?? '';
  }

  int questionnaireSortIndex(dynamic questionnaire) {
    final code = questionnaireCode(questionnaire);
    final title = questionnaireTitle(questionnaire).toUpperCase();

    for (int i = 0; i < preferredQuestionnaireOrder.length; i++) {
      final preferred = preferredQuestionnaireOrder[i];

      if (code == preferred || title.contains(preferred)) {
        return i;
      }
    }

    return preferredQuestionnaireOrder.length + 1;
  }

  void sortQuestionnaires() {
    questionnaires.sort((a, b) {
      final aIndex = questionnaireSortIndex(a);
      final bIndex = questionnaireSortIndex(b);

      if (aIndex != bIndex) {
        return aIndex.compareTo(bIndex);
      }

      final aTitle = questionnaireTitle(a).toLowerCase();
      final bTitle = questionnaireTitle(b).toLowerCase();

      return aTitle.compareTo(bTitle);
    });
  }

  bool isPatientTargetRole(dynamic questionnaire) {
    final role = questionnaire['target_role']?.toString().trim().toLowerCase();

    if (role == null || role.isEmpty) return true;

    return role == 'patient' || role == 'paciente';
  }

  Future<void> loadQuestionnaires() async {
    try {
      final response = await Supabase.instance.client
          .from('questionnaire_templates')
          .select()
          .eq('is_active', true)
          .order('title', ascending: true);

      questionnaires = response.where(isPatientTargetRole).toList();
      sortQuestionnaires();

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        questionnaires = [];
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar cuestionarios: $error'),
        ),
      );
    }
  }

  Future<void> assignQuestionnaires() async {
    if (selectedQuestionnaireIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona al menos un cuestionario.'),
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

      for (final questionnaireId in selectedQuestionnaireIds) {
        await Supabase.instance.client.from('questionnaire_responses').insert({
          'questionnaire_id': questionnaireId,
          'patient_id': widget.patientId,
          'doctor_id': doctorId,
          'assigned_phase': selectedPhase,
          'status': 'PENDING',
        });
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al asignar cuestionarios: $error'),
        ),
      );
    }
  }

  void toggleQuestionnaire(String id) {
    setState(() {
      if (selectedQuestionnaireIds.contains(id)) {
        selectedQuestionnaireIds.remove(id);
      } else {
        selectedQuestionnaireIds.add(id);
      }
    });
  }

  Widget buildQuestionnaireCard(dynamic questionnaire) {
    final id = questionnaire['id'].toString();
    final isSelected = selectedQuestionnaireIds.contains(id);

    final title = questionnaireTitle(questionnaire);
    final description = questionnaireDescription(questionnaire);
    final code = questionnaireCode(questionnaire);

    return _QuestionnaireSelectCard(
      title: title,
      description: description,
      code: code,
      isSelected: isSelected,
      onTap: () => toggleQuestionnaire(id),
    );
  }

  String selectedCountText() {
    final count = selectedQuestionnaireIds.length;

    if (count == 0) return 'Ningún cuestionario seleccionado';
    if (count == 1) return '1 cuestionario seleccionado';

    return '$count cuestionarios seleccionados';
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: handleKeyEvent,
      child: Scaffold(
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
                        ),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                            children: [
                              Container(
                                padding: const EdgeInsets.all(22),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.92),
                                  borderRadius: BorderRadius.circular(30),
                                  boxShadow: [
                                    AppTheme.cardShadow,
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Fase de asignación',
                                      style: TextStyle(
                                        color: AppTheme.textDark,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    _PhaseDropdown(
                                      value: selectedPhase,
                                      phases: phases,
                                      onChanged: (value) {
                                        if (value == null) return;

                                        setState(() {
                                          selectedPhase = value;
                                        });
                                      },
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.assignment_outlined,
                                          color: AppTheme.primary,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            selectedCountText(),
                                            style: const TextStyle(
                                              color: AppTheme.textMuted,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 22),
                              const Text(
                                'Cuestionarios disponibles',
                                style: TextStyle(
                                  color: AppTheme.textDark,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Selecciona uno o varios cuestionarios para asignar al paciente.',
                                style: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 16),
                              if (questionnaires.isEmpty)
                                const _EmptyStateCard()
                              else
                                ...questionnaires.map(
                                  buildQuestionnaireCard,
                                ),
                              const SizedBox(height: 88),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            if (!isLoading)
              Positioned(
                left: 24,
                right: 24,
                bottom: 24,
                child: SafeArea(
                  child: SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: isSaving ? null : assignQuestionnaires,
                      icon: isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.assignment_add),
                      label: Text(
                        isSaving ? 'Asignando...' : 'Asignar cuestionarios',
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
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

class _TopBar extends StatelessWidget {
  final String patientName;
  final VoidCallback onBack;

  const _TopBar({
    required this.patientName,
    required this.onBack,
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
                  'Asignar cuestionarios',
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
        ],
      ),
    );
  }
}

class _PhaseDropdown extends StatelessWidget {
  final String value;
  final List<String> phases;
  final ValueChanged<String?> onChanged;

  const _PhaseDropdown({
    required this.value,
    required this.phases,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.background.withOpacity(0.72),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.95),
          width: 1.1,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          items: phases.map((phase) {
            return DropdownMenuItem(
              value: phase,
              child: Text(phase),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _QuestionnaireSelectCard extends StatelessWidget {
  final String title;
  final String description;
  final String code;
  final bool isSelected;
  final VoidCallback onTap;

  const _QuestionnaireSelectCard({
    required this.title,
    required this.description,
    required this.code,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? AppTheme.primary.withOpacity(0.08)
          : Colors.white.withOpacity(0.92),
      borderRadius: BorderRadius.circular(26),
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: isSelected
                  ? AppTheme.primary
                  : AppTheme.softBlue.withOpacity(0.95),
              width: isSelected ? 2 : 1.1,
            ),
            boxShadow: [
              AppTheme.cardShadow,
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: isSelected,
                activeColor: AppTheme.primary,
                onChanged: (_) => onTap(),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (code.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.softBlue,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              code,
                              style: const TextStyle(
                                color: AppTheme.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.textDark,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                    if (description.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        description,
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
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
              Icons.assignment_outlined,
              color: AppTheme.primary,
            ),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Text(
              'No hay cuestionarios activos disponibles.',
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
