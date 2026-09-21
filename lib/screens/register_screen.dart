import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import 'home_screen.dart';

class RegisterScreen extends StatefulWidget {
  final String role;

  const RegisterScreen({
    super.key,
    required this.role,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final fullNameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final phoneController = TextEditingController();

  final professionalLicenseController = TextEditingController();
  final specialtyController = TextEditingController();
  final clinicNameController = TextEditingController();
  final professionalContactController = TextEditingController();

  final fullNameFocusNode = FocusNode();
  final emailFocusNode = FocusNode();
  final phoneFocusNode = FocusNode();
  final passwordFocusNode = FocusNode();
  final confirmPasswordFocusNode = FocusNode();
  final specialtyFocusNode = FocusNode();
  final professionalLicenseFocusNode = FocusNode();
  final clinicNameFocusNode = FocusNode();
  final professionalContactFocusNode = FocusNode();

  bool isLoading = false;
  bool isLoadingDoctors = false;
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;

  DateTime? birthDate;

  List<dynamic> doctors = [];
  String? selectedDoctorId;

  bool get isDoctor => widget.role == 'Médico';
  bool get isPatient => widget.role == 'Paciente';

  @override
  void initState() {
    super.initState();

    if (isPatient) {
      loadDoctors();
    }
  }

  @override
  void dispose() {
    fullNameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    phoneController.dispose();
    professionalLicenseController.dispose();
    specialtyController.dispose();
    clinicNameController.dispose();
    professionalContactController.dispose();

    fullNameFocusNode.dispose();
    emailFocusNode.dispose();
    phoneFocusNode.dispose();
    passwordFocusNode.dispose();
    confirmPasswordFocusNode.dispose();
    specialtyFocusNode.dispose();
    professionalLicenseFocusNode.dispose();
    clinicNameFocusNode.dispose();
    professionalContactFocusNode.dispose();

    super.dispose();
  }

  Future<void> loadDoctors() async {
    setState(() {
      isLoadingDoctors = true;
    });

    try {
      final response = await Supabase.instance.client
          .from('user_profiles')
          .select('id, full_name, specialty')
          .eq('role', 'Médico')
          .order('full_name', ascending: true);

      if (!mounted) return;

      setState(() {
        doctors = response;
        isLoadingDoctors = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        doctors = [];
        isLoadingDoctors = false;
      });

      showMessage(
        'No se pudo cargar la lista de médicos. Revisa tu conexión e intenta nuevamente.',
      );
    }
  }

  String readableDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();

    return '$day/$month/$year';
  }

  String dateForDb(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();

    return '$year-$month-$day';
  }

  Future<void> pickBirthDate() async {
    final now = DateTime.now();

    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 30, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
    );

    if (picked == null) return;

    setState(() {
      birthDate = picked;
    });
  }

  dynamic selectedDoctor() {
    if (selectedDoctorId == null) return null;

    for (final doctor in doctors) {
      if (doctor['id']?.toString() == selectedDoctorId) {
        return doctor;
      }
    }

    return null;
  }

  bool isValidEmail(String email) {
    final emailRegex = RegExp(
      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
    );

    return emailRegex.hasMatch(email);
  }

  String readableRegisterError(Object error) {
    final message = error.toString().toLowerCase();

    if (message.contains('user already registered') ||
        message.contains('already registered') ||
        message.contains('already exists') ||
        message.contains('duplicate key') ||
        message.contains('email') && message.contains('exists')) {
      return 'Este correo ya está registrado. Intenta iniciar sesión o usa otro correo.';
    }

    if (message.contains('password should be at least') ||
        message.contains('password') && message.contains('characters') ||
        message.contains('weak password')) {
      return 'La contraseña es demasiado débil. Usa al menos 6 caracteres.';
    }

    if (message.contains('invalid email')) {
      return 'El correo electrónico no tiene un formato válido.';
    }

    if (message.contains('signup is disabled') ||
        message.contains('signups not allowed')) {
      return 'El registro está desactivado temporalmente.';
    }

    if (message.contains('rate limit') ||
        message.contains('too many requests')) {
      return 'Se hicieron demasiados intentos. Espera unos minutos e intenta nuevamente.';
    }

    if (message.contains('network') ||
        message.contains('socket') ||
        message.contains('connection')) {
      return 'No se pudo conectar con el servidor. Revisa tu internet e intenta de nuevo.';
    }

    if (message.contains('row-level security') || message.contains('rls')) {
      return 'La cuenta se creó, pero hubo un problema de permisos al guardar el perfil.';
    }

    if (message.contains('violates') || message.contains('constraint')) {
      return 'No se pudo guardar el perfil porque algún dato no cumple con la estructura requerida.';
    }

    return 'No se pudo crear la cuenta. Revisa los datos e intenta nuevamente.';
  }

