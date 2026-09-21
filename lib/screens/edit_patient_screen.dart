import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class EditPatientScreen extends StatefulWidget {
  final String patientId;
  final String currentName;
  final String currentEmail;
  final String currentDiagnosis;

  const EditPatientScreen({
    super.key,
    required this.patientId,
    required this.currentName,
    required this.currentEmail,
    required this.currentDiagnosis,
  });

  @override
  State<EditPatientScreen> createState() => _EditPatientScreenState();
}

class _EditPatientScreenState extends State<EditPatientScreen> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController customDiagnosisController =
      TextEditingController();

  final FocusNode nameFocusNode = FocusNode();
  final FocusNode customDiagnosisFocusNode = FocusNode();

  bool isSaving = false;
  bool isLoadingDoctors = true;
  bool isLoadingDiagnoses = true;

  List<Map<String, dynamic>> doctors = [];
  List<Map<String, dynamic>> diagnosisCatalog = [];

  String? selectedDoctorId;
  String? selectedDiagnosisName;
  bool useCustomDiagnosis = false;

  static const List<String> diagnosisCategoryOrder = [
    'VPPB',
    'Vestibulopatías periféricas',
    'Migraña / funcional',
    'Central',
    'Equilibrio',
    'Otros',
    'Mis diagnósticos',
  ];

  @override
  void initState() {
    super.initState();

    nameController.text = widget.currentName;

    final currentDiagnosis =
        widget.currentDiagnosis == 'Sin diagnóstico registrado'
            ? ''
            : widget.currentDiagnosis.trim();

    if (currentDiagnosis.isNotEmpty) {
      customDiagnosisController.text = currentDiagnosis;
    }

    loadDoctors();
    loadDiagnoses();
  }

  @override
  void dispose() {
    nameController.dispose();
    customDiagnosisController.dispose();
    nameFocusNode.dispose();
    customDiagnosisFocusNode.dispose();
    super.dispose();
  }

  Future<void> loadDoctors() async {
    try {
      final patientProfile = await Supabase.instance.client
          .from('user_profiles')
          .select('doctor_id')
          .eq('id', widget.patientId)
          .maybeSingle();

      final response = await Supabase.instance.client
          .from('user_profiles')
          .select()
          .eq('role', 'Médico')
          .order('full_name');

      final loadedDoctors = List<Map<String, dynamic>>.from(response);

      final currentDoctorId = patientProfile?['doctor_id']?.toString();

      String? initialDoctorId;

      if (currentDoctorId != null && currentDoctorId.trim().isNotEmpty) {
        final exists = loadedDoctors.any(
          (doctor) => doctor['id']?.toString() == currentDoctorId,
        );

        if (exists) {
          initialDoctorId = currentDoctorId;
        }
      }

      initialDoctorId ??= loadedDoctors.isNotEmpty
          ? loadedDoctors.first['id']?.toString()
          : null;

      if (!mounted) return;

      setState(() {
        doctors = loadedDoctors;
        selectedDoctorId = initialDoctorId;
        isLoadingDoctors = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        doctors = [];
        selectedDoctorId = null;
        isLoadingDoctors = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar médicos: $error'),
        ),
      );
    }
  }

  Future<void> loadDiagnoses() async {
    try {
      final response = await Supabase.instance.client
          .from('diagnosis_catalog')
          .select()
          .eq('is_active', true)
          .order('name');

      final loadedDiagnoses = List<Map<String, dynamic>>.from(response);

      final currentDiagnosis =
          widget.currentDiagnosis == 'Sin diagnóstico registrado'
              ? ''
              : widget.currentDiagnosis.trim();

      String? initialDiagnosis;
      bool initialUseCustom = false;

      if (currentDiagnosis.isNotEmpty) {
        for (final diagnosis in loadedDiagnoses) {
          final name = diagnosis['name']?.toString().trim() ?? '';

          if (name.toLowerCase() == currentDiagnosis.toLowerCase()) {
            initialDiagnosis = name;
            break;
          }
        }

        if (initialDiagnosis == null) {
          initialUseCustom = true;
        }
      }

      if (!mounted) return;

      setState(() {
        diagnosisCatalog = loadedDiagnoses;
        selectedDiagnosisName = initialDiagnosis;
        useCustomDiagnosis = initialUseCustom;
        isLoadingDiagnoses = false;

        if (initialDiagnosis != null) {
          customDiagnosisController.clear();
        }
      });
    } catch (error) {
      if (!mounted) return;

      final currentDiagnosis =
          widget.currentDiagnosis == 'Sin diagnóstico registrado'
              ? ''
              : widget.currentDiagnosis.trim();

      setState(() {
        diagnosisCatalog = [];
        selectedDiagnosisName = null;
        useCustomDiagnosis = currentDiagnosis.isNotEmpty;
        isLoadingDiagnoses = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar diagnósticos: $error'),
        ),
      );
    }
  }

  String categoryForDiagnosis(Map<String, dynamic> diagnosis) {
    final isGlobal = diagnosis['is_global'] == true;

    if (!isGlobal) {
      return 'Mis diagnósticos';
    }

    final category = diagnosis['category']?.toString().trim() ?? '';

    return category.isEmpty ? 'Otros' : category;
  }

  List<Map<String, dynamic>> diagnosesForSearch(String query) {
    final normalizedQuery = query.trim().toLowerCase();

    final filtered = diagnosisCatalog.where((diagnosis) {
      if (normalizedQuery.isEmpty) return true;

      final name = diagnosis['name']?.toString().toLowerCase() ?? '';
      final category = categoryForDiagnosis(diagnosis).toLowerCase();

      return name.contains(normalizedQuery) ||
          category.contains(normalizedQuery);
    }).toList();

    filtered.sort((a, b) {
      final categoryA = categoryForDiagnosis(a);
      final categoryB = categoryForDiagnosis(b);

      final indexA = diagnosisCategoryOrder.indexOf(categoryA);
      final indexB = diagnosisCategoryOrder.indexOf(categoryB);

      final safeIndexA = indexA == -1 ? diagnosisCategoryOrder.length : indexA;
      final safeIndexB = indexB == -1 ? diagnosisCategoryOrder.length : indexB;

      final categoryComparison = safeIndexA.compareTo(safeIndexB);

      if (categoryComparison != 0) return categoryComparison;

      final nameA = a['name']?.toString() ?? '';
      final nameB = b['name']?.toString() ?? '';

      return nameA.toLowerCase().compareTo(nameB.toLowerCase());
    });

    return filtered;
  }

  Future<void> openDiagnosisPicker() async {
    if (isLoadingDiagnoses) return;

    final searchController = TextEditingController();
    String query = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filteredDiagnoses = diagnosesForSearch(query);

            final Map<String, List<Map<String, dynamic>>> grouped = {};

            for (final diagnosis in filteredDiagnoses) {
              final category = categoryForDiagnosis(diagnosis);
              grouped.putIfAbsent(category, () => []);
              grouped[category]!.add(diagnosis);
            }

            final orderedCategories = <String>[
              ...diagnosisCategoryOrder.where(grouped.containsKey),
              ...grouped.keys.where(
                (category) => !diagnosisCategoryOrder.contains(category),
              ),
            ];

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.86,
              minChildSize: 0.55,
              maxChildSize: 0.95,
              builder: (context, scrollController) {
                return Container(
                  decoration: const BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(30),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      children: [
                        const SizedBox(height: 12),
                        Container(
                          width: 46,
                          height: 5,
                          decoration: BoxDecoration(
                            color: AppTheme.softBlue,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 22),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Seleccionar diagnóstico',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.textDark,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: TextField(
                            controller: searchController,
                            autofocus: true,
                            onChanged: (value) {
                              setModalState(() {
                                query = value;
                              });
                            },
                            decoration: InputDecoration(
                              hintText: 'Buscar diagnóstico...',
                              prefixIcon: const Icon(
                                Icons.search,
                                color: AppTheme.primary,
                              ),
                              suffixIcon: query.isEmpty
                                  ? null
                                  : IconButton(
                                      onPressed: () {
                                        searchController.clear();

                                        setModalState(() {
                                          query = '';
                                        });
                                      },
                                      icon: const Icon(Icons.close),
                                    ),
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide(
                                  color: AppTheme.softBlue.withOpacity(0.95),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: const BorderSide(
                                  color: AppTheme.primary,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: ListView(
                            controller: scrollController,
                            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                            children: [
                              if (filteredDiagnoses.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 18,
                                  ),
                                  child: Text(
                                    'No se encontraron diagnósticos con esa búsqueda.',
                                    style: TextStyle(
                                      color: AppTheme.textMuted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              for (final category in orderedCategories) ...[
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(8, 16, 8, 8),
                                  child: Text(
                                    category,
                                    style: const TextStyle(
                                      color: AppTheme.primary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                                ...grouped[category]!.map((diagnosis) {
                                  final name =
                                      diagnosis['name']?.toString().trim() ??
                                          '';

                                  final isSelected = !useCustomDiagnosis &&
                                      selectedDiagnosisName == name;

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: isSelected
                                            ? AppTheme.primary
                                            : AppTheme.softBlue
                                                .withOpacity(0.95),
                                      ),
                                    ),
                                    child: ListTile(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      leading: Icon(
                                        isSelected
                                            ? Icons.check_circle
                                            : Icons
                                                .medical_information_outlined,
                                        color: isSelected
                                            ? AppTheme.primary
                                            : AppTheme.textMuted,
                                      ),
                                      title: Text(
                                        name,
                                        style: TextStyle(
                                          color: AppTheme.textDark,
                                          fontWeight: isSelected
                                              ? FontWeight.w900
                                              : FontWeight.w700,
                                        ),
                                      ),
                                      onTap: () {
                                        setState(() {
                                          selectedDiagnosisName = name;
                                          useCustomDiagnosis = false;
                                          customDiagnosisController.clear();
                                        });

                                        Navigator.pop(bottomSheetContext);
                                      },
                                    ),
                                  );
                                }),
                              ],
                              const SizedBox(height: 12),
                              Container(
                                decoration: BoxDecoration(
                                  color: AppTheme.softBlue.withOpacity(0.7),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: AppTheme.primary.withOpacity(0.28),
                                  ),
                                ),
                                child: ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  leading: const Icon(
                                    Icons.add_circle_outline,
                                    color: AppTheme.primary,
                                  ),
                                  title: const Text(
                                    'Otro / agregar diagnóstico',
                                    style: TextStyle(
                                      color: AppTheme.primaryDark,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  subtitle: const Text(
                                    'Escribe un diagnóstico personalizado.',
                                    style: TextStyle(
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                  onTap: () {
                                    final searchedText =
                                        searchController.text.trim();

                                    setState(() {
                                      selectedDiagnosisName = null;
                                      useCustomDiagnosis = true;

                                      if (searchedText.isNotEmpty) {
                                        customDiagnosisController.text =
                                            searchedText;
                                      } else if (customDiagnosisController.text
                                          .trim()
                                          .isEmpty) {
                                        customDiagnosisController.clear();
                                      }
                                    });

                                    Navigator.pop(bottomSheetContext);

                                    Future.delayed(
                                      const Duration(milliseconds: 250),
                                      () {
                                        if (mounted) {
                                          customDiagnosisFocusNode
                                              .requestFocus();
                                        }
                                      },
                                    );
                                  },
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
      },
    );

    searchController.dispose();
  }

  String get finalDiagnosis {
    if (useCustomDiagnosis) {
      return customDiagnosisController.text.trim();
    }

    return selectedDiagnosisName?.trim() ?? '';
  }

  bool validateForm() {
    final name = nameController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe el nombre completo del paciente.'),
        ),
      );
      return false;
    }

    if (name.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El nombre debe tener al menos 3 caracteres.'),
        ),
      );
      return false;
    }

    if (useCustomDiagnosis && customDiagnosisController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe el diagnóstico personalizado.'),
        ),
      );
      return false;
    }

    if (doctors.isNotEmpty && selectedDoctorId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona el médico tratante.'),
        ),
      );
      return false;
    }

    return true;
  }

  Future<void> saveCustomDiagnosisIfNeeded(String diagnosis) async {
    if (!useCustomDiagnosis || diagnosis.isEmpty) return;

    final alreadyInVisibleCatalog = diagnosisCatalog.any((item) {
      final name = item['name']?.toString().trim() ?? '';

      return name.toLowerCase() == diagnosis.toLowerCase();
    });

    if (alreadyInVisibleCatalog) return;

    final currentUser = Supabase.instance.client.auth.currentUser;
    if (currentUser == null) return;

    final existing = await Supabase.instance.client
        .from('diagnosis_catalog')
        .select('id')
        .eq('created_by', currentUser.id)
        .eq('is_global', false)
        .ilike('name', diagnosis)
        .limit(1);

    if (existing.isNotEmpty) return;

    await Supabase.instance.client.from('diagnosis_catalog').insert({
      'name': diagnosis,
      'category': 'Personalizado',
      'is_global': false,
      'created_by': currentUser.id,
      'is_active': true,
    });
  }

  Future<void> savePatient() async {
    if (isSaving) return;
    if (!validateForm()) return;

    setState(() {
      isSaving = true;
    });

    try {
      final diagnosis = finalDiagnosis;

      await saveCustomDiagnosisIfNeeded(diagnosis);

      Map<String, dynamic> selectedDoctor = {};

      for (final doctor in doctors) {
        if (doctor['id']?.toString() == selectedDoctorId) {
          selectedDoctor = doctor;
          break;
        }
      }

      await Supabase.instance.client.from('user_profiles').update({
        'full_name': nameController.text.trim(),
        'diagnosis': diagnosis,
        'doctor_id': selectedDoctorId,
        'doctor_name':
            selectedDoctor['full_name'] ?? selectedDoctor['email'] ?? '',
      }).eq('id', widget.patientId);

      if (!mounted) return;

      Navigator.pop(context, true);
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

  String doctorDisplayName(Map<String, dynamic> doctor) {
    final name = doctor['full_name']?.toString().trim() ?? '';
    final email = doctor['email']?.toString().trim() ?? '';
    final specialty = doctor['specialty']?.toString().trim() ?? '';

    final baseName = name.isNotEmpty
        ? name
        : email.isNotEmpty
            ? email
            : 'Médico sin nombre';

    if (specialty.isEmpty) return baseName;

    return '$baseName · $specialty';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          const _SoftBackground(),
          SafeArea(
            child: Column(
              children: [
                _TopBar(
                  onBack: () => Navigator.pop(context),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.92),
                          borderRadius: BorderRadius.circular(32),
                          boxShadow: [
                            AppTheme.cardShadow,
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 76,
                              height: 76,
                              decoration: BoxDecoration(
                                gradient: AppTheme.mainGradient,
                                borderRadius: BorderRadius.circular(26),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.primary.withOpacity(0.18),
                                    blurRadius: 18,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.person_outline,
                                color: Colors.white,
                                size: 38,
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'Editar paciente',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.textDark,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Actualiza los datos clínicos básicos del expediente.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                color: AppTheme.textMuted,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 26),
                            _FieldCard(
                              label: 'Nombre completo',
                              controller: nameController,
                              focusNode: nameFocusNode,
                              icon: Icons.person_outline,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) {
                                FocusScope.of(context).unfocus();
                              },
                            ),
                            const SizedBox(height: 16),
                            _DiagnosisPickerCard(
                              isLoading: isLoadingDiagnoses,
                              diagnosis: finalDiagnosis,
                              isCustom: useCustomDiagnosis,
                              onTap: openDiagnosisPicker,
                            ),
                            if (useCustomDiagnosis) ...[
                              const SizedBox(height: 12),
                              _FieldCard(
                                label: 'Otro diagnóstico',
                                controller: customDiagnosisController,
                                focusNode: customDiagnosisFocusNode,
                                icon: Icons.edit_note_outlined,
                                hint: 'Escribe el diagnóstico',
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) {
                                  FocusScope.of(context).unfocus();
                                },
                              ),
                            ],
                            const SizedBox(height: 16),
                            _DoctorDropdownCard(
                              isLoadingDoctors: isLoadingDoctors,
                              doctors: doctors,
                              selectedDoctorId: selectedDoctorId,
                              doctorDisplayName: doctorDisplayName,
                              onChanged: (value) {
                                setState(() {
                                  selectedDoctorId = value;
                                });
                              },
                            ),
                            const SizedBox(height: 16),
                            _EmailInfoCard(
                              email: widget.currentEmail,
                            ),
                            const SizedBox(height: 28),
                            SizedBox(
                              height: 54,
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: isSaving ? null : savePatient,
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
                                  isSaving ? 'Guardando...' : 'Guardar cambios',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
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

  const _TopBar({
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
        ],
      ),
    );
  }
}

class _FieldCard extends StatelessWidget {
  final String label;
  final String? hint;
  final IconData icon;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  const _FieldCard({
    required this.label,
    required this.controller,
    required this.icon,
    this.hint,
    this.focusNode,
    this.textInputAction,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.background.withOpacity(0.72),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.95),
          width: 1.1,
        ),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        textInputAction: textInputAction,
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          prefixIcon: Icon(
            icon,
            color: AppTheme.primary,
          ),
          labelText: label,
          hintText: hint,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
        ),
      ),
    );
  }
}

class _DiagnosisPickerCard extends StatelessWidget {
  final bool isLoading;
  final String diagnosis;
  final bool isCustom;
  final VoidCallback onTap;

  const _DiagnosisPickerCard({
    required this.isLoading,
    required this.diagnosis,
    required this.isCustom,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: isLoading ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 17,
          ),
          decoration: BoxDecoration(
            color: AppTheme.background.withOpacity(0.72),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppTheme.softBlue.withOpacity(0.95),
              width: 1.1,
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.medical_information_outlined,
                color: AppTheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: isLoading
                    ? const Text(
                        'Cargando diagnósticos...',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Diagnóstico',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            diagnosis.isEmpty
                                ? 'Seleccionar diagnóstico'
                                : diagnosis,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: diagnosis.isEmpty
                                  ? AppTheme.textMuted
                                  : AppTheme.textDark,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (isCustom && diagnosis.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            const Text(
                              'Diagnóstico personalizado',
                              style: TextStyle(
                                color: AppTheme.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
              const SizedBox(width: 10),
              if (isLoading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppTheme.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DoctorDropdownCard extends StatelessWidget {
  final bool isLoadingDoctors;
  final List<Map<String, dynamic>> doctors;
  final String? selectedDoctorId;
  final String Function(Map<String, dynamic> doctor) doctorDisplayName;
  final ValueChanged<String?> onChanged;

  const _DoctorDropdownCard({
    required this.isLoadingDoctors,
    required this.doctors,
    required this.selectedDoctorId,
    required this.doctorDisplayName,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
      ),
      decoration: BoxDecoration(
        color: AppTheme.background.withOpacity(0.72),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.95),
          width: 1.1,
        ),
      ),
      child: isLoadingDoctors
          ? const Padding(
              padding: EdgeInsets.all(18),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Cargando médicos...',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          : DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: selectedDoctorId,
                isExpanded: true,
                hint: const Text('Médico tratante'),
                items: doctors.map((doctor) {
                  final doctorId = doctor['id']?.toString() ?? '';

                  return DropdownMenuItem<String>(
                    value: doctorId,
                    child: Text(
                      doctorDisplayName(doctor),
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: onChanged,
              ),
            ),
    );
  }
}

class _EmailInfoCard extends StatelessWidget {
  final String email;

  const _EmailInfoCard({
    required this.email,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.softBlue,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.email_outlined,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              email,
              style: const TextStyle(
                color: AppTheme.primaryDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
