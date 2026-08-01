import 'package:flutter/material.dart';

// A comment naming Colors.red and Color(0xFF000000) must not be flagged.
class Offender extends StatelessWidget {
  const Offender({super.key});

  @override
  Widget build(BuildContext context) {
    const label = 'a string with Colors.red and TextStyle( inside it';
    return Container(
      color: Colors.red,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const SizedBox(height: 24),
          const Text(label, style: TextStyle(fontSize: 12)),
          const ColoredBox(color: Color(0xFF123456)),
        ],
      ),
    );
  }
}

const slideIn = Duration(milliseconds: 300);
