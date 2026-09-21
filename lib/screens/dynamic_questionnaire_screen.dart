import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/equilibra_mark.dart';

class DynamicQuestionnaireScreen extends StatefulWidget {
  final String questionnaireCode;
  final String questionnaireTitle;
  final String responseId;

  const DynamicQuestionnaireScreen({
    super.key,
    required this.questionnaireCode,
    required this.questionnaireTitle,
    required this.responseId,
  });

  @override
  State<DynamicQuestionnaireScreen> createState() =>
      _DynamicQuestionnaireScreenState();
}

class _DynamicQuestionnaireScreenState
    extends State<DynamicQuestionnaireScreen> {
  bool isLoading = true;
  bool isSaving = false;

  dynamic questionnaire;
  List<dynamic> questions = [];

  Map<String, dynamic> answers = {};

  final FocusNode pageFocusNode = FocusNode();
  final ScrollController scrollController = ScrollController();
  final Map<String, GlobalKey> questionKeys = {};

  int activeQuestionIndex = 0;

  @override
  void initState() {
    super.initState();
    loadQuestionnaire();
  }

  @override
  void dispose() {
    pageFocusNode.dispose();
    scrollController.dispose();
    super.dispose();
  }

  String get questionnaireCode {
    return widget.questionnaireCode.toUpperCase().trim();
  }

  bool get isAbcQuestionnaire {
    return questionnaireCode == 'ABC';
  }

  bool get isVasQuestionnaire {
    return questionnaireCode == 'VAS' || questionnaireCode == 'EVA';
  }

  bool get isVisualVertigoQuestionnaire {
    return questionnaireCode == 'VISUAL_VERTIGO';
  }

  int get answeredCount => answers.length;

  double get progress {
    if (questions.isEmpty) return 0;

    final value = answeredCount / questions.length;

    if (value < 0) return 0;
    if (value > 1) return 1;

    return value;
  }

  bool get allAnswered {
    return questions.isNotEmpty && answers.length == questions.length;
  }

  int questionOrder(dynamic question) {
    final rawOrder = question['question_order'];

    if (rawOrder == null) return 0;
    if (rawOrder is int) return rawOrder;
    if (rawOrder is double) return rawOrder.toInt();

    return int.tryParse(rawOrder.toString().trim()) ?? 0;
  }

  int asInt(dynamic value, {int fallback = 0}) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is double) return value.round();

    return double.tryParse(value.toString())?.round() ?? fallback;
  }

  double asDouble(dynamic value, {double fallback = 0}) {
    if (value == null) return fallback;
    if (value is int) return value.toDouble();
    if (value is double) return value;

    return double.tryParse(value.toString()) ?? fallback;
  }

  String formatNumber(dynamic value) {
    if (value == null) return '0';

    final parsed = asDouble(value);

    if (parsed == parsed.roundToDouble()) {
      return parsed.toInt().toString();
    }

    return parsed.toStringAsFixed(1);
  }

  int nearestTen(dynamic value) {
    final raw = asDouble(value, fallback: 50);
    final rounded = (raw / 10).round() * 10;

    if (rounded < 0) return 0;
    if (rounded > 100) return 100;

    return rounded;
  }

  int nearestIntegerInRange({
    required dynamic value,
    required int min,
    required int max,
  }) {
    final rounded = asDouble(value, fallback: min.toDouble()).round();

    if (rounded < min) return min;
    if (rounded > max) return max;

    return rounded;
  }

  List<dynamic> questionOptions(dynamic question) {
    final rawOptions = question['options'];

    if (rawOptions is List) {
      return rawOptions;
    }

    return [];
  }

  double questionMaxPossibleValue(dynamic question) {
    final rawMaxValue = question['max_value'];

    if (rawMaxValue != null) {
      return asDouble(rawMaxValue);
    }

    final options = questionOptions(question);

    if (options.isEmpty) return 0;

    double maxValue = 0;

    for (final option in options) {
      final value = asDouble(option['value']);

      if (value > maxValue) {
        maxValue = value;
      }
    }

    return maxValue;
  }

  String questionKeyValue(dynamic question) {
    return question['id']?.toString() ?? '';
  }

  GlobalKey keyForQuestion(dynamic question) {
    final keyValue = questionKeyValue(question);

    questionKeys[keyValue] ??= GlobalKey();

    return questionKeys[keyValue]!;
  }

  dynamic activeQuestion() {
    if (questions.isEmpty) return null;
    if (activeQuestionIndex < 0) return questions.first;
    if (activeQuestionIndex >= questions.length) return questions.last;

    return questions[activeQuestionIndex];
  }

  bool isActiveQuestion(dynamic question) {
    final current = activeQuestion();
    if (current == null) return false;

    return questionKeyValue(current) == questionKeyValue(question);
  }

  void requestPageFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      pageFocusNode.requestFocus();
    });
  }

  void scrollToActiveQuestion() {
    if (questions.isEmpty) return;

    final question = activeQuestion();
    if (question == null) return;

    final key = keyForQuestion(question);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = key.currentContext;
      if (context == null) return;

      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        alignment: 0.12,
      );
    });
  }

  void setActiveQuestionIndex(int index) {
    if (questions.isEmpty) return;

    final safeIndex = index.clamp(0, questions.length - 1);

    setState(() {
      activeQuestionIndex = safeIndex;
    });

    scrollToActiveQuestion();
    requestPageFocus();
  }

  void moveActiveQuestion(int delta) {
    setActiveQuestionIndex(activeQuestionIndex + delta);
  }

  int? numberFromKey(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      return 0;
    }
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      return 1;
    }
    if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      return 2;
    }
    if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
      return 3;
    }
    if (key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.numpad4) {
      return 4;
    }
    if (key == LogicalKeyboardKey.digit5 || key == LogicalKeyboardKey.numpad5) {
      return 5;
    }
    if (key == LogicalKeyboardKey.digit6 || key == LogicalKeyboardKey.numpad6) {
      return 6;
    }
    if (key == LogicalKeyboardKey.digit7 || key == LogicalKeyboardKey.numpad7) {
      return 7;
    }
    if (key == LogicalKeyboardKey.digit8 || key == LogicalKeyboardKey.numpad8) {
      return 8;
    }
    if (key == LogicalKeyboardKey.digit9 || key == LogicalKeyboardKey.numpad9) {
      return 9;
    }

    return null;
  }

  void selectByNumber(int number) {
    final question = activeQuestion();
    if (question == null) return;

    final questionType = question['question_type']?.toString() ?? '';

    if (questionType == 'multiple_choice') {
      final options = questionOptions(question);
      final optionIndex = number - 1;

      if (optionIndex < 0 || optionIndex >= options.length) return;

      setAnswer(
        question: question,
        value: options[optionIndex]['value'],
        moveNext: true,
      );

      return;
    }

    if (questionType == 'percentage') {
      final value = number * 10;

      setAnswer(
        question: question,
        value: value.clamp(0, 100),
      );

      return;
    }

    if (questionType == 'vas') {
      final minValue = asInt(question['min_value'], fallback: 1);
      final maxValue = asInt(question['max_value'], fallback: 10);
      final safeMin = minValue < 1 ? 1 : minValue;
      final safeMax = maxValue < safeMin ? 10 : maxValue;

      if (number < safeMin || number > safeMax) return;

      setAnswer(
        question: question,
        value: number,
      );
    }
  }

  void adjustActiveQuestionValue(int delta) {
    final question = activeQuestion();
    if (question == null) return;

    final questionId = question['id'];
    final questionType = question['question_type']?.toString() ?? '';

    if (questionType == 'multiple_choice') {
      final options = questionOptions(question);
      if (options.isEmpty) return;

      final currentValue = answers[questionId];
      int currentIndex = options.indexWhere(
        (option) => option['value'].toString() == currentValue.toString(),
      );

      if (currentIndex < 0) currentIndex = 0;

      final newIndex = (currentIndex + delta).clamp(0, options.length - 1);

      setAnswer(
        question: question,
        value: options[newIndex]['value'],
      );

      return;
    }

    if (questionType == 'percentage') {
      final current = nearestTen(answers[questionId] ?? 50);
      final newValue = (current + (delta * 10)).clamp(0, 100);

      setAnswer(
        question: question,
        value: newValue,
      );

      return;
    }

    if (questionType == 'vas') {
      final minValue = asInt(question['min_value'], fallback: 1);
      final maxValue = asInt(question['max_value'], fallback: 10);
      final safeMin = minValue < 1 ? 1 : minValue;
      final safeMax = maxValue < safeMin ? 10 : maxValue;

      final current = nearestIntegerInRange(
        value: answers[questionId] ?? safeMin,
        min: safeMin,
        max: safeMax,
      );

      final newValue = (current + delta).clamp(safeMin, safeMax);

      setAnswer(
        question: question,
        value: newValue,
      );
    }
  }

  void jumpToFirstUnanswered() {
    final index = questions.indexWhere(
      (question) => !answers.containsKey(question['id']),
    );

    if (index >= 0) {
      setActiveQuestionIndex(index);
    }
  }

  KeyEventResult handleKeyboardEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.tab) {
      moveActiveQuestion(1);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.pageUp) {
      moveActiveQuestion(-1);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowRight) {
      adjustActiveQuestionValue(1);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowLeft) {
      adjustActiveQuestionValue(-1);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.home) {
      setActiveQuestionIndex(0);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.end) {
      setActiveQuestionIndex(questions.length - 1);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (allAnswered) {
        if (!isSaving) {
          saveQuestionnaire();
        }
      } else {
        final question = activeQuestion();

        if (question != null && answers.containsKey(question['id'])) {
          moveActiveQuestion(1);
        } else {
          jumpToFirstUnanswered();
        }
      }

      return KeyEventResult.handled;
    }

    final number = numberFromKey(key);

    if (number != null) {
      selectByNumber(number);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  String getInstructions() {
    switch (questionnaireCode) {
      case 'DHI':
        return 'Selecciona la respuesta que mejor describa cómo te sientes debido a tu problema de mareo o equilibrio.';

      case 'HADS':
        return 'Responde según cómo te has sentido durante la última semana.';

      case 'ABC':
        return 'Indica qué tanta confianza tienes para realizar cada actividad sin perder el equilibrio. Usa valores de 10 en 10.';

      case 'VAS':
      case 'EVA':
        return 'Selecciona un número entero del 1 al 10 para indicar qué tan intensos son tus síntomas actualmente.';

      case 'VISUAL_VERTIGO':
        return 'Selecciona un número entero del 1 al 10 para indicar qué tanto malestar o mareo te provoca cada situación visual.';

      case 'VRBQ':
        return 'Responde cada reactivo según tu experiencia reciente. El resultado ayudará a valorar evolución y beneficio de la rehabilitación vestibular.';

      case 'SHEPARD_DISABILITY':
        return 'Selecciona la opción que mejor describa cómo tus síntomas afectan tus actividades diarias.';

      case 'POST_THERAPY_SYMPTOMS':
        return 'Selecciona la opción que mejor describa cómo percibes tus síntomas después de la rehabilitación vestibular.';

      default:
        return 'Contesta todas las preguntas antes de finalizar.';
    }
  }

  String questionnaireDescription() {
    final description = questionnaire?['description']?.toString().trim() ?? '';

    if (description.isNotEmpty) return description;

    return 'Cuestionario asignado por tu médico.';
  }

  Future<void> loadQuestionnaire() async {
    try {
      final questionnaireResponse = await Supabase.instance.client
          .from('questionnaire_templates')
          .select()
          .eq('code', widget.questionnaireCode)
          .single();

      final questionsResponse = await Supabase.instance.client
          .from('questionnaire_questions')
          .select()
          .eq('questionnaire_id', questionnaireResponse['id'])
          .order('question_order', ascending: true);

      questionsResponse.sort((a, b) {
        final aOrder = questionOrder(a);
        final bOrder = questionOrder(b);

        if (aOrder != bOrder) {
          return aOrder.compareTo(bOrder);
        }

        final aText = a['question_text']?.toString() ?? '';
        final bText = b['question_text']?.toString() ?? '';

        return aText.compareTo(bText);
      });

      if (!mounted) return;

      setState(() {
        questionnaire = questionnaireResponse;
        questions = questionsResponse;
        isLoading = false;
        activeQuestionIndex = 0;
      });

      requestPageFocus();
      scrollToActiveQuestion();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar cuestionario: $error'),
        ),
      );
    }
  }

  String severityFromDhiTotal(double totalScore) {
    if (totalScore <= 30) {
      return 'Discapacidad leve';
    } else if (totalScore <= 60) {
      return 'Discapacidad moderada';
    } else {
      return 'Discapacidad severa';
    }
  }

  String hadsCategory(double score) {
    if (score <= 7) {
      return 'Normal';
    } else if (score <= 10) {
      return 'Caso probable';
    } else {
      return 'Caso clínico';
    }
  }

  String answerLabelForQuestion(dynamic question, dynamic selectedValue) {
    final options = questionOptions(question);

    for (final option in options) {
      final value = option['value'];

      if (value.toString() == selectedValue.toString()) {
        return option['label']?.toString() ?? selectedValue.toString();
      }
    }

    return selectedValue.toString();
  }

  String shepardInterpretation(double score) {
    switch (score.toInt()) {
      case 0:
        return 'Sin síntomas.';
      case 1:
        return 'Molestia.';
      case 2:
        return 'Puede realizar su trabajo, pero las actividades en exterior le molestan.';
      case 3:
        return 'Los síntomas interfieren con su trabajo y actividades externas.';
      case 4:
        return 'Actualmente con incapacidad o ha tenido que cambiar de trabajo por los síntomas.';
      case 5:
        return 'Incapaz de trabajar por más de un año.';
      default:
        return 'Interpretación no disponible.';
    }
  }

  String postTherapyInterpretation(double score) {
    switch (score.toInt()) {
      case 0:
        return 'Sin síntomas.';
      case 1:
        return 'Marcada mejoría.';
      case 2:
        return 'Leve mejoría, persisten síntomas.';
      case 3:
        return 'Sin cambios.';
      case 4:
        return 'Los síntomas están peor después de la terapia.';
      default:
        return 'Interpretación no disponible.';
    }
  }

  String vrbqInterpretation({
    required double totalScore,
    required double maxPossibleScore,
  }) {
    if (maxPossibleScore <= 0) {
      return 'VRBQ completado. Mayor puntaje indica mayor carga sintomática según la configuración del instrumento.';
    }

    final percent = (totalScore / maxPossibleScore) * 100;

    String category;

    if (percent <= 25) {
      category = 'baja carga sintomática reportada';
    } else if (percent <= 50) {
      category = 'carga sintomática leve a moderada';
    } else if (percent <= 75) {
      category = 'carga sintomática moderada a alta';
    } else {
      category = 'alta carga sintomática reportada';
    }

    return 'VRBQ: ${totalScore.toInt()}/${maxPossibleScore.toInt()} puntos (${percent.toStringAsFixed(1)}%). Interpretación orientativa: $category.';
  }

  Future<void> saveQuestionnaire() async {
    if (answers.length != questions.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Te faltan ${questions.length - answers.length} preguntas por responder.',
          ),
        ),
      );
      jumpToFirstUnanswered();
      return;
    }

    setState(() {
      isSaving = true;
    });

    double totalScore = 0;
    double maxPossibleScore = 0;

    final Map<int, double> scoreByQuestionOrder = {};

    try {
      await Supabase.instance.client
          .from('questionnaire_response_answers')
          .delete()
          .eq('response_id', widget.responseId);

      for (final question in questions) {
        final questionId = question['id'];
        final order = questionOrder(question);

        final answer = answers[questionId];

        final numericValue = asDouble(answer);

        totalScore += numericValue;
        maxPossibleScore += questionMaxPossibleValue(question);
        scoreByQuestionOrder[order] = numericValue;

        final questionType = question['question_type'];

        final answerText = questionType == 'multiple_choice'
            ? answerLabelForQuestion(question, answer)
            : formatNumber(answer);

        await Supabase.instance.client
            .from('questionnaire_response_answers')
            .insert({
          'response_id': widget.responseId,
          'question_id': questionId,
          'answer_numeric': numericValue,
          'answer_text': answerText,
        });
      }

      String interpretation = '';

      if (questionnaireCode == 'DHI') {
        final physicalItems = [1, 4, 8, 11, 13, 17, 25];
        final emotionalItems = [2, 9, 10, 15, 18, 20, 21, 22, 23];
        final functionalItems = [3, 5, 6, 7, 12, 14, 16, 19, 24];

        double physicalScore = 0;
        double emotionalScore = 0;
        double functionalScore = 0;

        for (final item in physicalItems) {
          physicalScore += scoreByQuestionOrder[item] ?? 0;
        }

        for (final item in emotionalItems) {
          emotionalScore += scoreByQuestionOrder[item] ?? 0;
        }

        for (final item in functionalItems) {
          functionalScore += scoreByQuestionOrder[item] ?? 0;
        }

        final severity = severityFromDhiTotal(totalScore);

        interpretation =
            '$severity. Subescalas: física ${physicalScore.toInt()}/28, emocional ${emotionalScore.toInt()}/36, funcional ${functionalScore.toInt()}/36.';
      }

      if (questionnaireCode == 'HADS') {
        final anxietyItems = [1, 3, 5, 7, 9, 11, 13];
        final depressionItems = [2, 4, 6, 8, 10, 12, 14];

        double anxietyScore = 0;
        double depressionScore = 0;

        for (final item in anxietyItems) {
          anxietyScore += scoreByQuestionOrder[item] ?? 0;
        }

        for (final item in depressionItems) {
          depressionScore += scoreByQuestionOrder[item] ?? 0;
        }

        final anxietyCategory = hadsCategory(anxietyScore);
        final depressionCategory = hadsCategory(depressionScore);

        interpretation =
            'HADS-A ansiedad: ${anxietyScore.toInt()}/21 ($anxietyCategory). HADS-D depresión: ${depressionScore.toInt()}/21 ($depressionCategory).';
      }

      if (questionnaireCode == 'ABC') {
        final average = totalScore / questions.length;

        if (average >= 80) {
          interpretation = 'Alta confianza en el equilibrio';
        } else if (average >= 50) {
          interpretation = 'Confianza moderada';
        } else {
          interpretation = 'Baja confianza en el equilibrio';
        }

        totalScore = average;
      }

      if (questionnaireCode == 'VAS' || questionnaireCode == 'EVA') {
        interpretation = 'Mayor puntaje indica mayor intensidad de síntomas.';
      }

      if (questionnaireCode == 'VISUAL_VERTIGO') {
        final average = totalScore / questions.length;

        if (average <= 3) {
          interpretation = 'Síntomas visuales leves';
        } else if (average <= 6) {
          interpretation = 'Síntomas visuales moderados';
        } else {
          interpretation = 'Síntomas visuales severos';
        }

        totalScore = average;
      }

      if (questionnaireCode == 'VRBQ') {
        interpretation = vrbqInterpretation(
          totalScore: totalScore,
          maxPossibleScore: maxPossibleScore,
        );
      }

      if (questionnaireCode == 'SHEPARD_DISABILITY') {
        interpretation = shepardInterpretation(totalScore);
      }

      if (questionnaireCode == 'POST_THERAPY_SYMPTOMS') {
        interpretation = postTherapyInterpretation(totalScore);
      }

      await Supabase.instance.client.from('questionnaire_responses').update({
        'status': 'COMPLETED',
        'total_score': totalScore,
        'interpretation': interpretation,
        'completed_at': DateTime.now().toIso8601String(),
      }).eq('id', widget.responseId);

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar cuestionario: $error'),
        ),
      );
    }
  }

  void setAnswer({
    required dynamic question,
    required dynamic value,
    bool moveNext = false,
  }) {
    final questionId = question['id'];

    setState(() {
      answers[questionId] = value;
      activeQuestionIndex = questions.indexWhere(
        (item) => questionKeyValue(item) == questionKeyValue(question),
      );
      if (activeQuestionIndex < 0) activeQuestionIndex = 0;
    });

    requestPageFocus();

    if (moveNext && activeQuestionIndex < questions.length - 1) {
      moveActiveQuestion(1);
    }
  }

  Widget buildMultipleChoiceQuestion(dynamic question) {
    final questionId = question['id'];
    final options = questionOptions(question);

    return KeyedSubtree(
      key: keyForQuestion(question),
      child: _QuestionCard(
        number: questionOrder(question),
        questionText: question['question_text']?.toString() ?? '',
        answered: answers.containsKey(questionId),
        active: isActiveQuestion(question),
        child: Column(
          children: options.map((option) {
            final label = option['label']?.toString() ?? '';
            final value = option['value'];
            final selected =
                answers[questionId]?.toString() == value.toString();

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: selected
                    ? AppTheme.primary.withOpacity(0.09)
                    : AppTheme.background.withOpacity(0.72),
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    setAnswer(
                      question: question,
                      value: value,
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected
                            ? AppTheme.primary.withOpacity(0.60)
                            : AppTheme.softBlue.withOpacity(0.95),
                        width: selected ? 1.6 : 1.1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Radio<dynamic>(
                          value: value,
                          groupValue: answers[questionId],
                          activeColor: AppTheme.primary,
                          onChanged: (selectedValue) {
                            setAnswer(
                              question: question,
                              value: selectedValue,
                            );
                          },
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: selected
                                  ? AppTheme.primaryDark
                                  : AppTheme.textDark,
                              fontSize: 14,
                              height: 1.35,
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget buildPercentageQuestion(dynamic question) {
    final questionId = question['id'];

    final hasAnswer = answers.containsKey(questionId);
    final currentValue = nearestTen(answers[questionId] ?? 50).toDouble();

    return KeyedSubtree(
      key: keyForQuestion(question),
      child: _QuestionCard(
        number: questionOrder(question),
        questionText: question['question_text']?.toString() ?? '',
        answered: hasAnswer,
        active: isActiveQuestion(question),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              hasAnswer ? '${currentValue.toInt()}%' : 'Selecciona un valor',
              style: TextStyle(
                fontSize: hasAnswer ? 34 : 22,
                fontWeight: FontWeight.w900,
                color: hasAnswer ? AppTheme.primary : AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 10),
            Slider(
              value: currentValue,
              min: 0,
              max: 100,
              divisions: 10,
              label: '${currentValue.toInt()}%',
              onChanged: (value) {
                setAnswer(
                  question: question,
                  value: nearestTen(value),
                );
              },
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '0%',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '100%',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: List.generate(11, (index) {
                final value = index * 10;
                final isSelected = hasAnswer && value == currentValue.toInt();

                return ChoiceChip(
                  label: Text('$value'),
                  selected: isSelected,
                  selectedColor: AppTheme.primary.withOpacity(0.16),
                  labelStyle: TextStyle(
                    color: isSelected ? AppTheme.primary : AppTheme.textMuted,
                    fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                  ),
                  side: BorderSide(
                    color: isSelected
                        ? AppTheme.primary.withOpacity(0.35)
                        : AppTheme.softBlue.withOpacity(0.95),
                  ),
                  onSelected: (_) {
                    setAnswer(
                      question: question,
                      value: value,
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildVASQuestion(dynamic question) {
    final questionId = question['id'];

    final minValue = asInt(question['min_value'], fallback: 1);
    final maxValue = asInt(question['max_value'], fallback: 10);

    final safeMin = minValue < 1 ? 1 : minValue;
    final safeMax = maxValue < safeMin ? 10 : maxValue;

    final hasAnswer = answers.containsKey(questionId);

    final currentValue = nearestIntegerInRange(
      value: answers[questionId] ?? safeMin,
      min: safeMin,
      max: safeMax,
    );

    String emoji = '🙂';

    if (currentValue >= 8) {
      emoji = '😭';
    } else if (currentValue >= 6) {
      emoji = '😣';
    } else if (currentValue >= 4) {
      emoji = '😕';
    } else if (currentValue >= 2) {
      emoji = '🙂';
    } else {
      emoji = '😄';
    }

    return KeyedSubtree(
      key: keyForQuestion(question),
      child: _QuestionCard(
        number: questionOrder(question),
        questionText: question['question_text']?.toString() ?? '',
        answered: hasAnswer,
        active: isActiveQuestion(question),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              hasAnswer ? emoji : '🙂',
              style: const TextStyle(
                fontSize: 44,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hasAnswer ? currentValue.toString() : 'Selecciona un valor',
              style: TextStyle(
                fontSize: hasAnswer ? 38 : 22,
                fontWeight: FontWeight.w900,
                color: hasAnswer ? AppTheme.primary : AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            Slider(
              value: currentValue.toDouble(),
              min: safeMin.toDouble(),
              max: safeMax.toDouble(),
              divisions: safeMax - safeMin,
              label: currentValue.toString(),
              onChanged: (value) {
                setAnswer(
                  question: question,
                  value: nearestIntegerInRange(
                    value: value,
                    min: safeMin,
                    max: safeMax,
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    safeMin.toString(),
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    safeMax.toString(),
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: List.generate(
                safeMax - safeMin + 1,
                (index) {
                  final value = safeMin + index;
                  final isSelected = hasAnswer && value == currentValue;

                  return ChoiceChip(
                    label: Text(value.toString()),
                    selected: isSelected,
                    selectedColor: AppTheme.primary.withOpacity(0.16),
                    labelStyle: TextStyle(
                      color: isSelected ? AppTheme.primary : AppTheme.textMuted,
                      fontWeight:
                          isSelected ? FontWeight.w900 : FontWeight.w600,
                    ),
                    side: BorderSide(
                      color: isSelected
                          ? AppTheme.primary.withOpacity(0.35)
                          : AppTheme.softBlue.withOpacity(0.95),
                    ),
                    onSelected: (_) {
                      setAnswer(
                        question: question,
                        value: value,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildQuestion(dynamic question) {
    final questionType = question['question_type']?.toString() ?? '';

    if (questionType == 'multiple_choice') {
      return buildMultipleChoiceQuestion(question);
    }

    if (questionType == 'percentage') {
      return buildPercentageQuestion(question);
    }

    if (questionType == 'vas') {
      return buildVASQuestion(question);
    }

    return KeyedSubtree(
      key: keyForQuestion(question),
      child: _UnsupportedQuestionCard(
        questionText: question['question_text']?.toString() ?? '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Focus(
        focusNode: pageFocusNode,
        autofocus: true,
        onKeyEvent: handleKeyboardEvent,
        child: Stack(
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
                          title: widget.questionnaireTitle,
                          onBack: () => Navigator.pop(context),
                        ),
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: requestPageFocus,
                            child: ListView(
                              controller: scrollController,
                              padding:
                                  const EdgeInsets.fromLTRB(24, 12, 24, 24),
                              children: [
                                _HeaderCard(
                                  title: widget.questionnaireTitle,
                                  description: questionnaireDescription(),
                                  instructions: getInstructions(),
                                  answered: answeredCount,
                                  total: questions.length,
                                  progress: progress,
                                ),
                                const SizedBox(height: 12),
                                const _KeyboardHintCard(),
                                const SizedBox(height: 22),
                                ...questions.map(buildQuestion),
                                const SizedBox(height: 30),
                                SizedBox(
                                  height: 56,
                                  child: FilledButton.icon(
                                    onPressed:
                                        isSaving ? null : saveQuestionnaire,
                                    icon: isSaving
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(Icons.check_circle),
                                    label: Text(
                                      isSaving
                                          ? 'Guardando...'
                                          : 'Finalizar cuestionario',
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 40),
                              ],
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
  final String title;
  final VoidCallback onBack;

  const _TopBar({
    required this.title,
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
          const EquilibraMark(size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textDark,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  final String title;
  final String description;
  final String instructions;
  final int answered;
  final int total;
  final double progress;

  const _HeaderCard({
    required this.title,
    required this.description,
    required this.instructions,
    required this.answered,
    required this.total,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
              const EquilibraMark(size: 58),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            description,
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 14,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (instructions.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    color: AppTheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      instructions,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 9,
                    backgroundColor: AppTheme.softBlue,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$answered/$total',
                style: const TextStyle(
                  color: AppTheme.primary,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KeyboardHintCard extends StatelessWidget {
  const _KeyboardHintCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: AppTheme.softBlue.withOpacity(0.65),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Text(
        'Teclado: ↑/↓ cambia de pregunta · ←/→ ajusta opciones o escala · números seleccionan respuesta · Enter avanza o finaliza.',
        style: TextStyle(
          color: AppTheme.primaryDark,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          height: 1.35,
        ),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final int number;
  final String questionText;
  final bool answered;
  final bool active;
  final Widget child;

  const _QuestionCard({
    required this.number,
    required this.questionText,
    required this.answered,
    required this.active,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final numberText = number <= 0 ? '' : '$number. ';

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: active
              ? AppTheme.primary.withOpacity(0.75)
              : answered
                  ? AppTheme.primary.withOpacity(0.18)
                  : AppTheme.softBlue.withOpacity(0.95),
          width: active ? 2.0 : 1.1,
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
                radius: 18,
                backgroundColor:
                    answered ? AppTheme.softGreen : AppTheme.softBlue,
                child: Icon(
                  answered ? Icons.check : Icons.question_mark,
                  color: answered ? AppTheme.success : AppTheme.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '$numberText$questionText',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textDark,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _UnsupportedQuestionCard extends StatelessWidget {
  final String questionText;

  const _UnsupportedQuestionCard({
    required this.questionText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: AppTheme.softOrange,
          width: 1.1,
        ),
      ),
      child: Text(
        questionText.isEmpty
            ? 'Pregunta no compatible.'
            : 'Pregunta no compatible: $questionText',
        style: const TextStyle(
          color: AppTheme.textMuted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
