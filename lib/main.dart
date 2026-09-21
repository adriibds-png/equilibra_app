import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/home_screen.dart';
import 'screens/reset_password_screen.dart';
import 'screens/role_selection_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://vtecmludbnaaiwhzdssg.supabase.co',
    anonKey: 'sb_publishable_HMwe7QgCImJ2L6Y44NGKSg_FcyswITD',
  );

  runApp(const EquilibraApp());
}

class EquilibraApp extends StatelessWidget {
  const EquilibraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Equilibra',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const _GlobalKeyboardScroll(
        child: AuthGate(),
      ),
    );
  }
}

class _GlobalKeyboardScroll extends StatelessWidget {
  final Widget child;

  const _GlobalKeyboardScroll({
    required this.child,
  });

  bool focusIsTextInput() {
    final context = FocusManager.instance.primaryFocus?.context;

    if (context == null) return false;

    final widget = context.widget;

    if (widget is EditableText) return true;

    final editableText = context.findAncestorWidgetOfExactType<EditableText>();

    return editableText != null;
  }

  bool hasModifierPressed() {
    final keyboard = HardwareKeyboard.instance;

    return keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed;
  }

  double scrollDeltaForKey(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.arrowDown) return 72;
    if (key == LogicalKeyboardKey.arrowUp) return -72;
    if (key == LogicalKeyboardKey.pageDown) return 420;
    if (key == LogicalKeyboardKey.pageUp) return -420;

    return 0;
  }

  KeyEventResult handleKeyEvent(
    BuildContext context,
    FocusNode node,
    KeyEvent event,
  ) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    if (focusIsTextInput()) return KeyEventResult.ignored;
    if (hasModifierPressed()) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final delta = scrollDeltaForKey(key);

    if (delta == 0) return KeyEventResult.ignored;

    final primaryController = PrimaryScrollController.maybeOf(context);

    if (primaryController == null || !primaryController.hasClients) {
      return KeyEventResult.ignored;
    }

    final position = primaryController.position;

    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );

    primaryController.animateTo(
      target.toDouble(),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
    );

    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      canRequestFocus: true,
      onKeyEvent: (node, event) {
        return handleKeyEvent(context, node, event);
      },
      child: child,
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool isLoading = true;
  bool isPasswordRecovery = false;
  String? role;

  StreamSubscription<AuthState>? authSubscription;

  @override
  void initState() {
    super.initState();

    loadUserRole();

    authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen(
      (event) async {
        if (event.event == AuthChangeEvent.passwordRecovery) {
          if (!mounted) return;

          setState(() {
            isPasswordRecovery = true;
            isLoading = false;
          });

          return;
        }

        final session = event.session;

        if (session == null) {
          if (!mounted) return;

          setState(() {
            isPasswordRecovery = false;
            role = null;
            isLoading = false;
          });

          return;
        }

        await loadUserRole();
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!mounted) return;

        setState(() {
          isLoading = false;
        });
      },
    );
  }

  @override
  void dispose() {
    authSubscription?.cancel();
    super.dispose();
  }

  Future<void> loadUserRole() async {
    final session = Supabase.instance.client.auth.currentSession;

    if (session == null) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        role = null;
      });

      return;
    }

    try {
      final user = session.user;

      final profile = await Supabase.instance.client
          .from('user_profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      if (profile == null) {
        final metadata = user.userMetadata ?? {};

        final metadataRole =
            metadata['role']?.toString().trim().isNotEmpty == true
                ? metadata['role'].toString()
                : 'Paciente';

        final metadataName =
            metadata['full_name']?.toString().trim().isNotEmpty == true
                ? metadata['full_name'].toString()
                : user.email ?? 'Usuario';

        await Supabase.instance.client.from('user_profiles').insert({
          'id': user.id,
          'email': user.email,
          'full_name': metadataName,
          'role': metadataRole,
          'phone': metadata['phone']?.toString(),
          'birth_date':
              metadata['birth_date']?.toString().trim().isEmpty == true
                  ? null
                  : metadata['birth_date']?.toString(),
          'doctor_id': metadata['doctor_id']?.toString().trim().isEmpty == true
              ? null
              : metadata['doctor_id']?.toString(),
          'doctor_name': metadata['doctor_name']?.toString(),
          'specialty': metadata['specialty']?.toString(),
          'professional_license': metadata['professional_license']?.toString(),
          'clinic_name': metadata['clinic_name']?.toString(),
          'professional_contact': metadata['professional_contact']?.toString(),
          'has_patient_account': metadataRole == 'Paciente' ? true : null,
          'account_status': metadataRole == 'Paciente' ? 'active' : null,
        });

        role = metadataRole;
      } else {
        role = profile['role']?.toString() ?? 'Paciente';
      }
    } catch (_) {
      role = 'Paciente';
    }

    if (!mounted) return;

    setState(() {
      isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (isPasswordRecovery) {
      return const ResetPasswordScreen();
    }

    if (isLoading) {
      return const Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (role == null) {
      return RoleSelectionScreen();
    }

    return HomeScreen(role: role!);
  }
}
