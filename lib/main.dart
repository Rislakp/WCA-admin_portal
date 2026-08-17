/// ─────────────────────────────────────────────────────────────────
/// Admin Frontend — White Coat Academy
/// ─────────────────────────────────────────────────────────────────
/// Standalone entry point for the Admin Portal.
/// Bootstraps the existing [WhiteCoatAdminPortal] widget.
///
/// Run command:
///   flutter run -d chrome -t lib/main.dart --web-port 3000
///
/// URL: http://localhost:3000
/// ─────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:homeopathy/admin/admin_app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Hive for session/token persistence
  await Hive.initFlutter();

  runApp(
    ScreenUtilInit(
      designSize: const Size(1440, 900),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) => const WhiteCoatAdminPortal(),
    ),
  );
}
