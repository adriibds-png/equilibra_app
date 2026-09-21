import 'package:flutter/material.dart';

class EquilibraLogo extends StatelessWidget {
  final double width;
  final BoxFit fit;

  const EquilibraLogo({
    super.key,
    this.width = 260,
    this.fit = BoxFit.contain,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/equilibra_logo.png',
      width: width,
      fit: fit,
      filterQuality: FilterQuality.high,
      errorBuilder: (context, error, stackTrace) {
        return const Text(
          'Equilibra',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w900,
            color: Color(0xFF1F4F6F),
            height: 1,
            letterSpacing: -0.6,
          ),
        );
      },
    );
  }
}
