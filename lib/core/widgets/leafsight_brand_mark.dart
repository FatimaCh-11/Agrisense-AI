import 'package:flutter/material.dart';

/// The single LeafSight mark used by the native splash, welcome flow and app UI.
class LeafSightBrandMark extends StatelessWidget {
  const LeafSightBrandMark({super.key, required this.size, this.onDark = false});

  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * .28);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .035),
      decoration: BoxDecoration(
        color: onDark ? const Color(0xFFE4F1E8) : Colors.transparent,
        borderRadius: radius,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          'assets/branding/agrisense_brand.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          semanticLabel: 'LeafSight leaf and field logo',
        ),
      ),
    );
  }
}
