import 'package:flutter/material.dart';

import '../main.dart';
import '../services/auth_service.dart';
import '../widgets/robot_avatar.dart';
import 'home_screen.dart';

enum _Mode { signIn, signUp, confirm }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  _Mode _mode = _Mode.signIn;
  bool _busy = false;
  String? _error;

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Returns null if valid; otherwise a message explaining what's wrong.
  String? _validate({required bool forSignUp}) {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@') || !_emailRe.hasMatch(email)) {
      return 'Please enter a valid email address (it must contain @, '
          'like name@example.com).';
    }
    final password = _password.text;
    if (password.isEmpty) return 'Please enter your password.';
    if (forSignUp) {
      if (_fullName.text.trim().isEmpty) {
        return 'Please enter your full name.';
      }
      final phone = _phone.text.trim();
      if (phone.isNotEmpty) {
        final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.length < 10 || digits.length > 15) {
          return 'Contact number looks off — enter 10 to 15 digits, '
              'or leave it empty (it\'s optional).';
        }
      }
      final missing = <String>[];
      if (password.length < 6) missing.add('at least 6 characters');
      if (!password.contains(RegExp(r'[A-Z]'))) {
        missing.add('one capital letter (A–Z)');
      }
      if (!password.contains(RegExp(r'[0-9]'))) {
        missing.add('one number (0–9)');
      }
      if (!password.contains(RegExp(r'[^A-Za-z0-9]'))) {
        missing.add('one symbol (e.g. ! @ #)');
      }
      if (missing.isNotEmpty) {
        return 'Your password must include: at least 6 characters, one '
            'capital letter (A–Z), one number (0–9), and one symbol '
            '(e.g. ! @ #).\nMissing: ${missing.join(', ')}.';
      }
    }
    return null;
  }

  String? _phoneE164() {
    final phone = _phone.text.trim();
    if (phone.isEmpty) return null;
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    // Assume US country code when 10 digits and no + given.
    if (phone.startsWith('+')) return '+$digits';
    if (digits.length == 10) return '+1$digits';
    return '+$digits';
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = _friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendly(Object e) {
    final s = e.toString();
    if (s.contains('UserNotFoundException')) return 'No account with that email.';
    if (s.contains('NotAuthorizedException')) return 'Wrong email or password.';
    if (s.contains('UsernameExistsException')) {
      return 'An account with that email already exists.';
    }
    if (s.contains('CodeMismatchException')) return 'That code is not correct.';
    if (s.contains('InvalidPasswordException') ||
        s.contains('InvalidParameterException')) {
      return 'Your password must include: at least 6 characters, one '
          'capital letter (A–Z), one number (0–9), and one symbol (e.g. ! @ #).';
    }
    return s.replaceAll(RegExp(r'\{.*\}'), '').trim();
  }

  void _goHome() {
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const HomeScreen()));
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (_mode != _Mode.confirm) {
      final problem = _validate(forSignUp: _mode == _Mode.signUp);
      if (problem != null) {
        setState(() => _error = problem);
        return;
      }
    }
    switch (_mode) {
      case _Mode.signIn:
        await _run(() async {
          final res = await AuthService.signIn(email, password);
          if (res.isSignedIn && mounted) _goHome();
        });
      case _Mode.signUp:
        await _run(() async {
          await AuthService.signUp(
            email,
            password,
            fullName: _fullName.text,
            phone: _phoneE164(),
          );
          if (mounted) setState(() => _mode = _Mode.confirm);
        });
      case _Mode.confirm:
        await _run(() async {
          await AuthService.confirmSignUp(email, _code.text.trim());
          final res = await AuthService.signIn(email, password);
          if (res.isSignedIn && mounted) _goHome();
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_mode) {
      _Mode.signIn => 'Welcome back',
      _Mode.signUp => 'Create your account',
      _Mode.confirm => 'Check your email',
    };
    final buttonLabel = switch (_mode) {
      _Mode.signIn => 'Sign in',
      _Mode.signUp => 'Sign up',
      _Mode.confirm => 'Verify and continue',
    };

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                      child: RobotAvatar(
                          size: 96, expression: RobotExpression.wave)),
                  const SizedBox(height: 16),
                  Text('Resume Reviewer',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.copyWith(color: AppColors.inkSoft)),
                  const SizedBox(height: 28),
                  if (_mode != _Mode.confirm) ...[
                    if (_mode == _Mode.signUp) ...[
                      TextField(
                        controller: _fullName,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                            hintText: 'Full name'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                            hintText: 'Contact number (optional)'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration:
                          const InputDecoration(hintText: 'Email'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      decoration:
                          const InputDecoration(hintText: 'Password'),
                    ),
                    if (_mode == _Mode.signUp) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Password: 6+ characters, one capital letter, '
                        'one number, one symbol.',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.inkSoft),
                      ),
                    ],
                  ] else ...[
                    Text(
                      'We sent a 6-digit code to ${_email.text.trim()}.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _code,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                          hintText: 'Verification code'),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _run(() =>
                              AuthService.resendCode(_email.text.trim())),
                      child: const Text('Resend code'),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(_error!,
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: AppColors.bad)),
                    ),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppColors.onInk))
                        : Text(buttonLabel),
                  ),
                  const SizedBox(height: 12),
                  if (_mode != _Mode.confirm)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _error = null;
                                _mode = _mode == _Mode.signIn
                                    ? _Mode.signUp
                                    : _Mode.signIn;
                              }),
                      child: Text(_mode == _Mode.signIn
                          ? "New here? Create an account"
                          : 'Already have an account? Sign in'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
