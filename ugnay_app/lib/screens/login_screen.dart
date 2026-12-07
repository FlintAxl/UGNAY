import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api_client.dart';
import '../push_notifications.dart';
import '../storage.dart';
import 'face_capture_screen.dart';
import 'home_screen.dart';
import 'pmes_login_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  // Errors where the user can simply retake the photo.
  static const _retryableFaceCodes = {
    'FACE_MISMATCH',
    'NO_FACE',
    'MULTIPLE_FACES',
    'FACE_TOO_SMALL',
    'LOW_QUALITY',
    'INVALID_IMAGE',
  };

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _showMessage(String title, String message) {
    return showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<bool> _askRetry(String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Face verification failed'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    String faceToken;
    try {
      faceToken = await login(_email.text.trim().toLowerCase(), _password.text);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      switch (e.code) {
        case 'ACCOUNT_PENDING':
          await _showMessage(
            'Pending review',
            'Your account is still waiting for admin approval. Please try again later.',
          );
        case 'ACCOUNT_REJECTED':
          final reason = (e.reason != null && e.reason!.isNotEmpty)
              ? e.reason!
              : 'No reason given.';
          await _showMessage(
            'Registration rejected',
            'Your registration was rejected.\n\nReason: $reason',
          );
        case 'ACCOUNT_SUSPENDED':
          await _showMessage(
            'Account suspended',
            'Your account has been suspended. Contact an administrator.',
          );
        default:
          await _showMessage('Login failed', e.message);
      }
      return;
    }

    if (!mounted) return;
    setState(() => _loading = false);
    await _verifyFaceLoop(faceToken);
  }

  /// Opens the camera, verifies, and lets the user retry while the
  /// face_token is still valid (5 minutes).
  Future<void> _verifyFaceLoop(String faceToken) async {
    while (true) {
      if (!mounted) return;
      final bytes = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(
          builder: (_) => const FaceCaptureScreen(title: 'Verify your face'),
        ),
      );
      if (bytes == null || !mounted) return; // user went back

      setState(() => _loading = true);
      try {
        final session = await verifyFace(faceToken: faceToken, image: bytes);
        await TokenStorage.save(session);
        unawaited(PushNotificationService.syncDeviceToken());
        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => screenForRole(
              session.role,
              session.fullName,
              membershipType: session.membershipType,
            ),
          ),
          (route) => false,
        );
        return;
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() => _loading = false);
        if (_retryableFaceCodes.contains(e.code)) {
          if (!await _askRetry(e.message)) return;
          if (!mounted) return;
          continue;
        }
        if (e.code == 'TOKEN_EXPIRED') {
          await _showMessage(
            'Session expired',
            'Too much time passed. Please log in again.',
          );
        } else {
          await _showMessage('Login failed', e.message);
        }
        return;
      } finally {
        if (mounted) setState(() => _loading = false);
      }
    }
  }

  InputDecoration _authInputDecoration({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: const Color(0xFF7A8CA7)),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFF8FAFD),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFDFE7F2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFDFE7F2)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD92D20)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD92D20), width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF123B75);
    const blue = Color(0xFF2563EB);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEAF3FF), Color(0xFFF8FBFF), Color(0xFFDDEAFF)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0xFFE3ECFA)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1A4C78B8),
                        blurRadius: 28,
                        offset: Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF4F8FF),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: const Icon(
                            Icons.account_balance_rounded,
                            size: 38,
                            color: blue,
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Ugnay',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: navy,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Cooperative management',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF6B7F9B),
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 30),
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: _authInputDecoration(
                            label: 'Email',
                            icon: Icons.mail_outline_rounded,
                          ),
                          validator: (v) => (v == null || !v.contains('@'))
                              ? 'Enter your email'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _password,
                          obscureText: _obscure,
                          decoration: _authInputDecoration(
                            label: 'Password',
                            icon: Icons.lock_outline_rounded,
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: const Color(0xFF7A8CA7),
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                          validator: (v) => (v == null || v.isEmpty)
                              ? 'Enter your password'
                              : null,
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 52,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: blue,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 0,
                            ),
                            onPressed: _loading ? null : _submit,
                            child: _loading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Log in',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: _loading
                              ? null
                              : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const RegisterScreen(),
                                  ),
                                ),
                          style: TextButton.styleFrom(foregroundColor: blue),
                          child: const Text(
                            'Create account',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        TextButton(
                          onPressed: _loading
                              ? null
                              : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => PmesLoginScreen(
                                      initialEmail: _email.text
                                          .trim()
                                          .toLowerCase(),
                                    ),
                                  ),
                                ),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF64748B),
                          ),
                          child: const Text('Apply for PMES'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
