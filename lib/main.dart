import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'services/theme_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeService.load();
  runApp(const ResumeReviewerApp());
}

/// Palette that adapts to light / dark mode.
/// (Getters, not consts — so every screen recolors when the mode flips.)
class AppColors {
  static bool dark = false;

  static Color get ink =>
      dark ? const Color(0xFFE8ECF2) : const Color(0xFF1A2332);
  static Color get inkSoft =>
      dark ? const Color(0xFF9AA5B5) : const Color(0xFF3D4A5C);
  static Color get paper =>
      dark ? const Color(0xFF141922) : const Color(0xFFF7F6F2);
  static Color get card =>
      dark ? const Color(0xFF1E2633) : const Color(0xFFFFFFFF);
  static Color get signal => const Color(0xFFE8A33D);
  static Color get good =>
      dark ? const Color(0xFF5CA97F) : const Color(0xFF3D7A5C);
  static Color get bad =>
      dark ? const Color(0xFFD97862) : const Color(0xFFB4533A);

  /// Track color for progress bars.
  static Color get track =>
      dark ? const Color(0xFF2A3342) : const Color(0xFFEAE7DF);

  /// Text/icon color that sits on top of `ink` (buttons, user bubbles).
  static Color get onInk =>
      dark ? const Color(0xFF10151D) : Colors.white;
}

class ResumeReviewerApp extends StatelessWidget {
  const ResumeReviewerApp({super.key});

  ThemeData _theme(bool dark) {
    AppColors.dark = dark;
    final base = ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        brightness: dark ? Brightness.dark : Brightness.light,
        seedColor: const Color(0xFF1A2332),
        primary: AppColors.ink,
        secondary: AppColors.signal,
        surface: AppColors.paper,
      ),
      scaffoldBackgroundColor: AppColors.paper,
    );
    return base.copyWith(
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.paper,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: false,
      ),
      drawerTheme: DrawerThemeData(backgroundColor: AppColors.paper),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.ink,
          foregroundColor: AppColors.onInk,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
          textStyle:
              const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.card,
        hintStyle: TextStyle(color: AppColors.inkSoft),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeService.isDark,
      builder: (context, dark, _) {
        return MaterialApp(
          title: 'Resume Reviewer',
          debugShowCheckedModeBanner: false,
          theme: _theme(dark),
          home: const _Gate(),
        );
      },
    );
  }
}

class _Gate extends StatefulWidget {
  const _Gate();

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  bool? _signedIn;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      await AuthService.configure();
      final signedIn = await AuthService.isSignedIn();
      if (mounted) setState(() => _signedIn = signedIn);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'Setup error: $_error\n\nDid you paste the backend values '
              'into lib/app_config.dart?',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    if (_signedIn == null) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    return _signedIn! ? const HomeScreen() : const LoginScreen();
  }
}
