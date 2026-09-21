import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class ClinicalNotesScreen extends StatefulWidget {
  final String patientId;
  final String patientName;

  const ClinicalNotesScreen({
    super.key,
    required this.patientId,
    required this.patientName,
  });

  @override
  State<ClinicalNotesScreen> createState() => _ClinicalNotesScreenState();
}

class _ClinicalNotesScreenState extends State<ClinicalNotesScreen> {
  final TextEditingController noteController = TextEditingController();

  bool isLoading = true;
  bool isSaving = false;

  List<dynamic> notes = [];

  @override
  void initState() {
    super.initState();
    loadNotes();
  }

  @override
  void dispose() {
    noteController.dispose();
    super.dispose();
  }

  Future<void> loadNotes() async {
    try {
      final response = await Supabase.instance.client
          .from('clinical_notes')
          .select()
          .eq('patient_id', widget.patientId)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        notes = response;
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar notas clínicas: $error'),
        ),
      );
    }
  }

  DateTime? parseDate(dynamic dateText) {
    if (dateText == null) return null;

    final date = DateTime.tryParse(dateText.toString());
    if (date == null) return null;

    return date.toLocal();
  }

  bool isSameLocalDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool canEditNote(dynamic note) {
    final createdAt = parseDate(note['created_at']);
    if (createdAt == null) return false;

    return isSameLocalDay(createdAt, DateTime.now());
  }

  String readableDateTime(dynamic dateText) {
    final local = parseDate(dateText);

    if (local == null) return '';

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');

    return '$day/$month/$year $hour:$minute';
  }

  Future<void> saveNote() async {
    final text = noteController.text.trim();

    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe una nota de evolución antes de guardar.'),
        ),
      );
      return;
    }

    final currentUser = Supabase.instance.client.auth.currentUser;

    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se encontró sesión activa.'),
        ),
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      await Supabase.instance.client.from('clinical_notes').insert({
        'patient_id': widget.patientId,
        'doctor_id': currentUser.id,
        'note_text': text,
      });

      noteController.clear();

      await loadNotes();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nota clínica guardada correctamente.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar nota clínica: $error'),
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

  Future<void> updateNote({
    required dynamic note,
    required String newText,
  }) async {
    final text = newText.trim();

    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La nota no puede quedar vacía.'),
        ),
      );
      return;
    }

    if (!canEditNote(note)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Esta nota ya no puede editarse porque no fue creada hoy.',
          ),
        ),
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      await Supabase.instance.client.from('clinical_notes').update({
        'note_text': text,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', note['id']);

      await loadNotes();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nota clínica actualizada correctamente.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al actualizar nota clínica: $error'),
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

  Future<void> confirmSaveNote() async {
    if (isSaving) return;

    final text = noteController.text.trim();

    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe una nota de evolución antes de guardar.'),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Guardar nota de evolución'),
          content: const Text(
            'La fecha y hora de creación se guardarán automáticamente y no podrán modificarse desde la app. El texto de la nota podrá editarse durante el mismo día.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Guardar nota'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await saveNote();
    }
  }

  Future<void> openEditNote(dynamic note) async {
    if (!canEditNote(note)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Esta nota ya no puede editarse porque no fue creada hoy.',
          ),
        ),
      );
      return;
    }

    final editController = TextEditingController(
      text: note['note_text']?.toString() ?? '',
    );

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        Future<void> closeWithText() async {
          Navigator.pop(
            bottomSheetContext,
            editController.text.trim(),
          );
        }

        return Shortcuts(
          shortcuts: const {
            SingleActivator(
              LogicalKeyboardKey.enter,
              control: true,
            ): _SaveEditNoteIntent(),
            SingleActivator(
              LogicalKeyboardKey.numpadEnter,
              control: true,
            ): _SaveEditNoteIntent(),
            SingleActivator(
              LogicalKeyboardKey.enter,
              meta: true,
            ): _SaveEditNoteIntent(),
            SingleActivator(
              LogicalKeyboardKey.numpadEnter,
              meta: true,
            ): _SaveEditNoteIntent(),
          },
          child: Actions(
            actions: {
              _SaveEditNoteIntent: CallbackAction<_SaveEditNoteIntent>(
                onInvoke: (_) {
                  closeWithText();
                  return null;
                },
              ),
            },
            child: Container(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 18,
                bottom:
                    MediaQuery.of(bottomSheetContext).viewInsets.bottom + 24,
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
                    Container(
                      width: 48,
                      height: 5,
                      margin: const EdgeInsets.only(
                        left: 130,
                        right: 130,
                        bottom: 20,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.softBlue,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: AppTheme.softBlue,
                          child: Icon(
                            Icons.edit_note_outlined,
                            color: AppTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Editar nota de evolución',
                                style: TextStyle(
                                  color: AppTheme.textDark,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Creada: ${readableDateTime(note['created_at'])}',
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
                    const SizedBox(height: 18),
                    const _LegalInfoCard(
                      text:
                          'La fecha y hora de creación permanecen bloqueadas. Solo se editará el contenido de la nota durante el mismo día.',
                    ),
                    const SizedBox(height: 14),
                    _NoteTextBox(
                      controller: editController,
                      label: 'Contenido de la nota',
                      hint: 'Actualiza el contenido de la nota...',
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Atajo: Ctrl+Enter o Cmd+Enter para guardar cambios.',
                      style: TextStyle(
                        color: AppTheme.lightText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 54,
                      child: FilledButton.icon(
                        onPressed: closeWithText,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Guardar cambios'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    editController.dispose();

    if (result == null) return;

    await updateNote(
      note: note,
      newText: result,
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final automaticDateTime = readableDateTime(now.toIso8601String());

    return Shortcuts(
      shortcuts: const {
        SingleActivator(
          LogicalKeyboardKey.enter,
          control: true,
        ): _SaveNoteIntent(),
        SingleActivator(
          LogicalKeyboardKey.numpadEnter,
          control: true,
        ): _SaveNoteIntent(),
        SingleActivator(
          LogicalKeyboardKey.enter,
          meta: true,
        ): _SaveNoteIntent(),
        SingleActivator(
          LogicalKeyboardKey.numpadEnter,
          meta: true,
        ): _SaveNoteIntent(),
      },
      child: Actions(
        actions: {
          _SaveNoteIntent: CallbackAction<_SaveNoteIntent>(
            onInvoke: (_) {
              confirmSaveNote();
              return null;
            },
          ),
        },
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
                            child: RefreshIndicator(
                              onRefresh: loadNotes,
                              child: ListView(
                                padding:
                                    const EdgeInsets.fromLTRB(24, 12, 24, 24),
                                children: [
                                  _HeroCard(
                                    patientName: widget.patientName,
                                  ),
                                  const SizedBox(height: 22),
                                  const _SectionTitle(
                                    title: 'Nueva nota de evolución',
                                    subtitle:
                                        'La fecha y hora se generan automáticamente al guardar. La nota podrá editarse durante el mismo día.',
                                    icon: Icons.edit_note_outlined,
                                  ),
                                  const SizedBox(height: 14),
                                  _LockedDateCard(
                                    dateTime: automaticDateTime,
                                  ),
                                  const SizedBox(height: 14),
                                  _NoteTextBox(
                                    controller: noteController,
                                    label: 'Nota clínica',
                                    hint:
                                        'Escribe aquí la evolución, hallazgos, impresión clínica, conducta o indicaciones relevantes...',
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'Atajo: Ctrl+Enter o Cmd+Enter para guardar nota. Enter normal conserva saltos de línea.',
                                    style: TextStyle(
                                      color: AppTheme.lightText,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  SizedBox(
                                    height: 54,
                                    child: FilledButton.icon(
                                      onPressed:
                                          isSaving ? null : confirmSaveNote,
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
                                        isSaving
                                            ? 'Guardando...'
                                            : 'Guardar nota',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 32),
                                  const _SectionTitle(
                                    title: 'Notas previas',
                                    subtitle:
                                        'Listado cronológico de notas guardadas en el expediente.',
                                    icon: Icons.list_alt_outlined,
                                  ),
                                  const SizedBox(height: 14),
                                  if (notes.isEmpty)
                                    const _EmptyStateCard()
                                  else
                                    ...notes.map((note) {
                                      return _ClinicalNoteCard(
                                        createdAt: readableDateTime(
                                            note['created_at']),
                                        updatedAt: readableDateTime(
                                            note['updated_at']),
                                        noteText:
                                            note['note_text']?.toString() ?? '',
                                        canEdit: canEditNote(note),
                                        onEdit: () => openEditNote(note),
                                      );
                                    }),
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
      ),
    );
  }
}

class _SaveNoteIntent extends Intent {
  const _SaveNoteIntent();
}

class _SaveEditNoteIntent extends Intent {
  const _SaveEditNoteIntent();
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
                  'Notas de evolución',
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

class _HeroCard extends StatelessWidget {
  final String patientName;

  const _HeroCard({
    required this.patientName,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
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
      child: Row(
        children: [
          const CircleAvatar(
            radius: 30,
            backgroundColor: Colors.white24,
            child: Icon(
              Icons.history_edu_outlined,
              color: Colors.white,
              size: 34,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Historial clínico',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  patientName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Notas con fecha de creación bloqueada y edición permitida durante el mismo día.',
                  style: TextStyle(
                    color: Colors.white70,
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

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;

  const _SectionTitle({
    required this.title,
    required this.subtitle,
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
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.textDark,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LockedDateCard extends StatelessWidget {
  final String dateTime;

  const _LockedDateCard({
    required this.dateTime,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.softBlue,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.primary.withOpacity(0.18),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.lock_clock_outlined,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fecha y hora automática',
                  style: TextStyle(
                    color: AppTheme.primaryDark,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  dateTime,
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
            Icons.lock_outline,
            color: AppTheme.textMuted,
            size: 20,
          ),
        ],
      ),
    );
  }
}

class _NoteTextBox extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;

  const _NoteTextBox({
    required this.controller,
    required this.label,
    required this.hint,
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
        minLines: 8,
        maxLines: 16,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          alignLabelWithHint: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 16,
          ),
        ),
      ),
    );
  }
}

class _LegalInfoCard extends StatelessWidget {
  final String text;

  const _LegalInfoCard({
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.softBlue,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.primary.withOpacity(0.18),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline,
            color: AppTheme.primary,
          ),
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

class _ClinicalNoteCard extends StatelessWidget {
  final String createdAt;
  final String updatedAt;
  final String noteText;
  final bool canEdit;
  final VoidCallback onEdit;

  const _ClinicalNoteCard({
    required this.createdAt,
    required this.updatedAt,
    required this.noteText,
    required this.canEdit,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final hasUpdate = updatedAt.trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.90),
          width: 1.0,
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
                backgroundColor: AppTheme.softBlue,
                child: Icon(
                  Icons.event_note_outlined,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      createdAt,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    if (hasUpdate) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Editada: $updatedAt',
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (canEdit)
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SelectableText(
            noteText,
            style: const TextStyle(
              color: AppTheme.textDark,
              fontSize: 14,
              height: 1.45,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (!canEdit) ...[
            const SizedBox(height: 12),
            const _LockedNoteBadge(),
          ],
        ],
      ),
    );
  }
}

class _LockedNoteBadge extends StatelessWidget {
  const _LockedNoteBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lock_outline,
            color: AppTheme.textMuted,
            size: 15,
          ),
          SizedBox(width: 5),
          Text(
            'Nota cerrada para edición',
            style: TextStyle(
              color: AppTheme.textMuted,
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
              Icons.history_edu_outlined,
              color: AppTheme.primary,
            ),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Text(
              'Aún no hay notas clínicas registradas.',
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
