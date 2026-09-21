import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import 'dynamic_questionnaire_screen.dart';

class QuestionnairesScreen extends StatefulWidget {
  const QuestionnairesScreen({super.key});

  @override
  State<QuestionnairesScreen> createState() => _QuestionnairesScreenState();
}

class _QuestionnairesScreenState extends State<QuestionnairesScreen> {
  bool isLoading = true;

  List<dynamic> assignedQuestionnaires = [];

  @override
  void initState() {
    super.initState();
    loadQuestionnaires();
  }

  Future<void> loadQuestionnaires() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        assignedQuestionnaires = [];
        isLoading = false;
      });

      return;
    }

    try {
      final response = await Supabase.instance.client
          .from('questionnaire_responses')
          .select('''
            *,
            questionnaire_templates (
              code,
              title,
              description
            )
          ''')
          .eq('patient_id', user.id)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        assignedQuestionnaires = response;
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        assignedQuestionnaires = [];
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar cuestionarios: $error'),
        ),
      );
    }
  }

  Map<String, dynamic> templateFrom(dynamic questionnaire) {
    final template = questionnaire['questionnaire_templates'];

    if (template is Map<String, dynamic>) {
      return template;
    }

    if (template is Map) {
      return Map<String, dynamic>.from(template);
    }

    return {};
  }

  String questionnaireCode(dynamic questionnaire) {
    final template = templateFrom(questionnaire);

    return template['code']?.toString() ??
        questionnaire['questionnaire_code']?.toString() ??
        questionnaire['code']?.toString() ??
        '';
  }

  String questionnaireTitle(dynamic questionnaire) {
    final template = templateFrom(questionnaire);

    final title = template['title']?.toString().trim() ??
        questionnaire['questionnaire_name']?.toString().trim() ??
        questionnaire['title']?.toString().trim() ??
        '';

    if (title.isNotEmpty) return title;

    return 'Cuestionario';
  }

  String questionnaireDescription(dynamic questionnaire) {
    final template = templateFrom(questionnaire);

    final description = template['description']?.toString().trim() ??
        questionnaire['description']?.toString().trim() ??
        '';

    if (description.isNotEmpty) return description;

    return 'Cuestionario asignado por tu médico.';
  }

  String questionnaireStatus(dynamic questionnaire) {
    return questionnaire['status']?.toString().toUpperCase() ?? 'PENDING';
  }

  String questionnairePhase(dynamic questionnaire) {
    return questionnaire['assigned_phase']?.toString().trim() ?? '';
  }

  bool isCompleted(dynamic questionnaire) {
    return questionnaireStatus(questionnaire) == 'COMPLETED';
  }

  void openQuestionnaire(dynamic questionnaire) async {
    if (isCompleted(questionnaire)) return;

    final code = questionnaireCode(questionnaire);
    final title = questionnaireTitle(questionnaire);

    if (code.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo abrir este cuestionario porque no tiene código configurado.',
          ),
        ),
      );
      return;
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DynamicQuestionnaireScreen(
          questionnaireCode: code,
          questionnaireTitle: title,
          responseId: questionnaire['id'],
        ),
      ),
    );

    if (result == true) {
      loadQuestionnaires();
    }
  }

  Color getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'COMPLETED':
        return Colors.teal;
      case 'PENDING':
      default:
        return Colors.orange;
    }
  }

  String getStatusLabel(String status) {
    switch (status.toUpperCase()) {
      case 'COMPLETED':
        return 'Completado';
      case 'PENDING':
      default:
        return 'Pendiente';
    }
  }

  List<dynamic> get orderedQuestionnaires {
    final pending = assignedQuestionnaires
        .where((item) => questionnaireStatus(item) != 'COMPLETED')
        .toList();

    final completed = assignedQuestionnaires
        .where((item) => questionnaireStatus(item) == 'COMPLETED')
        .toList();

    return [
      ...pending,
      ...completed,
    ];
  }

  int get pendingCount {
    return assignedQuestionnaires
        .where((item) => questionnaireStatus(item) != 'COMPLETED')
        .length;
  }

  int get completedCount {
    return assignedQuestionnaires
        .where((item) => questionnaireStatus(item) == 'COMPLETED')
        .length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          const _SoftBackground(),
          isLoading
              ? const Center(
                  child: CircularProgressIndicator(),
                )
              : RefreshIndicator(
                  onRefresh: loadQuestionnaires,
                  child: ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      const SizedBox(height: 12),
                      const Text(
                        'Cuestionarios',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.textDark,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Responde los cuestionarios asignados por tu médico.',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryMiniCard(
                              label: 'Pendientes',
                              value: '$pendingCount',
                              icon: Icons.pending_actions_outlined,
                              color: Colors.orange,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _SummaryMiniCard(
                              label: 'Completados',
                              value: '$completedCount',
                              icon: Icons.check_circle_outline,
                              color: Colors.teal,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      if (assignedQuestionnaires.isEmpty)
                        const _EmptyStateCard()
                      else
                        ...orderedQuestionnaires.map((item) {
                          final title = questionnaireTitle(item);
                          final description = questionnaireDescription(item);
                          final status = questionnaireStatus(item);
                          final phase = questionnairePhase(item);
                          final completed = isCompleted(item);

                          return _QuestionnaireCard(
                            title: title,
                            description: description,
                            status: status,
                            phase: phase,
                            completed: completed,
                            statusColor: getStatusColor(status),
                            statusLabel: getStatusLabel(status),
                            onTap: () => openQuestionnaire(item),
                          );
                        }),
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

class _SummaryMiniCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryMiniCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.90),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          AppTheme.cardShadow,
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withOpacity(0.13),
            child: Icon(
              icon,
              color: color,
            ),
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
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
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

class _QuestionnaireCard extends StatelessWidget {
  final String title;
  final String description;
  final String status;
  final String phase;
  final bool completed;
  final Color statusColor;
  final String statusLabel;
  final VoidCallback onTap;

  const _QuestionnaireCard({
    required this.title,
    required this.description,
    required this.status,
    required this.phase,
    required this.completed,
    required this.statusColor,
    required this.statusLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.92),
      borderRadius: BorderRadius.circular(26),
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: completed ? null : onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: completed
                  ? Colors.teal.withOpacity(0.12)
                  : AppTheme.softBlue.withOpacity(0.95),
              width: 1.1,
            ),
            boxShadow: [
              AppTheme.cardShadow,
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: statusColor.withOpacity(0.12),
                    child: Icon(
                      completed
                          ? Icons.check_circle_outline
                          : Icons.assignment_outlined,
                      color: statusColor,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.textDark,
                        height: 1.16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _StatusBadge(
                    label: statusLabel,
                    color: statusColor,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                description,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (phase.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.softBlue,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    'Fase: $phase',
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  onPressed: completed ? null : onTap,
                  icon: Icon(
                    completed ? Icons.check_circle : Icons.play_arrow,
                  ),
                  label: Text(
                    completed ? 'Completado' : 'Responder',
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

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusBadge({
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
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w900,
          fontSize: 12,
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
              'No tienes cuestionarios asignados.',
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
