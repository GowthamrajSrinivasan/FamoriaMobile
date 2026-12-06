import 'package:flutter/material.dart';

/// Renders an emoji reaction at the requested size.
class ReactionBadge extends StatelessWidget {
  final String reaction;
  final double size;

  const ReactionBadge({
    super.key,
    required this.reaction,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      reaction,
      style: TextStyle(
        fontSize: size * 0.85,
        height: 1.1,
      ),
    );
  }
}
