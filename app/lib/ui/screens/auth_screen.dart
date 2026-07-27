import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:roadsos_app/services/auth_service.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/ui/language.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  bool _loading = false;
  String? _error;

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (_isLogin) {
        await AuthService().signInWithEmail(
          _emailController.text.trim(),
          _passwordController.text,
        );
      } else {
        await AuthService().signUpWithEmail(
          _emailController.text.trim(),
          _passwordController.text,
          _nameController.text.trim(),
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _error = _mapAuthError(e.code);
      });
    } on FirebaseException catch (e) {
      setState(() {
        _error = _mapAuthError(e.code);
      });
    } catch (e) {
      final msg = e.toString().toLowerCase();
      setState(() {
        if (msg.contains('network') || msg.contains('timeout') || msg.contains('unreachable')) {
          _error = S.get('auth_networkError');
        } else {
          _error = S.get('auth_unexpectedError');
        }
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String _mapAuthError(String code) {
    switch (code) {
      case 'wrong-password':
      case 'invalid-credential':
        return S.get('auth_wrongPassword');
      case 'user-not-found':
        return S.get('auth_noUser');
      case 'email-already-in-use':
        return S.get('auth_emailInUse');
      case 'weak-password':
        return S.get('auth_weakPassword');
      case 'invalid-email':
        return S.get('auth_invalidEmail');
      case 'too-many-requests':
        return S.get('auth_tooManyAttempts');
      case 'network-request-failed':
        return S.get('auth_networkError');
      default:
        return S.get('auth_authFailed');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 40),

                  // Logo
                  Icon(Icons.security, color: AppColors.primary(context), size: 48),
                  const SizedBox(height: 16),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: 'Safe',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                            fontSize: 36,
                            color: AppColors.primary(context),
                          ),
                        ),
                        TextSpan(
                          text: 'Pulse',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                            fontSize: 36,
                            color: AppColors.secondaryContainer(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    S.get('auth_safetyCompanion'),
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 48),

                  // Form Card
                  GlassCard(
                    borderRadius: 20,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _isLogin ? S.get('auth_welcomeBack') : S.get('auth_createAccount'),
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _isLogin
                              ? S.get('auth_signInContinue')
                              : S.get('auth_joinSafePulse'),
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(height: 24),

                        if (!_isLogin) ...[
                          _buildField(
                            controller: _nameController,
                            label: S.get('auth_fullName'),
                            icon: Icons.person_outline,
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? S.get('auth_nameRequired') : null,
                          ),
                          const SizedBox(height: 14),
                        ],

                        _buildField(
                          controller: _emailController,
                          label: S.get('auth_email'),
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) =>
                              (v == null || !v.contains('@')) ? S.get('auth_validEmail') : null,
                        ),
                        const SizedBox(height: 14),

                        _buildField(
                          controller: _passwordController,
                          label: S.get('auth_password'),
                          icon: Icons.lock_outline,
                          obscure: true,
                          validator: (v) => (v == null || v.length < 6)
                              ? S.get('auth_minChars')
                              : null,
                        ),

                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.secondaryContainer(context).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.secondaryContainer(context).withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline, color: AppColors.secondary(context), size: 18),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: TextStyle(
                                      color: AppColors.secondary(context),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 24),

                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _loading ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.secondaryContainer(context),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 0,
                            ),
                            child: _loading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _isLogin ? S.get('auth_signIn') : S.get('auth_createAccount'),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _isLogin ? S.get('auth_noAccount') : S.get('auth_hasAccount'),
                        style: TextStyle(
                          color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
                          fontSize: 14,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _isLogin = !_isLogin;
                            _error = null;
                          });
                        },
                        child: Text(
                          _isLogin ? S.get('auth_signUp') : S.get('auth_signIn'),
                          style: TextStyle(
                            color: AppColors.secondaryContainer(context),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscure = false,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      validator: validator,
      style: TextStyle(color: AppColors.primary(context), fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6), fontSize: 14),
        prefixIcon: Icon(icon, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.4), size: 20),
        filled: true,
        fillColor: AppColors.surfaceContainerHigh(context),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.outlineVariant(context).withValues(alpha: 0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.outlineVariant(context).withValues(alpha: 0.2)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.secondaryContainer(context), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.secondaryContainer(context).withValues(alpha: 0.5)),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}
