import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';

class PatientStudyFilesScreen extends StatefulWidget {
  final String patientId;
  final String patientName;

  const PatientStudyFilesScreen({
    super.key,
    required this.patientId,
    required this.patientName,
  });

  @override
  State<PatientStudyFilesScreen> createState() =>
      _PatientStudyFilesScreenState();
}

class _PatientStudyFilesScreenState extends State<PatientStudyFilesScreen> {
  bool isLoading = true;
  bool isUploading = false;
  bool isOpeningPdf = false;

  List<dynamic> files = [];

  final List<String> studyTypes = [
    'Audiometría',
    'Impedanciometría',
    'PEATC',
    'PAEE',
    'Posturografía computarizada',
    'VNG',
    'cVEMP',
    'oVEMP',
    'Electrococleografía',
    'Emisiones otoacústicas',
    'Otro',
  ];

  String selectedStudyType = 'Audiometría';
  DateTime selectedDate = DateTime.now();

  final notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    loadFiles();
  }

  Future<void> loadFiles() async {
    try {
      final response = await Supabase.instance.client
          .from('patient_study_files')
          .select()
          .eq('patient_id', widget.patientId)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        files = response;
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        files = [];
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar estudios: $error'),
        ),
      );
    }
  }

  String formatDateForDb(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();

    return '$year-$month-$day';
  }

  String readableDate(dynamic rawDate) {
    if (rawDate == null) return 'Sin fecha';

    final parsed = DateTime.tryParse(rawDate.toString());

    if (parsed == null) return rawDate.toString();

    final local = parsed.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();

    return '$day/$month/$year';
  }

  String safeTextForPath(String value) {
    return value
        .toLowerCase()
        .trim()
        .replaceAll(' ', '_')
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ñ', 'n')
        .replaceAll(RegExp(r'[^a-z0-9_\-]'), '');
  }

  String safeFileName(String value) {
    final cleaned = value
        .trim()
        .replaceAll(' ', '_')
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\-\.]'), '');

    if (cleaned.toLowerCase().endsWith('.pdf')) {
      return cleaned;
    }

    return '$cleaned.pdf';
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

  Future<void> uploadPdf() async {
    if (isUploading) return;

    final currentUser = Supabase.instance.client.auth.currentUser;

    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay sesión activa. Inicia sesión nuevamente.'),
        ),
      );
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      allowMultiple: false,
      withData: true,
    );

    if (result == null || result.files.isEmpty) return;

    final pickedFile = result.files.single;
    final Uint8List? fileBytes = pickedFile.bytes;

    if (fileBytes == null || fileBytes.isEmpty) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo leer el PDF seleccionado.'),
        ),
      );
      return;
    }

    setState(() {
      isUploading = true;
    });

    try {
      final originalName = safeFileName(pickedFile.name);
      final timestamp = DateTime.now().millisecondsSinceEpoch;

      final safeStudyType = safeTextForPath(selectedStudyType);

      final storagePath =
          '${widget.patientId}/$safeStudyType/$timestamp-$originalName';

      await Supabase.instance.client.storage
          .from('patient-study-files')
          .uploadBinary(
            storagePath,
            fileBytes,
            fileOptions: const FileOptions(
              contentType: 'application/pdf',
              upsert: false,
            ),
          );

      await Supabase.instance.client.from('patient_study_files').insert({
        'patient_id': widget.patientId,
        'doctor_id': currentUser.id,
        'study_type': selectedStudyType,
        'study_date': formatDateForDb(selectedDate),
        'file_name': originalName,
        'file_path': storagePath,
        'notes': notesController.text.trim(),
      });

      notesController.clear();

      await loadFiles();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PDF subido correctamente.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al subir PDF: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isUploading = false;
        });
      }
    }
  }

  Future<void> openPdf(dynamic file) async {
    if (isOpeningPdf) return;

    setState(() {
      isOpeningPdf = true;
    });

    try {
      final filePath = file['file_path']?.toString();

      if (filePath == null || filePath.trim().isEmpty) {
        throw Exception('El archivo no tiene una ruta válida.');
      }

      final signedUrl = await Supabase.instance.client.storage
          .from('patient-study-files')
          .createSignedUrl(
            filePath,
            300,
          );

      final uri = Uri.parse(signedUrl);

      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );

      if (!opened) {
        throw Exception('No se pudo abrir el PDF.');
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al abrir PDF: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isOpeningPdf = false;
        });
      }
    }
  }

  Future<void> deletePdf(dynamic file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Eliminar estudio'),
          content: const Text(
            '¿Seguro que deseas eliminar este PDF del expediente?',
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

    try {
      await Supabase.instance.client.storage
          .from('patient-study-files')
          .remove([
        file['file_path'],
      ]);

      await Supabase.instance.client
          .from('patient_study_files')
          .delete()
          .eq('id', file['id']);

      await loadFiles();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Estudio eliminado.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al eliminar PDF: $error'),
        ),
      );
    }
  }

  Widget buildUploadCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Nuevo estudio',
            style: TextStyle(
              color: AppTheme.textDark,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: AppTheme.background,
              borderRadius: BorderRadius.circular(18),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: selectedStudyType,
                isExpanded: true,
                items: studyTypes.map((type) {
                  return DropdownMenuItem(
                    value: type,
                    child: Text(type),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    selectedStudyType = value;
                  });
                },
              ),
            ),
          ),
          const SizedBox(height: 14),
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: pickDate,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_outlined,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Fecha del estudio: ${readableDate(selectedDate.toIso8601String())}',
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
          const SizedBox(height: 14),
          TextField(
            controller: notesController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Notas',
              filled: true,
              fillColor: AppTheme.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton.icon(
              onPressed: isUploading ? null : uploadPdf,
              icon: isUploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.upload_file),
              label: Text(
                isUploading ? 'Subiendo...' : 'Seleccionar y subir PDF',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildFileCard(dynamic file) {
    final fileName = file['file_name']?.toString() ?? '';
    final studyType = file['study_type']?.toString() ?? 'Estudio';
    final notes = file['notes']?.toString().trim() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 620;

          final content = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                backgroundColor: AppTheme.softBlue,
                child: Icon(
                  Icons.picture_as_pdf_outlined,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      studyType,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      fileName,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      readableDate(file['study_date']),
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (notes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        notes,
                        style: const TextStyle(
                          color: AppTheme.textDark,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );

          final actions = Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: isOpeningPdf ? null : () => openPdf(file),
                icon: isOpeningPdf
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.open_in_new),
                label: const Text('Abrir'),
              ),
              IconButton(
                tooltip: 'Eliminar',
                onPressed: () => deletePdf(file),
                icon: const Icon(Icons.delete_outline),
                color: Colors.red,
              ),
            ],
          );

          if (isWide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: content),
                const SizedBox(width: 12),
                actions,
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              content,
              const SizedBox(height: 14),
              actions,
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Estudios del paciente'),
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : RefreshIndicator(
              onRefresh: loadFiles,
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
                    'Sube PDFs de estudios audiológicos, vestibulares y complementarios.',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 15,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 24),
                  buildUploadCard(),
                  const SizedBox(height: 30),
                  const Text(
                    'Estudios guardados',
                    style: TextStyle(
                      color: AppTheme.textDark,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (files.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: const Text(
                        'Aún no hay estudios guardados.',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                        ),
                      ),
                    )
                  else
                    ...files.map(buildFileCard),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }
}