  bool validateForm() {
    final fullName = fullNameController.text.trim();
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text.trim();
    final confirmPassword = confirmPasswordController.text.trim();

    if (fullName.isEmpty) {
      showMessage('Escribe el nombre completo.');
      return false;
    }

    if (fullName.length < 3) {
      showMessage('El nombre debe tener al menos 3 caracteres.');
      return false;
    }

    if (email.isEmpty) {
      showMessage('Escribe el correo electrónico.');
      return false;
    }

    if (!isValidEmail(email)) {
      showMessage('Escribe un correo electrónico válido.');
      return false;
    }

    if (password.isEmpty) {
      showMessage('Escribe una contraseña.');
      return false;
    }

    if (password.length < 6) {
      showMessage('La contraseña debe tener al menos 6 caracteres.');
      return false;
    }

    if (password != confirmPassword) {
      showMessage('Las contraseñas no coinciden.');
      return false;
    }

    if (isPatient && birthDate == null) {
      showMessage('Selecciona la fecha de nacimiento.');
      return false;
    }

    if (isPatient && doctors.isEmpty) {
      showMessage(
        'No hay médicos disponibles para seleccionar. Intenta nuevamente más tarde.',
      );
      return false;
    }

    if (isPatient && selectedDoctorId == null) {
      showMessage('Selecciona tu médico tratante.');
      return false;
    }

    if (isDoctor && specialtyController.text.trim().isEmpty) {
      showMessage('Escribe la especialidad.');
      return false;
    }

    return true;
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  Future<void> createAccount() async {
    if (!validateForm()) return;

    setState(() {
      isLoading = true;
    });

    try {
      final email = emailController.text.trim().toLowerCase();
      final password = passwordController.text.trim();
      final fullName = fullNameController.text.trim();

      final doctor = selectedDoctor();

      final Map<String, dynamic> userMetadata = {
        'full_name': fullName,
        'role': widget.role,
        'phone': phoneController.text.trim(),
      };

      if (isPatient) {
        userMetadata.addAll({
          'birth_date': birthDate == null ? '' : dateForDb(birthDate!),
          'doctor_id': doctor?['id']?.toString() ?? '',
          'doctor_name': doctor?['full_name']?.toString() ?? '',
        });
      }

      if (isDoctor) {
        userMetadata.addAll({
          'specialty': specialtyController.text.trim(),
          'professional_license': professionalLicenseController.text.trim(),
          'clinic_name': clinicNameController.text.trim(),
          'professional_contact': professionalContactController.text.trim(),
        });
      }

      await Supabase.instance.client.auth.signOut();

      final authResponse = await Supabase.instance.client.auth.signUp(
        email: email,
        password: password,
        data: userMetadata,
      );

      final user = authResponse.user;

      if (user == null) {
        throw Exception('No se pudo crear la cuenta.');
      }

      if (!mounted) return;

      final currentSession = Supabase.instance.client.auth.currentSession;

      if (currentSession == null) {
        showDialog(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              title: const Text('Cuenta creada'),
              content: const Text(
                'La cuenta fue creada correctamente. Si la confirmación por correo está activada, revisa tu email antes de iniciar sesión.',
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    Navigator.pop(context);
                  },
                  child: const Text('Entendido'),
                ),
              ],
            );
          },
        );
        return;
      }

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => HomeScreen(role: widget.role),
        ),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;

      showMessage(readableRegisterError(error));
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Widget buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    FocusNode? focusNode,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    Widget? suffixIcon,
    int maxLines = 1,
    TextInputAction textInputAction = TextInputAction.next,
    ValueChanged<String>? onSubmitted,
  }) {
    return _SoftInputShell(
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: keyboardType,
        obscureText: obscureText,
        maxLines: maxLines,
        textInputAction: textInputAction,
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
        ),
      ),
    );
  }

  Widget buildPatientFields() {
    return Column(
      children: [
        _DatePickerCard(
          birthDate: birthDate,
          readableDate: readableDate,
          onTap: pickBirthDate,
        ),
        const SizedBox(height: 14),
        _DoctorDropdownCard(
          isLoadingDoctors: isLoadingDoctors,
          doctors: doctors,
          selectedDoctorId: selectedDoctorId,
          onChanged: (value) {
            setState(() {
              selectedDoctorId = value;
            });
          },
        ),
      ],
    );
  }

  Widget buildDoctorFields() {
    return Column(
      children: [
        buildTextField(
          controller: specialtyController,
          focusNode: specialtyFocusNode,
          label: 'Especialidad *',
          icon: Icons.medical_services_outlined,
          onSubmitted: (_) {
            professionalLicenseFocusNode.requestFocus();
          },
        ),
        const SizedBox(height: 14),
        buildTextField(
          controller: professionalLicenseController,
          focusNode: professionalLicenseFocusNode,
          label: 'Cédula profesional',
          icon: Icons.badge_outlined,
          onSubmitted: (_) {
            clinicNameFocusNode.requestFocus();
          },
        ),
        const SizedBox(height: 14),
        buildTextField(
          controller: clinicNameController,
          focusNode: clinicNameFocusNode,
          label: 'Institución / clínica',
          icon: Icons.local_hospital_outlined,
          onSubmitted: (_) {
            professionalContactFocusNode.requestFocus();
          },
        ),
        const SizedBox(height: 14),
        buildTextField(
          controller: professionalContactController,
          focusNode: professionalContactFocusNode,
          label: 'Contacto profesional',
          icon: Icons.phone_outlined,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) {
            if (!isLoading) {
              createAccount();
            }
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = isDoctor ? 'Crear cuenta médica' : 'Crear cuenta de paciente';

    final icon =
        isDoctor ? Icons.medical_services_outlined : Icons.person_outline;

    final subtitle = isDoctor
        ? 'Configura tu perfil clínico'
        : 'Vincula tu cuenta con tu médico tratante';

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          const _SoftBackground(),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Material(
                          color: Colors.white.withOpacity(0.75),
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.pop(context),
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
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.fromLTRB(26, 30, 26, 24),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.90),
                          borderRadius: BorderRadius.circular(36),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.85),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primaryDark.withOpacity(0.10),
                              blurRadius: 30,
                              offset: const Offset(0, 18),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 82,
                              height: 82,
                              decoration: BoxDecoration(
                                gradient: AppTheme.mainGradient,
                                borderRadius: BorderRadius.circular(28),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.primary.withOpacity(0.20),
                                    blurRadius: 20,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: Icon(
                                icon,
                                color: Colors.white,
                                size: 40,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppTheme.textDark,
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              subtitle,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 26),
                            buildTextField(
                              controller: fullNameController,
                              focusNode: fullNameFocusNode,
                              label: 'Nombre completo',
                              icon: Icons.person_outline,
                              onSubmitted: (_) {
                                emailFocusNode.requestFocus();
                              },
                            ),
                            const SizedBox(height: 14),
                            buildTextField(
                              controller: emailController,
                              focusNode: emailFocusNode,
                              label: 'Correo electrónico',
                              icon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                              onSubmitted: (_) {
                                phoneFocusNode.requestFocus();
                              },
                            ),
                            const SizedBox(height: 14),
                            buildTextField(
                              controller: phoneController,
                              focusNode: phoneFocusNode,
                              label: 'Teléfono',
                              icon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              onSubmitted: (_) {
                                passwordFocusNode.requestFocus();
                              },
                            ),
                            const SizedBox(height: 14),
                            buildTextField(
                              controller: passwordController,
                              focusNode: passwordFocusNode,
                              label: 'Contraseña',
                              icon: Icons.lock_outline,
                              obscureText: obscurePassword,
                              suffixIcon: IconButton(
                                tooltip: obscurePassword
                                    ? 'Mostrar contraseña'
                                    : 'Ocultar contraseña',
                                icon: Icon(
                                  obscurePassword
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                ),
                                onPressed: () {
                                  setState(() {
                                    obscurePassword = !obscurePassword;
                                  });
                                },
                              ),
                              onSubmitted: (_) {
                                confirmPasswordFocusNode.requestFocus();
                              },
                            ),
                            const SizedBox(height: 14),
                            buildTextField(
                              controller: confirmPasswordController,
                              focusNode: confirmPasswordFocusNode,
                              label: 'Confirmar contraseña',
                              icon: Icons.lock_reset_outlined,
                              obscureText: obscureConfirmPassword,
                              textInputAction: isDoctor
                                  ? TextInputAction.next
                                  : TextInputAction.done,
                              suffixIcon: IconButton(
                                tooltip: obscureConfirmPassword
                                    ? 'Mostrar contraseña'
                                    : 'Ocultar contraseña',
                                icon: Icon(
                                  obscureConfirmPassword
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                ),
                                onPressed: () {
                                  setState(() {
                                    obscureConfirmPassword =
                                        !obscureConfirmPassword;
                                  });
                                },
                              ),
                              onSubmitted: (_) {
                                if (isDoctor) {
                                  specialtyFocusNode.requestFocus();
                                } else if (!isLoading) {
                                  createAccount();
                                }
                              },
                            ),
                            const SizedBox(height: 20),
                            if (isPatient) buildPatientFields(),
                            if (isDoctor) buildDoctorFields(),
                            const SizedBox(height: 24),
                            SizedBox(
                              height: 54,
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: isLoading ? null : createAccount,
                                child: Text(
                                  isLoading
                                      ? 'Creando cuenta...'
                                      : 'Crear cuenta',
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Los campos marcados como obligatorios deberán completarse para crear la cuenta.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.lightText,
                                fontSize: 12,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
            top: -110,
            left: -80,
            size: 240,
            color: Color(0x332F6F8F),
          ),
          _BackgroundCircle(
            top: 110,
            right: -90,
            size: 210,
            color: Color(0x305FA8A3),
          ),
          _BackgroundCircle(
            bottom: -95,
            left: 30,
            size: 230,
            color: Color(0x24F2A65A),
          ),
          _BackgroundCircle(
            bottom: 120,
            right: 38,
            size: 82,
            color: Color(0x224CAF88),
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

class _SoftInputShell extends StatelessWidget {
  final Widget child;

  const _SoftInputShell({
    required this.child,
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
      child: child,
    );
  }
}

class _DatePickerCard extends StatelessWidget {
  final DateTime? birthDate;
  final String Function(DateTime date) readableDate;
  final VoidCallback onTap;

  const _DatePickerCard({
    required this.birthDate,
    required this.readableDate,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasDate = birthDate != null;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.background.withOpacity(0.72),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: hasDate
                  ? AppTheme.primary.withOpacity(0.28)
                  : AppTheme.softBlue.withOpacity(0.95),
              width: 1.1,
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.cake_outlined,
                color: AppTheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  hasDate
                      ? 'Fecha de nacimiento: ${readableDate(birthDate!)}'
                      : 'Fecha de nacimiento',
                  style: TextStyle(
                    color: hasDate ? AppTheme.textDark : AppTheme.textMuted,
                    fontSize: 15,
                    fontWeight: hasDate ? FontWeight.w700 : FontWeight.w500,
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
    );
  }
}

class _DoctorDropdownCard extends StatelessWidget {
  final bool isLoadingDoctors;
  final List<dynamic> doctors;
  final String? selectedDoctorId;
  final ValueChanged<String?> onChanged;

  const _DoctorDropdownCard({
    required this.isLoadingDoctors,
    required this.doctors,
    required this.selectedDoctorId,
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
                  final specialty =
                      doctor['specialty']?.toString().trim() ?? '';

                  return DropdownMenuItem<String>(
                    value: doctor['id'].toString(),
                    child: Text(
                      specialty.isEmpty
                          ? doctor['full_name']?.toString() ?? 'Médico'
                          : '${doctor['full_name']} · $specialty',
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
