import 'package:flutter/material.dart';

/// Everything here reads from tokens, and the constructs below are the ones
/// that previously produced false positives: zero insets, shrink boxes,
/// structural 0/1 literals, and design words inside comments and strings.
class Compliant extends StatelessWidget {
  const Compliant({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      SizedBox.shrink(),
      SizedBox(height: 0),
      Padding(padding: EdgeInsets.zero),
      Text('mentions Colors.red and Color(0x11) harmlessly'),
    ],
  );
}
