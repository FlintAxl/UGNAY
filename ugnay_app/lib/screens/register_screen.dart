import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api_client.dart';
import '../id_ocr.dart';
import 'face_capture_screen.dart';
import 'pmes_application_screen.dart';
import 'pmes_login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _picker = ImagePicker();

  Uint8List? _idPhoto;
  Uint8List? _facePhoto;
  IdOcrResult? _ocrResult;
  bool _scanningId = false;
  String? _ocrBanner;
  bool _ocrBannerOk = false;
  bool _nameFromOcr = false;
  bool _addressFromOcr = false;
  bool _hasPendingOverwrite = false;
  bool _submitting = false;
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _address.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _pickIdPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _idPhoto = bytes;
      _scanningId = true;
      _ocrBanner = null;
      _hasPendingOverwrite = false;
    });

    IdOcrResult? ocr;
    try {
      ocr = await scanIdImageFile(file.path);
    } finally {
      if (mounted) {
        _applyOcrResult(ocr);
      }
    }
  }

  void _applyOcrResult(IdOcrResult? ocr) {
    final filled = <String>[];
    var pendingOverwrite = false;

    if (ocr != null) {
      final ocrName = ocr.fullName?.trim();
      if (ocrName != null && ocrName.isNotEmpty) {
        if (_name.text.trim().isEmpty || _nameFromOcr) {
          _name.text = ocrName;
          _nameFromOcr = true;
          filled.add('Full name');
        } else if (_name.text.trim() != ocrName) {
          pendingOverwrite = true;
        }
      }

      final ocrAddr = ocr.address?.trim();
      if (ocrAddr != null && ocrAddr.isNotEmpty) {
        if (_address.text.trim().isEmpty || _addressFromOcr) {
          _address.text = ocrAddr;
          _addressFromOcr = true;
          filled.add('Address');
        } else if (_address.text.trim() != ocrAddr) {
          pendingOverwrite = true;
        }
      }
    }

    String banner;
    var ok = false;
    if (ocr == null || !ocr.hasAnyText) {
      banner =
          'Could not read text clearly from this ID. Please fill in your details manually.';
    } else {
      final idPrefix = ocr.detectedIdType != null
          ? 'Detected: ${ocr.detectedIdType} — '
          : 'ID scanned — ';
      if (filled.isNotEmpty) {
        ok = true;
        banner =
            '$idPrefix${filled.join(' & ')} auto-filled. Please review before submitting.';
      } else if (pendingOverwrite) {
        ok = true;
        banner =
            '${idPrefix}Scanned details ready. Tap below to overwrite existing entries if needed.';
      } else {
        banner =
            '${idPrefix}Could not auto-detect Name or Address clearly. Please fill in manually.';
      }
    }

    setState(() {
      _ocrResult = ocr;
      _scanningId = false;
      _ocrBanner = banner;
      _ocrBannerOk = ok;
      _hasPendingOverwrite = pendingOverwrite;
    });
  }

  void _overwriteWithScanned() {
    final ocr = _ocrResult;
    if (ocr == null) return;
    final applied = <String>[];
    final ocrName = ocr.fullName?.trim();
    if (ocrName != null && ocrName.isNotEmpty) {
      _name.text = ocrName;
      _nameFromOcr = true;
      applied.add('Full name');
    }
    final ocrAddr = ocr.address?.trim();
    if (ocrAddr != null && ocrAddr.isNotEmpty) {
      _address.text = ocrAddr;
      _addressFromOcr = true;
      applied.add('Address');
    }
    setState(() {
      _hasPendingOverwrite = false;
      _ocrBannerOk = applied.isNotEmpty;
      if (applied.isNotEmpty) {
        final idPrefix = ocr.detectedIdType != null
            ? 'Detected: ${ocr.detectedIdType} — '
            : 'ID scanned — ';
        _ocrBanner =
            '$idPrefix${applied.join(' & ')} auto-filled. Please review before submitting.';
      }
    });
  }

  Future<void> _captureFace() async {
    final bytes = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(builder: (_) => const FaceCaptureScreen()),
    );
    if (bytes != null && mounted) setState(() => _facePhoto = bytes);
  }

  void _showMessage(String title, String message) {
    showDialog(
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_idPhoto == null || _facePhoto == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add both your ID photo and your face photo.'),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final result = await registerUser(
        fullName: _name.text.trim(),
        email: _email.text.trim().toLowerCase(),
        phone: _phone.text.trim(),
        address: _address.text.trim(),
        password: _password.text,
        idPhoto: _idPhoto!,
        facePhoto: _facePhoto!,
        ocrData: _ocrResult == null
            ? null
            : jsonEncode(_ocrResult!.toPayloadJson()),
      );
      if (!mounted) return;
      var applyNow = false;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Registration submitted'),
          content: Text(
            '${result.message}\n\nYou can apply for PMES now. You can log in once an admin approves your account.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () {
                applyNow = true;
                Navigator.pop(ctx);
              },
              child: const Text('Apply for PMES'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (applyNow) {
        final email = result.email.isEmpty
            ? _email.text.trim().toLowerCase()
            : result.email;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => result.pmesToken.isEmpty
                ? PmesLoginScreen(initialEmail: email)
                : PmesApplicationScreen(
                    pmesToken: result.pmesToken,
                    email: email,
                  ),
          ),
        );
      } else {
        Navigator.pop(context); // back to login
      }
    } on ApiException catch (e) {
      if (mounted) _showMessage('Registration failed', e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _photoTile({
    required String label,
    required String hint,
    required IconData icon,
    required Uint8List? bytes,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: _submitting ? null : onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 150,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFD),
          border: Border.all(color: const Color(0xFFDFE7F2)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: bytes == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF3FF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(icon, size: 28, color: const Color(0xFF2563EB)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: const Color(0xFF123B75),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF7A8CA7),
                    ),
                  ),
                ],
              )
            : ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(bytes, fit: BoxFit.cover),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Container(
                        margin: const EdgeInsets.all(10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: Color(0xFF2563EB),
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Added',
                              style: TextStyle(
                                color: Color(0xFF123B75),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create account'),
        backgroundColor: Colors.transparent,
        foregroundColor: const Color(0xFF123B75),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      extendBodyBehindAppBar: true,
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
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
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
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _photoTile(
                          label: 'Valid ID photo',
                          hint:
                              'Tap to scan or choose ID (auto-fills Name & Address)',
                          icon: Icons.badge_outlined,
                          bytes: _idPhoto,
                          onTap: _pickIdPhoto,
                        ),
                        if (_scanningId) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3FF),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Reading ID details...',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF123B75),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (_ocrBanner != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: _ocrBannerOk
                                  ? const Color(0xFFECFDF3)
                                  : const Color(0xFFF8FAFD),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _ocrBannerOk
                                    ? const Color(0xFFABEFC6)
                                    : const Color(0xFFDFE7F2),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      _ocrBannerOk
                                          ? Icons.document_scanner_outlined
                                          : Icons.info_outline,
                                      size: 16,
                                      color: _ocrBannerOk
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFF64748B),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _ocrBanner!,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: _ocrBannerOk
                                              ? const Color(0xFF065F46)
                                              : const Color(0xFF475569),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_hasPendingOverwrite)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: _overwriteWithScanned,
                                      child: const Text('Apply scanned values'),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          onChanged: (_) => _nameFromOcr = false,
                          decoration: _authInputDecoration(
                            label: 'Full name',
                            icon: Icons.person_outline_rounded,
                          ),
                          validator: (v) => (v == null || v.trim().length < 2)
                              ? 'Enter your full name'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: _authInputDecoration(
                            label: 'Email',
                            icon: Icons.mail_outline_rounded,
                          ),
                          validator: (v) {
                            final s = v?.trim() ?? '';
                            return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                    .hasMatch(s)
                                ? null
                                : 'Enter a valid email';
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          decoration: _authInputDecoration(
                            label: 'Phone number',
                            icon: Icons.phone_outlined,
                          ),
                          validator: (v) => (v == null || v.trim().length < 7)
                              ? 'Enter a valid phone number'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _address,
                          maxLines: 2,
                          onChanged: (_) => _addressFromOcr = false,
                          decoration: _authInputDecoration(
                            label: 'Address',
                            icon: Icons.location_on_outlined,
                          ),
                          validator: (v) => (v == null || v.trim().length < 5)
                              ? 'Enter your address'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _password,
                          obscureText: _obscure,
                          decoration: _authInputDecoration(
                            label: 'Password (min 8 characters)',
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
                          validator: (v) => (v == null || v.length < 8)
                              ? 'At least 8 characters'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _confirm,
                          obscureText: _obscure,
                          decoration: _authInputDecoration(
                            label: 'Confirm password',
                            icon: Icons.lock_reset_rounded,
                          ),
                          validator: (v) => v != _password.text
                              ? 'Passwords do not match'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        _photoTile(
                          label: 'Face photo',
                          hint: 'Tap to capture your face (used for login)',
                          icon: Icons.face,
                          bytes: _facePhoto,
                          onTap: _captureFace,
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 52,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 0,
                            ),
                            onPressed: _submitting ? null : _submit,
                            child: _submitting
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Submit registration',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                        if (_submitting)
                          const Padding(
                            padding: EdgeInsets.only(top: 12),
                            child: Text(
                              'Checking your photo. This can take a few seconds.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Color(0xFF64748B)),
                            ),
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
