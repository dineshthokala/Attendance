// ignore_for_file: deprecated_member_use

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart' show kRedirectUrl;

// ── Design tokens (mirrors home_screen.dart) ──────────────────────────────────
const _kBlack = Color(0xFF0A0A0A);
const _kWhite = Colors.white;
const _kMuted = Color(0xFF6B7280);
const _kRadius = 14.0;

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  // ── State ─────────────────────────────────────────────────────────────────
  bool _isSignIn = true;
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _nameFocus = FocusNode();

  late final AnimationController _fadeCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1.0,
  );

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _nameFocus.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Auth actions ──────────────────────────────────────────────────────────

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });

    final email = _emailCtrl.text.trim();
    debugPrint('🔐 AUTH_LOG: Starting submit flow for email: "$email" (Mode: ${_isSignIn ? "Sign In" : "Sign Up"})');
    debugPrint('🔐 AUTH_LOG: Supabase client is ready.');

    try {
      if (_isSignIn) {
        debugPrint('🔐 AUTH_LOG: Calling Supabase signInWithPassword...');
        final res = await Supabase.instance.client.auth.signInWithPassword(
          email: email,
          password: _passwordCtrl.text,
        );
        debugPrint('🔐 AUTH_LOG: Sign In Success! User ID: ${res.user?.id}, Email: ${res.user?.email}');
        debugPrint('🔐 AUTH_LOG: Session Token exists: ${res.session != null}');
      } else {
        debugPrint('🔐 AUTH_LOG: Calling Supabase signUp...');
        final res = await Supabase.instance.client.auth.signUp(
          email: email,
          password: _passwordCtrl.text,
          data: {'full_name': _nameCtrl.text.trim()},
          emailRedirectTo: kRedirectUrl, // ← deep link back into the app
        );
        debugPrint('🔐 AUTH_LOG: Sign Up Done! User ID: ${res.user?.id}, Email: ${res.user?.email}');
        debugPrint('🔐 AUTH_LOG: Session Token exists: ${res.session != null}');
        // Supabase may require email confirmation — show a message if so.
        if (res.user != null && res.session == null && mounted) {
          debugPrint('🔐 AUTH_LOG: User is created but requires email confirmation.');
          setState(() {
            _error =
                '✉️  Check your inbox to confirm your email, then sign in.';
            _isSignIn = true;
          });
          return;
        }
      }
      // On success _AppRoot picks up the auth state change automatically.
    } on AuthException catch (e) {
      debugPrint('❌ AUTH_LOG: Caught AuthException!');
      debugPrint('❌ AUTH_LOG: Message: "${e.message}"');
      debugPrint('❌ AUTH_LOG: Status code: "${e.statusCode}"');
      setState(() => _error = e.message);
    } catch (e, stackTrace) {
      debugPrint('❌ AUTH_LOG: Caught unexpected exception: $e');
      debugPrint('❌ AUTH_LOG: Stacktrace:\n$stackTrace');
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(
        () => _error = 'Enter your email above, then tap "Forgot password".',
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email);
      setState(() => _error = '✉️  Password reset link sent to $email');
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggleMode() {
    _fadeCtrl.reverse().then((_) {
      if (!mounted) return;
      setState(() {
        _isSignIn = !_isSignIn;
        _error = null;
      });
      _fadeCtrl.forward();
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final hPad = size.width * 0.07;
    final isSmall = size.width < 370;

    return Scaffold(
      backgroundColor: const Color(0xFFEAEAEA),
      body: SafeArea(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.opaque,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(hPad, 52, hPad, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Wordmark / logo ───────────────────────────────────────
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _kBlack,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Center(
                        child: Text(
                          'AT',
                          style: TextStyle(
                            color: _kWhite,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'ATTENDANCE',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: _kBlack,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),

                SizedBox(height: isSmall ? 44 : 60),

                // ── Heading ───────────────────────────────────────────────
                FadeTransition(
                  opacity: _fadeCtrl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isSignIn ? 'WELCOME\nBACK.' : 'CREATE\nACCOUNT.',
                        style: TextStyle(
                          fontSize: isSmall ? 36 : 44,
                          fontWeight: FontWeight.w900,
                          color: _kBlack,
                          height: 1.05,
                          letterSpacing: -1.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _isSignIn
                            ? 'Sign in to your workspace.'
                            : 'Start tracking your attendance.',
                        style: TextStyle(
                          fontSize: isSmall ? 13 : 14,
                          color: _kMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: isSmall ? 36 : 48),

                // ── Form card ─────────────────────────────────────────────
                FadeTransition(
                  opacity: _fadeCtrl,
                  child: _GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Name — sign up only
                        if (!_isSignIn) ...[
                          _FieldLabel('YOUR NAME'),
                          const SizedBox(height: 8),
                          _Field(
                            controller: _nameCtrl,
                            focusNode: _nameFocus,
                            hint: 'Jane Smith',
                            icon: Icons.person_outline_rounded,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) => FocusScope.of(
                              context,
                            ).requestFocus(_emailFocus),
                          ),
                          const SizedBox(height: 20),
                        ],

                        // Email
                        _FieldLabel('EMAIL'),
                        const SizedBox(height: 8),
                        _Field(
                          controller: _emailCtrl,
                          focusNode: _emailFocus,
                          hint: 'you@company.com',
                          icon: Icons.mail_outline_rounded,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          onSubmitted: (_) => FocusScope.of(
                            context,
                          ).requestFocus(_passwordFocus),
                        ),

                        const SizedBox(height: 20),

                        // Password
                        _FieldLabel('PASSWORD'),
                        const SizedBox(height: 8),
                        _Field(
                          controller: _passwordCtrl,
                          focusNode: _passwordFocus,
                          hint: '••••••••',
                          icon: Icons.lock_outline_rounded,
                          obscure: _obscure,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _submit(),
                          suffix: GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _obscure = !_obscure);
                            },
                            child: Icon(
                              _obscure
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: _kMuted,
                              size: 18,
                            ),
                          ),
                        ),

                        // Forgot password
                        if (_isSignIn) ...[
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.heavyImpact();
                                _resetPassword();
                              },
                              child: const Text(
                                'Forgot password?',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _kMuted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // ── Error / info banner ───────────────────────────────────
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _error!.startsWith('✉️')
                          ? Colors.white
                          : const Color(0xFFFFF0F0),
                      borderRadius: BorderRadius.circular(_kRadius),
                      border: Border.all(color: _kBlack, width: 1.5),
                    ),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _error!.startsWith('✉️')
                            ? _kBlack
                            : const Color(0xFFB91C1C),
                        height: 1.5,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                // ── Primary action ────────────────────────────────────────
                GestureDetector(
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    if (!_loading) _submit();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: double.infinity,
                    height: isSmall ? 56 : 64,
                    decoration: BoxDecoration(
                      color: _kBlack,
                      borderRadius: BorderRadius.circular(_kRadius),
                      boxShadow: const [
                        BoxShadow(color: _kBlack, offset: Offset(4, 4)),
                      ],
                    ),
                    child: Center(
                      child: _loading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: _kWhite,
                              ),
                            )
                          : Text(
                              _isSignIn ? 'SIGN IN' : 'CREATE ACCOUNT',
                              style: TextStyle(
                                color: _kWhite,
                                fontSize: isSmall ? 14 : 16,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                              ),
                            ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ── Toggle sign in / sign up ──────────────────────────────
                Center(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.heavyImpact();
                      if (!_loading) _toggleMode();
                    },
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 13,
                          color: _kMuted,
                          fontWeight: FontWeight.w600,
                        ),
                        children: [
                          TextSpan(
                            text: _isSignIn
                                ? 'Don\'t have an account?  '
                                : 'Already have an account?  ',
                          ),
                          TextSpan(
                            text: _isSignIn ? 'Sign up' : 'Sign in',
                            style: const TextStyle(
                              color: _kBlack,
                              fontWeight: FontWeight.w900,
                              decoration: TextDecoration.underline,
                              decorationThickness: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared sub-widgets
// ─────────────────────────────────────────────────────────────────────────────

class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _kBlack, width: 1.5),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 10,
        color: _kMuted,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.5,
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final IconData icon;
  final bool obscure;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;

  const _Field({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.icon,
    this.obscure = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _kWhite,
        borderRadius: BorderRadius.circular(_kRadius),
        border: Border.all(color: _kBlack, width: 1.5),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Icon(icon, color: _kMuted, size: 18),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              obscureText: obscure,
              keyboardType: keyboardType,
              textInputAction: textInputAction,
              onSubmitted: onSubmitted,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _kBlack,
              ),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(
                  color: _kMuted,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          if (suffix != null)
            Padding(padding: const EdgeInsets.only(right: 14), child: suffix!),
        ],
      ),
    );
  }
}
