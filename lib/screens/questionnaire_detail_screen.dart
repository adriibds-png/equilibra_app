import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class QuestionnaireDetailScreen extends StatefulWidget {
  final dynamic questionnaire;

  const QuestionnaireDetailScreen({
    super.key,
    required this.questionnaire,
  });

  @override
  State<QuestionnaireDetailScreen> createState() =>
      _QuestionnaireDetailScreenState();
}

class _QuestionnaireDetailScreenState extends State<QuestionnaireDetailScreen> {
  bool isLoading = true;
  bool isSaving = false;

  late TextEditingController titleController;
  late TextEditingController descriptionController;

  bool isActive = true;

  List<dynamic> questions = [];

  @override
  void initState() {
    super.initState();

    titleController = TextEditingController(
      text: widget.questionnaire['title'] ?? '',
    );

    descriptionController = TextEditingController(
      text: widget.questionnaire['description'] ?? '',
    );

    isActive = widget.questionnaire['is_active'] ?? true;

    loadQuestions();
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  String get questionnaireCode {
    return widget.questionnaire['code']?.toString().toUpperCase().trim() ?? '';
  }

  int questionOrder(dynamic question) {
    final rawOrder = question['question_order'];

    if (rawOrder == null) return 0;
    if (rawOrder is int) return rawOrder;
    if (rawOrder is double) return rawOrder.toInt();

    return int.tryParse(rawOrder.toString().trim()) ?? 0;
  }

  String formatNumber(dynamic value) {
    if (value == null) return '-';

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

  String rangeDescription(dynamic question) {
    final type = question['question_type']?.toString() ?? '';

    final minValue = question['min_value'];
    final maxValue = question['max_value'];

    if (type == 'percentage') {
      return 'Rango: ${formatNumber(minValue)} a ${formatNumber(maxValue)} · saltos sugeridos de 10';
    }

    if (type == 'vas') {
      return 'Rango: ${formatNumber(minValue)} a ${formatNumber(maxValue)} · valores enteros';
    }

    return 'Rango: ${formatNumber(minValue)} a ${formatNumber(maxValue)}';
  }

  String typeLabel(String type) {
    switch (type) {
      case 'multiple_choice':
        return 'Opción múltiple';
      case 'percentage':
        return 'Porcentaje 0–100';
      case 'vas':
        return 'Escala visual análoga';
      default:
        return type.isEmpty ? 'Sin tipo' : type;
    }
  }

  IconData typeIcon(String type) {
    switch (type) {
      case 'multiple_choice':
        return Icons.checklist_outlined;
      case 'percentage':
        return Icons.percent_outlined;
      case 'vas':
        return Icons.linear_scale_outlined;
      default:
        return Icons.help_outline;
    }
  }

  Color typeColor(String type) {
    switch (type) {
      case 'multiple_choice':
        return AppTheme.primary;
      case 'percentage':
        return Colors.teal;
      case 'vas':
        return Colors.orange;
      default:
        return AppTheme.textMuted;
    }
  }

  void applyDefaultRangeForType({
    required String questionType,
    required TextEditingController minController,
    required TextEditingController maxController,
  }) {
    if (questionType == 'percentage') {
      minController.text = '0';
      maxController.text = '100';
      return;
    }

    if (questionType == 'vas') {
      minController.text = '1';
      maxController.text = '10';
      return;
    }

    minController.clear();
    maxController.clear();
  }

  int? parseIntegerOrNull(String value) {
    final cleanValue = value.trim();

    if (cleanValue.isEmpty) return null;

    return int.tryParse(cleanValue);
  }

  void sortQuestionsByOrder() {
    questions.sort((a, b) {
      final aOrder = questionOrder(a);
      final bOrder = questionOrder(b);

      if (aOrder != bOrder) {
        return aOrder.compareTo(bOrder);
      }

      final aText = a['question_text']?.toString() ?? '';
      final bText = b['question_text']?.toString() ?? '';

      return aText.compareTo(bText);
    });
  }

  Future<void> loadQuestions() async {
    try {
      final response = await Supabase.instance.client
          .from('questionnaire_questions')
          .select()
          .eq('questionnaire_id', widget.questionnaire['id'])
          .order('question_order', ascending: true);

      questions = response;
      sortQuestionsByOrder();

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        questions = [];
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar preguntas: $error'),
        ),
      );
    }
  }

