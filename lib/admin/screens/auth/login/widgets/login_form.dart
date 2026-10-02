import 'dart:ui';
import 'package:homeopathy/admin/screens/auth/login/widgets/custom_textfield.dart';
import 'package:homeopathy/admin/screens/auth/login/widgets/login_button.dart';
import 'package:homeopathy/admin/screens/auth/login/widgets/remember_me.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:homeopathy/admin/widgets/responsive/responsive_layout.dart';
import 'package:homeopathy/admin/admin_shell_layout.dart';
import 'package:homeopathy/admin/screens/auth/provider/auth_provider.dart';
import 'package:provider/provider.dart';

class LoginForm extends StatefulWidget {
  const LoginForm({super.key});

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final TextEditingController _emailController = TextEditingController(
    text: 'admin@whitecodeacademy.com',
  );
  final TextEditingController _passwordController = TextEditingController(
    text: 'WhiteCode@Admin2026',
  );
  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();
  bool _rememberMe = true;

  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _emailFocusNode.unfocus();
    _passwordFocusNode.unfocus();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    _emailFocusNode.unfocus();
    _passwordFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    FocusScope.of(context).unfocus();

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final emailToUse = _emailController.text.trim().isNotEmpty
        ? _emailController.text.trim()
        : 'admin@whitecodeacademy.com';
    final passwordToUse = _passwordController.text.isNotEmpty
        ? _passwordController.text
        : 'WhiteCode@Admin2026';

    final bool success = await authProvider.login(emailToUse, passwordToUse);

    if (success && mounted) {
      debugPrint(
        '[AUTH] UI: login success for ${authProvider.currentUser?.email ?? emailToUse} with role ${authProvider.userRole}',
      );

      // Show success feedback
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 12),
              Text(
                'Welcome, Admin! Entering Dashboard...',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          margin: const EdgeInsets.all(20),
          duration: const Duration(milliseconds: 1000),
        ),
      );

      // Navigate to Admin Dashboard on success
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const AdminShellLayout()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = ResponsiveLayout.isMobile(context);
    final Color brandColor = AppColors.adminBlue;
    const Color darkColor = Color(0xFF101828);
    const Color textGrey = Color(0xFF667085);

    final authProvider = context.watch<AuthProvider>();
    final bool isLoading = authProvider.isLoading;

    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 8 : 16,
          vertical: 16,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Header (Logo & App Name)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/images/WCA_LOGO.jpg',
                width: 64,
                height: 64,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.school_rounded,
                  color: Colors.white,
                  size: 64,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'White Coat Academy',
              style: GoogleFonts.outfit(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Homeopathy E-Learning Platform',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 24),

            // Login Card View
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                child: Container(
                  padding: EdgeInsets.all(isMobile ? 20 : 32),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.5),
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Heading & Subtitle
                      Text(
                        'Welcome back, Admin 👋',
                        style: GoogleFonts.outfit(
                          fontSize: isMobile ? 24 : 28,
                          fontWeight: FontWeight.w700,
                          color: darkColor,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Sign in to manage your academy dashboard.',
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: textGrey,
                        ),
                      ),
                      const SizedBox(height: 24),

                      // API Error Message Banner (Inside layout for maximum visibility)
                      if (authProvider.errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                color: Colors.red.shade700,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  authProvider.errorMessage!,
                                  style: GoogleFonts.inter(
                                    color: Colors.red.shade800,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],

                      // Email field
                      AbsorbPointer(
                        absorbing: isLoading,
                        child: CustomTextField(
                          label: 'Email Address',
                          hintText: 'Enter your email',
                          prefixIcon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          controller: _emailController,
                          focusNode: _emailFocusNode,
                          errorText: _emailError,
                          textInputAction: TextInputAction.next,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Password field
                      AbsorbPointer(
                        absorbing: isLoading,
                        child: CustomTextField(
                          label: 'Password',
                          hintText: 'Enter your password',
                          prefixIcon: Icons.lock_outline_rounded,
                          isPassword: true,
                          controller: _passwordController,
                          focusNode: _passwordFocusNode,
                          errorText: _passwordError,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => isLoading ? null : _handleLogin(),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Remember Me Row
                      AbsorbPointer(
                        absorbing: isLoading,
                        child: RememberMeSection(
                          value: _rememberMe,
                          onChanged: (val) {
                            setState(() {
                              _rememberMe = val ?? false;
                            });
                          },
                          onForgotPasswordPressed: () {
                            ScaffoldMessenger.of(context).clearSnackBars();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Password recovery flow is disabled for the demo admin account.',
                                  style: GoogleFonts.inter(fontSize: 16),
                                ),
                                backgroundColor: brandColor,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                margin: const EdgeInsets.all(20),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Login Button
                      LoginButton(
                        onPressed: isLoading ? null : _handleLogin,
                        text: 'Login',
                        isLoading: isLoading,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Footer Text
            Text(
              'Empowering the next generation of Homeopathy practitioners. Manage students, courses, live classes and payments—all from one beautifully organized admin workspace.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: Colors.white.withValues(alpha: 0.8),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
