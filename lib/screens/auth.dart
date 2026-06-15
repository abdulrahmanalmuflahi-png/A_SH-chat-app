// No dart:io import — uses XFile + Uint8List for cross-platform uploads.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart'; // XFile

import '../l10n/translations.dart';
import '../services/presence_service.dart';
import '../widgets/user_image_picker.dart';

final _firebase = FirebaseAuth.instance;

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();

  var _isLogin        = true;
  var _enteredEmail   = '';
  var _enteredPassword = '';
  var _enteredUsername = '';
  XFile? _selectedImage; // XFile works on Android, iOS, and Web
  var _isAuthenticating = false;

  // ─── Submit ────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    final isValid = _form.currentState!.validate();
    if (!isValid) return;

    if (!_isLogin && _selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLanguage.t('select_image'))),
      );
      return;
    }

    _form.currentState!.save();
    setState(() => _isAuthenticating = true);

    try {
      if (_isLogin) {
        await _firebase.signInWithEmailAndPassword(
          email: _enteredEmail,
          password: _enteredPassword,
        );
        await PresenceService.instance.setOnline(true);
      } else {
        final cred = await _firebase.createUserWithEmailAndPassword(
          email: _enteredEmail,
          password: _enteredPassword,
        );

        // Read image bytes — works on Android, iOS, and Web
        final bytes = await _selectedImage!.readAsBytes();
        final ref = FirebaseStorage.instance
            .ref()
            .child('user_images')
            .child('${cred.user!.uid}.jpg');

        // putData(Uint8List) is the cross-platform way; putFile crashes on Web
        await ref.putData(bytes,
            SettableMetadata(contentType: 'image/jpeg'));
        final imageUrl = await ref.getDownloadURL();

        await FirebaseFirestore.instance
            .collection('users')
            .doc(cred.user!.uid)
            .set({
          'username' : _enteredUsername,
          'email'    : _enteredEmail,
          'image_url': imageUrl,
          'isOnline' : true,
          'lastSeen' : FieldValue.serverTimestamp(),
          'fcmToken' : '',
        });
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
          content: Text(e.message ?? AppLanguage.t('auth_failed')),
        ));
      setState(() => _isAuthenticating = false);
    }
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: scheme.primary,
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // ── Logo ──
              Container(
                margin: const EdgeInsets.only(top: 30, bottom: 16),
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(30),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.chat_rounded,
                    size: 52, color: Colors.white),
              ),
              Text(
                AppLanguage.t('app_title'),
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),

              // ── Card ──
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                elevation: 8,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Profile image picker (signup)
                        if (!_isLogin)
                          UserImagePicker(
                            onPickImage: (xfile) =>
                                _selectedImage = xfile,
                          ),
                        const SizedBox(height: 8),

                        // Email
                        _Field(
                          label: AppLanguage.t('email'),
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          textCapitalization: TextCapitalization.none,
                          validator: (v) {
                            if (v == null ||
                                v.trim().isEmpty ||
                                !v.contains('@')) {
                              return AppLanguage.t('invalid_email');
                            }
                            return null;
                          },
                          onSaved: (v) => _enteredEmail = v!.trim(),
                        ),
                        const SizedBox(height: 12),

                        // Username (signup only)
                        if (!_isLogin) ...[
                          _Field(
                            label: AppLanguage.t('username'),
                            icon: Icons.person_outline,
                            validator: (v) {
                              if (v == null ||
                                  v.trim().length < 4) {
                                return AppLanguage
                                    .t('short_username');
                              }
                              return null;
                            },
                            onSaved: (v) =>
                                _enteredUsername = v!.trim(),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Password
                        _Field(
                          label: AppLanguage.t('password'),
                          icon: Icons.lock_outline,
                          obscureText: true,
                          validator: (v) {
                            if (v == null || v.trim().length < 6) {
                              return AppLanguage
                                  .t('short_password');
                            }
                            return null;
                          },
                          onSaved: (v) => _enteredPassword = v!,
                        ),
                        const SizedBox(height: 20),

                        // Submit / loader
                        if (_isAuthenticating)
                          const CircularProgressIndicator()
                        else ...[
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _submit,
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(12)),
                              ),
                              child: Text(
                                _isLogin
                                    ? AppLanguage.t('login')
                                    : AppLanguage.t('signup'),
                                style:
                                    const TextStyle(fontSize: 16),
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                setState(() => _isLogin = !_isLogin),
                            child: Text(
                              _isLogin
                                  ? AppLanguage.t('create_account')
                                  : AppLanguage.t('have_account'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Reusable form field ───────────────────────────────────────────────────────

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.icon,
    this.keyboardType,
    this.obscureText = false,
    this.autocorrect = true,
    this.textCapitalization = TextCapitalization.none,
    required this.validator,
    required this.onSaved,
  });

  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final bool obscureText;
  final bool autocorrect;
  final TextCapitalization textCapitalization;
  final String? Function(String?) validator;
  final void Function(String?) onSaved;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12)),
      ),
      keyboardType: keyboardType,
      obscureText: obscureText,
      autocorrect: autocorrect,
      textCapitalization: textCapitalization,
      validator: validator,
      onSaved: onSaved,
    );
  }
}