  Future<void> saveQuestionnaireInfo() async {
    if (isSaving) return;

    final title = titleController.text.trim();

    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe el título del cuestionario.'),
        ),
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      await Supabase.instance.client.from('questionnaire_templates').update({
        'title': title,
        'description': descriptionController.text.trim(),
        'is_active': isActive,
      }).eq('id', widget.questionnaire['id']);

      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cuestionario actualizado.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar: $error'),
        ),
      );
    }
  }

  List<Map<String, dynamic>> parseOptions(dynamic rawOptions) {
    if (rawOptions == null) return [];

    try {
      final list = rawOptions as List;

      return list.map((option) {
        final item = Map<String, dynamic>.from(option as Map);

        return {
          'label': item['label']?.toString() ?? '',
          'value': item['value'] ?? 0,
        };
      }).toList();
    } catch (_) {
      return [];
    }
  }

  bool validateQuestionEdition({
    required String questionType,
    required String questionText,
    required int? minValue,
    required int? maxValue,
    required List<Map<String, dynamic>> optionList,
  }) {
    if (questionText.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe el texto de la pregunta.'),
        ),
      );
      return false;
    }

    if (questionType == 'multiple_choice' && optionList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Agrega al menos una opción.'),
        ),
      );
      return false;
    }

    if (questionType == 'percentage') {
      if (minValue != 0 || maxValue != 100) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Para porcentaje usa rango 0 a 100.'),
          ),
        );
        return false;
      }
    }

    if (questionType == 'vas') {
      if (minValue != 1 || maxValue != 10) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Para escala visual análoga usa rango 1 a 10.'),
          ),
        );
        return false;
      }
    }

    return true;
  }

  Future<void> editQuestion(dynamic question) async {
    final orderController = TextEditingController(
      text: questionOrder(question).toString(),
    );

    final textController = TextEditingController(
      text: question['question_text'] ?? '',
    );

    String questionType = question['question_type'] ?? 'multiple_choice';

    final minController = TextEditingController(
      text: question['min_value']?.toString() ?? '',
    );

    final maxController = TextEditingController(
      text: question['max_value']?.toString() ?? '',
    );

    if (questionType == 'percentage') {
      minController.text =
          minController.text.trim().isEmpty ? '0' : minController.text;
      maxController.text =
          maxController.text.trim().isEmpty ? '100' : maxController.text;
    }

    if (questionType == 'vas') {
      minController.text =
          minController.text.trim().isEmpty ? '1' : minController.text;
      maxController.text =
          maxController.text.trim().isEmpty ? '10' : maxController.text;
    }

    final List<TextEditingController> optionLabelControllers = [];
    final List<TextEditingController> optionValueControllers = [];

    final existingOptions = parseOptions(question['options']);

    if (existingOptions.isEmpty) {
      optionLabelControllers.add(TextEditingController(text: 'Sí'));
      optionValueControllers.add(TextEditingController(text: '1'));

      optionLabelControllers.add(TextEditingController(text: 'No'));
      optionValueControllers.add(TextEditingController(text: '0'));
    } else {
      for (final option in existingOptions) {
        optionLabelControllers.add(
          TextEditingController(
            text: option['label']?.toString() ?? '',
          ),
        );

        optionValueControllers.add(
          TextEditingController(
            text: formatNumber(option['value']),
          ),
        );
      }
    }

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            Future<void> saveEditedQuestion() async {
              final optionList = <Map<String, dynamic>>[];

              if (questionType == 'multiple_choice') {
                for (int i = 0; i < optionLabelControllers.length; i++) {
                  final label = optionLabelControllers[i].text.trim();
                  final valueText = optionValueControllers[i].text.trim();

                  if (label.isEmpty) continue;

                  optionList.add({
                    'label': label,
                    'value': int.tryParse(valueText) ?? 0,
                  });
                }
              }

              final minValue = questionType == 'multiple_choice'
                  ? null
                  : parseIntegerOrNull(minController.text);

              final maxValue = questionType == 'multiple_choice'
                  ? null
                  : parseIntegerOrNull(maxController.text);

              final isValid = validateQuestionEdition(
                questionType: questionType,
                questionText: textController.text.trim(),
                minValue: minValue,
                maxValue: maxValue,
                optionList: optionList,
              );

              if (!isValid) return;

              await Supabase.instance.client
                  .from('questionnaire_questions')
                  .update({
                'question_order': int.tryParse(orderController.text.trim()) ?? 0,
                'question_text': textController.text.trim(),
                'question_type': questionType,
                'min_value': minValue,
                'max_value': maxValue,
                'options': questionType == 'multiple_choice' ? optionList : null,
              }).eq('id', question['id']);

              if (bottomSheetContext.mounted) {
                Navigator.pop(bottomSheetContext, true);
              }
            }

            return Container(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 18,
                bottom: MediaQuery.of(modalContext).viewInsets.bottom + 24,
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
                    const Text(
                      'Editar pregunta',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.textDark,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Ajusta el texto, tipo de respuesta y puntaje de esta pregunta.',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _InputCard(
                      controller: orderController,
                      label: 'Orden',
                      icon: Icons.format_list_numbered,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 14),
                    _InputCard(
                      controller: textController,
                      label: 'Texto de la pregunta',
                      icon: Icons.help_outline,
                      maxLines: 5,
                      textInputAction: TextInputAction.newline,
                    ),
                    const SizedBox(height: 14),
                    _QuestionTypeDropdown(
                      value: questionType,
                      onChanged: (value) {
                        if (value == null) return;

                        setModalState(() {
                          questionType = value;

                          if (value == 'percentage' || value == 'vas') {
                            applyDefaultRangeForType(
                              questionType: value,
                              minController: minController,
                              maxController: maxController,
                            );
                          }
                        });
                      },
                    ),
                    if (questionType == 'multiple_choice') ...[
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Opciones de respuesta',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.textDark,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              setModalState(() {
                                optionLabelControllers.add(
                                  TextEditingController(
                                    text: 'Nueva opción',
                                  ),
                                );

                                optionValueControllers.add(
                                  TextEditingController(
                                    text: '0',
                                  ),
                                );
                              });
                            },
                            icon: const Icon(
                              Icons.add_circle_outline,
                              color: AppTheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (optionLabelControllers.isEmpty)
                        const _EmptySmallCard(
                          text: 'No hay opciones registradas.',
                        )
                      else
                        ...List.generate(
                          optionLabelControllers.length,
                          (index) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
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
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Opción ${index + 1}',
                                          style: const TextStyle(
                                            color: AppTheme.textDark,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () {
                                          setModalState(() {
                                            optionLabelControllers[index]
                                                .dispose();
                                            optionValueControllers[index]
                                                .dispose();

                                            optionLabelControllers
                                                .removeAt(index);
                                            optionValueControllers
                                                .removeAt(index);
                                          });
                                        },
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: Colors.red,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  _InputCard(
                                    controller: optionLabelControllers[index],
                                    label: 'Texto de la opción',
                                    icon: Icons.text_fields,
                                    textInputAction: TextInputAction.next,
                                  ),
                                  const SizedBox(height: 10),
                                  _InputCard(
                                    controller: optionValueControllers[index],
                                    label: 'Puntaje',
                                    icon: Icons.score_outlined,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    textInputAction: TextInputAction.done,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                    ],
                    if (questionType == 'percentage' || questionType == 'vas') ...[
                      const SizedBox(height: 14),
                      _InputCard(
                        controller: minController,
                        label: 'Valor mínimo',
                        icon: Icons.remove,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 14),
                      _InputCard(
                        controller: maxController,
                        label: 'Valor máximo',
                        icon: Icons.add,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) {
                          saveEditedQuestion();
                        },
                      ),
                      const SizedBox(height: 10),
                      _RangeHelpCard(
                        questionType: questionType,
                      ),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 54,
                      child: FilledButton.icon(
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Guardar pregunta'),
                        onPressed: saveEditedQuestion,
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

    orderController.dispose();
    textController.dispose();
    minController.dispose();
    maxController.dispose();

    for (final controller in optionLabelControllers) {
      controller.dispose();
    }

    for (final controller in optionValueControllers) {
      controller.dispose();
    }

    if (result == true) {
      await loadQuestions();
    }
  }

  Future<void> addQuestion() async {
    int nextOrder = 1;

    if (questions.isNotEmpty) {
      final highestOrder = questions
          .map((question) => questionOrder(question))
          .fold<int>(0, (previous, current) {
        return current > previous ? current : previous;
      });

      nextOrder = highestOrder + 1;
    }

    await Supabase.instance.client.from('questionnaire_questions').insert({
      'questionnaire_id': widget.questionnaire['id'],
      'question_order': nextOrder,
      'question_text': 'Nueva pregunta',
      'question_type': 'multiple_choice',
      'options': [
        {'label': 'Sí', 'value': 1},
        {'label': 'No', 'value': 0},
      ],
    });

    await loadQuestions();
  }

  Future<void> deleteQuestion(dynamic question) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Eliminar pregunta'),
          content: const Text(
            '¿Seguro que deseas eliminar esta pregunta?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    await Supabase.instance.client
        .from('questionnaire_questions')
        .delete()
        .eq('id', question['id']);

    await loadQuestions();
  }

  Widget buildOptionsPreview(dynamic question) {
    final options = parseOptions(question['options']);

    if (options.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        const Text(
          'Opciones',
          style: TextStyle(
            color: AppTheme.textDark,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        ...options.map((option) {
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: AppTheme.softBlue,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    option['label']?.toString() ?? '',
                    style: const TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${formatNumber(option['value'])} pts',
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget buildQuestionCard(dynamic question) {
    final type = question['question_type']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: typeColor(type).withOpacity(0.12),
                child: Icon(
                  typeIcon(type),
                  color: typeColor(type),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${questionOrder(question)}. ${question['question_text']}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: AppTheme.textDark,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _TypeBadge(
            label: typeLabel(type),
            color: typeColor(type),
          ),
          if (type == 'multiple_choice') buildOptionsPreview(question),
          if (type == 'percentage' || type == 'vas') ...[
            const SizedBox(height: 10),
            Text(
              rangeDescription(question),
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => editQuestion(question),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar'),
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                onPressed: () => deleteQuestion(question),
                icon: const Icon(Icons.delete_outline),
                color: Colors.red,
              ),
            ],
          ),
        ],
      ),
    );
  }

  String activeLabel() {
    return isActive ? 'Activo' : 'Inactivo';
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.questionnaire['code']?.toString() ?? '';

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
                        onBack: () => Navigator.pop(context),
                        onAddQuestion: addQuestion,
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                          children: [
                            Container(
                              padding: const EdgeInsets.all(22),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.94),
                                borderRadius: BorderRadius.circular(30),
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
                                  Row(
                                    children: [
                                      const CircleAvatar(
                                        radius: 28,
                                        backgroundColor: AppTheme.softBlue,
                                        child: Icon(
                                          Icons.assignment_outlined,
                                          color: AppTheme.primary,
                                          size: 30,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (code.trim().isNotEmpty)
                                              _CodeBadge(
                                                code: code.toUpperCase(),
                                              ),
                                            const SizedBox(height: 6),
                                            const Text(
                                              'Información del cuestionario',
                                              style: TextStyle(
                                                color: AppTheme.textDark,
                                                fontSize: 22,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: -0.2,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      _TypeBadge(
                                        label: activeLabel(),
                                        color: isActive
                                            ? AppTheme.success
                                            : AppTheme.textMuted,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 22),
                                  _InputCard(
                                    controller: titleController,
                                    label: 'Título',
                                    icon: Icons.title_outlined,
                                    textInputAction: TextInputAction.next,
                                  ),
                                  const SizedBox(height: 14),
                                  _InputCard(
                                    controller: descriptionController,
                                    label: 'Descripción',
                                    icon: Icons.description_outlined,
                                    maxLines: 3,
                                    textInputAction: TextInputAction.newline,
                                  ),
                                  const SizedBox(height: 18),
                                  SwitchListTile(
                                    value: isActive,
                                    activeColor: AppTheme.primary,
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text(
                                      'Cuestionario activo',
                                      style: TextStyle(
                                        color: AppTheme.textDark,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    subtitle: const Text(
                                      'Si está activo, podrá asignarse a pacientes.',
                                      style: TextStyle(
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                    onChanged: (value) {
                                      setState(() {
                                        isActive = value;
                                      });
                                    },
                                  ),
                                  const SizedBox(height: 20),
                                  SizedBox(
                                    height: 54,
                                    width: double.infinity,
                                    child: FilledButton.icon(
                                      onPressed: isSaving
                                          ? null
                                          : saveQuestionnaireInfo,
                                      icon: isSaving
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Icon(Icons.save),
                                      label: Text(
                                        isSaving
                                            ? 'Guardando...'
                                            : 'Guardar información',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 28),
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Preguntas',
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                      color: AppTheme.textDark,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primary.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    '${questions.length}',
                                    style: const TextStyle(
                                      color: AppTheme.primary,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (questions.isEmpty)
                              const _EmptySmallCard(
                                text:
                                    'Este cuestionario aún no tiene preguntas.',
                              )
                            else
                              ...questions.map(buildQuestionCard),
                            const SizedBox(height: 90),
                          ],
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

class _TopBar extends StatelessWidget {
  final VoidCallback onBack;
  final VoidCallback onAddQuestion;

  const _TopBar({
    required this.onBack,
    required this.onAddQuestion,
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
          const Expanded(
            child: Text(
              'Cuestionario',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppTheme.textDark,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: AppTheme.primary,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onAddQuestion,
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
                      'Pregunta',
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

class _QuestionTypeDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String?> onChanged;

  const _QuestionTypeDropdown({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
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
          items: const [
            DropdownMenuItem(
              value: 'multiple_choice',
              child: Text('Opción múltiple'),
            ),
            DropdownMenuItem(
              value: 'percentage',
              child: Text('Porcentaje 0–100'),
            ),
            DropdownMenuItem(
              value: 'vas',
              child: Text('Escala visual análoga'),
            ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _CodeBadge extends StatelessWidget {
  final String code;

  const _CodeBadge({
    required this.code,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        code,
        style: const TextStyle(
          color: AppTheme.primary,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _TypeBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _TypeBadge({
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
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _RangeHelpCard extends StatelessWidget {
  final String questionType;

  const _RangeHelpCard({
    required this.questionType,
  });

  @override
  Widget build(BuildContext context) {
    String text = 'Usa valores enteros.';

    if (questionType == 'percentage') {
      text =
          'Para ABC usa 0 a 100. En la respuesta del paciente se mostrará de 10 en 10.';
    }

    if (questionType == 'vas') {
      text = 'Para EVA y vértigo visual usa 1 a 10, sin decimales.';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.softBlue.withOpacity(0.8),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.primary.withOpacity(0.12),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline,
            color: AppTheme.primary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
                height: 1.3,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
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
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  const _InputCard({
    required this.controller,
    required this.label,
    required this.icon,
    this.maxLines = 1,
    this.keyboardType,
    this.inputFormatters,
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
        inputFormatters: inputFormatters,
        textInputAction: textInputAction,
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

class _EmptySmallCard extends StatelessWidget {
  final String text;

  const _EmptySmallCard({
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