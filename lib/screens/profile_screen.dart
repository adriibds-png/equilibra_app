import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import 'privacy_notice_button.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool isLoading = true;
  bool isSaving = false;
  bool isUploadingPhoto = false;
  bool isDeletingAccount = false;

  Map<String, dynamic>? profile;

  String avatarPath = '';
  String avatarSignedUrl = '';

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final birthDateController = TextEditingController();
  final specialtyController = TextEditingController();
  final diagnosisController = TextEditingController();

  final nameFocusNode = FocusNode();
  final phoneFocusNode = FocusNode();
  final birthDateFocusNode = FocusNode();
  final specialtyFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    birthDateController.dispose();
    specialtyController.dispose();
    diagnosisController.dispose();

    nameFocusNode.dispose();
    phoneFocusNode.dispose();
    birthDateFocusNode.dispose();
    specialtyFocusNode.dispose();

    super.dispose();
  }

  String get userRole {
    return profile?['role']?.toString() ?? '';
  }

  bool get isDoctor {
    final role = userRole.toLowerCase();

    return role == 'médico' || role == 'medico';
  }

  bool get isPatient {
    return userRole.toLowerCase() == 'paciente';
  }

  Future<void> loadProfile() async {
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
          .from('user_profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      if (!mounted) return;

      profile = response;

      nameController.text = response?['full_name']?.toString() ?? '';
      emailController.text = response?['email']?.toString() ?? user.email ?? '';

      phoneController.text = response?['phone']?.toString() ??
          response?['phone_number']?.toString() ??
          response?['telefono']?.toString() ??
          '';

      birthDateController.text = response?['birth_date']?.toString() ??
          response?['date_of_birth']?.toString() ??
          response?['fecha_nacimiento']?.toString() ??
          '';

      specialtyController.text = response?['specialty']?.toString() ?? '';
      diagnosisController.text = response?['diagnosis']?.toString() ?? '';

      avatarPath = response?['avatar_url']?.toString() ?? '';

      if (avatarPath.trim().isNotEmpty) {
        await loadAvatarSignedUrl(avatarPath);
      } else {
        avatarSignedUrl = '';
      }

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar perfil: $error'),
        ),
      );
    }
  }

  Future<void> loadAvatarSignedUrl(String path) async {
    try {
      final signedUrl = await Supabase.instance.client.storage
          .from('profile-photos')
          .createSignedUrl(path, 60 * 60);

      avatarSignedUrl = signedUrl;
    } catch (_) {
      avatarSignedUrl = '';
    }
  }

  Future<void> pickAndUploadPhoto() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) return;

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      final pickedFile = result.files.first;
      final Uint8List? bytes = pickedFile.bytes;

      if (bytes == null) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo leer la imagen seleccionada.'),
          ),
        );
        return;
      }

      setState(() {
        isUploadingPhoto = true;
      });

      final extension = pickedFile.extension?.toLowerCase() ?? 'jpg';

      final safeExtension = extension == 'png' || extension == 'webp'
          ? extension
          : extension == 'jpeg'
              ? 'jpg'
              : 'jpg';

      final filePath =
          '${user.id}/profile_${DateTime.now().millisecondsSinceEpoch}.$safeExtension';

      await Supabase.instance.client.storage
          .from('profile-photos')
          .uploadBinary(
            filePath,
            bytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: safeExtension == 'png'
                  ? 'image/png'
                  : safeExtension == 'webp'
                      ? 'image/webp'
                      : 'image/jpeg',
            ),
          );

      await Supabase.instance.client.from('user_profiles').update({
        'avatar_url': filePath,
      }).eq('id', user.id);

      avatarPath = filePath;
      await loadAvatarSignedUrl(filePath);
      await loadProfile();

      if (!mounted) return;

      setState(() {
        isUploadingPhoto = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Foto de perfil actualizada.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isUploadingPhoto = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al subir foto: $error'),
        ),
      );
    }
  }

  bool validateProfile() {
    final cleanName = nameController.text.trim();

    if (cleanName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El nombre no puede quedar vacío.'),
        ),
      );
      return false;
    }

    if (cleanName.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El nombre debe tener al menos 3 caracteres.'),
        ),
      );
      return false;
    }

    return true;
  }

  Future<void> saveProfile() async {
    if (isSaving) return;
    if (!validateProfile()) return;

    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) return;

    final cleanName = nameController.text.trim();
    final cleanPhone = phoneController.text.trim();
    final cleanBirthDate = birthDateController.text.trim();
    final cleanSpecialty = specialtyController.text.trim();

    setState(() {
      isSaving = true;
    });

    try {
      final updateData = <String, dynamic>{
        'full_name': cleanName,
        'phone': cleanPhone.isEmpty ? null : cleanPhone,
      };

      if (isPatient) {
        updateData['birth_date'] =
            cleanBirthDate.isEmpty ? null : cleanBirthDate;

        // El diagnóstico principal NO se actualiza desde el perfil del paciente.
        // Debe ser modificado por el médico/administrador desde el expediente.
      }

      if (isDoctor) {
        updateData['specialty'] =
            cleanSpecialty.isEmpty ? null : cleanSpecialty;
      }

      await Supabase.instance.client
          .from('user_profiles')
          .update(updateData)
          .eq('id', user.id);

      await loadProfile();

      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Perfil actualizado correctamente.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar perfil: $error'),
        ),
      );
    }
  }

  Future<void> signOut() async {
    await Supabase.instance.client.auth.signOut();

    if (!mounted) return;

    Navigator.popUntil(context, (route) => route.isFirst);
  }

  Future<void> deleteAccount() async {
    if (isDeletingAccount) return;

    final firstConfirmation = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Eliminar cuenta'),
          content: const Text(
            'Al continuar solicitarás la eliminación permanente de tu cuenta y perderás el acceso a Equilibra RV.\n\n'
            'Algunos registros clínicos pueden conservarse cuando exista una obligación legal, médica, de seguridad o de documentación aplicable.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB42318),
                foregroundColor: Colors.white,
              ),
              child: const Text('Continuar'),
            ),
          ],
        );
      },
    );

    if (firstConfirmation != true || !mounted) return;

    final secondConfirmation = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFB42318),
            size: 38,
          ),
          title: const Text('Confirmar eliminación'),
          content: const Text(
            'Esta acción no se puede deshacer. ¿Quieres eliminar tu cuenta de Equilibra RV?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('No, conservar cuenta'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB42318),
                foregroundColor: Colors.white,
              ),
              child: const Text('Sí, eliminar mi cuenta'),
            ),
          ],
        );
      },
    );

    if (secondConfirmation != true || !mounted) return;

    setState(() {
      isDeletingAccount = true;
    });

    try {
      await Supabase.instance.client.functions.invoke(
        'delete-account',
        body: const <String, dynamic>{
          'confirm': true,
        },
      );

      try {
        await Supabase.instance.client.auth.signOut();
      } catch (_) {
        // La cuenta ya pudo haber sido eliminada en el servidor.
        // Si el cierre de sesión remoto falla, AuthGate se actualizará
        // cuando la sesión deje de ser válida.
      }

      if (!mounted) return;

      Navigator.popUntil(context, (route) => route.isFirst);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tu cuenta fue eliminada correctamente.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo eliminar la cuenta. Intenta nuevamente o contacta a soporte.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isDeletingAccount = false;
        });
      }
    }
  }

  String displayRole() {
    if (userRole.trim().isEmpty) return 'Usuario';

    return userRole;
  }

  String displaySubtitle() {
    if (isDoctor) {
      final specialty = specialtyController.text.trim();

      return specialty.isEmpty ? 'Perfil médico' : specialty;
    }

    if (isPatient) {
      final doctorName = profile?['doctor_name']?.toString() ?? '';

      return doctorName.isEmpty
          ? 'Perfil de paciente'
          : 'Paciente de $doctorName';
    }

    return 'Perfil de usuario';
  }

  Widget buildAvatar({double radius = 42}) {
    if (avatarSignedUrl.trim().isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: Colors.white24,
        backgroundImage: NetworkImage(avatarSignedUrl),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: Colors.white24,
      child: Icon(
        Icons.person,
        color: Colors.white,
        size: radius,
      ),
    );
  }

  Widget buildHeader() {
    final name = nameController.text.trim().isEmpty
        ? 'Perfil'
        : nameController.text.trim();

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
          Stack(
            children: [
              buildAvatar(radius: 44),
              Positioned(
                right: 0,
                bottom: 0,
                child: InkWell(
                  onTap: isUploadingPhoto ? null : pickAndUploadPhoto,
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(99),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.14),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: isUploadingPhoto
                        ? const Padding(
                            padding: EdgeInsets.all(8),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTheme.primary,
                            ),
                          )
                        : const Icon(
                            Icons.camera_alt_outlined,
                            color: AppTheme.primary,
                            size: 19,
                          ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  displayRole(),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  displaySubtitle(),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(
                      color: Colors.white54,
                    ),
                  ),
                  onPressed: isUploadingPhoto ? null : pickAndUploadPhoto,
                  icon: const Icon(
                    Icons.add_a_photo_outlined,
                    size: 18,
                  ),
                  label: const Text('Cambiar foto'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildReadOnlyEmail() {
    return _InputCard(
      controller: emailController,
      label: 'Correo electrónico',
      icon: Icons.email_outlined,
      enabled: false,
    );
  }

  Widget buildDoctorFields() {
    return Column(
      children: [
        _InputCard(
          controller: specialtyController,
          focusNode: specialtyFocusNode,
          label: 'Especialidad',
          icon: Icons.medical_services_outlined,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) {
            saveProfile();
          },
        ),
      ],
    );
  }

  Widget buildPatientFields() {
    final diagnosis = diagnosisController.text.trim();

    return Column(
      children: [
        _InputCard(
          controller: birthDateController,
          focusNode: birthDateFocusNode,
          label: 'Fecha de nacimiento',
          icon: Icons.cake_outlined,
          hintText: 'AAAA-MM-DD',
          textInputAction: TextInputAction.done,
          onSubmitted: (_) {
            saveProfile();
          },
        ),
        const SizedBox(height: 14),
        _InfoBox(
          icon: Icons.medical_information_outlined,
          title: 'Diagnóstico principal',
          value: diagnosis.isEmpty ? 'Sin diagnóstico registrado' : diagnosis,
        ),
        const SizedBox(height: 14),
        _InfoBox(
          icon: Icons.badge_outlined,
          title: 'Médico tratante',
          value: profile?['doctor_name']?.toString() ?? 'Sin médico asignado',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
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
                : RefreshIndicator(
                    onRefresh: loadProfile,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                      children: [
                        const Text(
                          'Mi perfil',
                          style: TextStyle(
                            color: AppTheme.textDark,
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Actualiza tus datos principales y tu foto de perfil.',
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 22),
                        buildHeader(),
                        const SizedBox(height: 24),
                        const _SectionLabel(
                          text: 'Datos generales',
                          icon: Icons.person_outline,
                        ),
                        const SizedBox(height: 14),
                        _InputCard(
                          controller: nameController,
                          focusNode: nameFocusNode,
                          label: 'Nombre visible',
                          icon: Icons.person_outline,
                          textInputAction: TextInputAction.next,
                          onSubmitted: (_) {
                            phoneFocusNode.requestFocus();
                          },
                        ),
                        const SizedBox(height: 14),
                        buildReadOnlyEmail(),
                        const SizedBox(height: 14),
                        _InputCard(
                          controller: phoneController,
                          focusNode: phoneFocusNode,
                          label: 'Teléfono',
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                          textInputAction: isDoctor || isPatient
                              ? TextInputAction.next
                              : TextInputAction.done,
                          onSubmitted: (_) {
                            if (isDoctor) {
                              specialtyFocusNode.requestFocus();
                              return;
                            }

                            if (isPatient) {
                              birthDateFocusNode.requestFocus();
                              return;
                            }

                            saveProfile();
                          },
                        ),
                        if (isDoctor) ...[
                          const SizedBox(height: 24),
                          const _SectionLabel(
                            text: 'Datos profesionales',
                            icon: Icons.medical_services_outlined,
                          ),
                          const SizedBox(height: 14),
                          buildDoctorFields(),
                        ],
                        if (isPatient) ...[
                          const SizedBox(height: 24),
                          const _SectionLabel(
                            text: 'Datos clínicos básicos',
                            icon: Icons.medical_information_outlined,
                          ),
                          const SizedBox(height: 14),
                          buildPatientFields(),
                        ],
                        const SizedBox(height: 28),
                        SizedBox(
                          height: 56,
                          child: FilledButton.icon(
                            onPressed: isSaving ? null : saveProfile,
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
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed: signOut,
                            icon: const Icon(Icons.logout_outlined),
                            label: const Text('Cerrar sesión'),
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed: isDeletingAccount ? null : deleteAccount,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFB42318),
                              side: const BorderSide(
                                color: Color(0xFFB42318),
                              ),
                            ),
                            icon: isDeletingAccount
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFFB42318),
                                    ),
                                  )
                                : const Icon(Icons.delete_outline_rounded),
                            label: Text(
                              isDeletingAccount
                                  ? 'Eliminando cuenta...'
                                  : 'Eliminar mi cuenta',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const PrivacyNoticeButton(),
                        const SizedBox(height: 30),
                      ],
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

class _SectionLabel extends StatelessWidget {
  final String text;
  final IconData icon;

  const _SectionLabel({
    required this.text,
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
        const SizedBox(width: 12),
        Text(
          text,
          style: const TextStyle(
            color: AppTheme.textDark,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _InputCard extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool enabled;
  final int maxLines;
  final TextInputType? keyboardType;
  final String? hintText;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  const _InputCard({
    required this.controller,
    required this.label,
    required this.icon,
    this.enabled = true,
    this.maxLines = 1,
    this.keyboardType,
    this.hintText,
    this.focusNode,
    this.textInputAction,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: enabled
            ? Colors.white.withOpacity(0.94)
            : Colors.white.withOpacity(0.72),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.95),
          width: 1.1,
        ),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        enabled: enabled,
        maxLines: maxLines,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          prefixIcon: Icon(
            icon,
            color: enabled ? AppTheme.primary : AppTheme.textMuted,
          ),
          labelText: label,
          hintText: hintText,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
        ),
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _InfoBox({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.softBlue.withOpacity(0.95),
          width: 1.1,
        ),
      ),
      child: Row(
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
                    color: AppTheme.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value.trim().isEmpty ? 'Sin dato registrado' : value,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    height: 1.25,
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
