import 'package:flutter/material.dart';

import 'screens/clients_screen.dart';

void main() => runApp(const SmartLawyerApp());

class SmartLawyerApp extends StatelessWidget {
  const SmartLawyerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Lawyer',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1F2A44),
        useMaterial3: true,
      ),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const ClientsScreen(),
    );
  }
}
