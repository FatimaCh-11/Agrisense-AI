import 'package:flutter/material.dart';

/// Shared photographic background. Screens render directly over the image;
/// individual cards provide the white surfaces used for readable content.
class LeafSightAppBackdrop extends StatelessWidget {
  const LeafSightAppBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          const ExcludeSemantics(
            child: Image(
              image: AssetImage('assets/backgrounds/leafsight_fields.jpg'),
              fit: BoxFit.cover,
            ),
          ),
          Positioned.fill(
            child: child,
          ),
        ],
      );
}
