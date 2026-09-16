import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'provider/faculty_provider.dart';
import 'faculty_body.dart';

class FacultyScreen extends StatelessWidget {
  const FacultyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => FacultyProvider(),
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: const SafeArea(
          child: FacultyBody(),
        ),
      ),
    );
  }
}
