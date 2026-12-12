import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class PrivacyNoticeButton extends StatelessWidget {
  const PrivacyNoticeButton({super.key});

  static final Uri _noticeUrl = Uri.https(
    'vtecmludbnaaiwhzdssg.supabase.co',
    '/functions/v1/privacy-policy',
  );

  Future<void> _openNotice(BuildContext context) async {
    try {
      if (await launchUrl(_noticeUrl, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // A missing or unavailable browser is handled below.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No se pudo abrir el aviso de privacidad. Intenta de nuevo.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => _openNotice(context),
      child: const Text('Aviso de privacidad'),
    );
  }
}
