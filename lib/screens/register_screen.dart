import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../constants/app_colors.dart';
import 'login_screen.dart';
import 'privacy_policy_screen.dart';

class _K {
  static const white        = Colors.white;
  static const pageBg       = AppColors.gray50;
  static const accent       = AppColors.primaryTeal;
  static const accentFill   = Color(0xFFE6F0F3);
  static const accentBorder = Color(0xFFB0CDD5);
  static const textDark     = AppColors.textDark;
  static const textMid      = AppColors.textGray;
  static const textLight    = AppColors.gray400;
  static const border       = AppColors.borderGray;
  static const borderFocus  = AppColors.primaryTeal;
  static const errorColor   = AppColors.error;
  static const errorBg      = Color(0xFFFEF2F2);
  static const errorBorder  = Color(0xFFFCA5A5);
  static const successColor = AppColors.success;
  static const successBg    = Color(0xFFF0FDF4);
  static const successBorder = Color(0xFFBBF7D0);
  static const warningColor = Color(0xFFD97706);
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  int _step = 1;

  final _firstCtrl   = TextEditingController();
  final _middleCtrl  = TextEditingController();
  final _lastCtrl    = TextEditingController();
  final _natIdCtrl   = TextEditingController();
  final _phoneCtrl   = TextEditingController();
  final _emailCtrl   = TextEditingController();
  final _passCtrl    = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _step1Key    = GlobalKey<FormState>();

  bool _obscurePass   = true;
  bool _obscureConf   = true;
  bool _termsAccepted = false;

  bool _emailChecking  = false;
  bool? _emailAvailable;

  bool _hasLen = false, _hasUpper = false, _hasLower = false,
       _hasNum = false, _hasSpec  = false;
  bool _passStarted = false;

  final List<TextEditingController> _otpCtrl =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocus =
      List.generate(6, (_) => FocusNode());
  int _countdown = 0;

  bool    _loading  = false;
  String? _errorMsg;

  // ── Auto-polling ──────────────────────────────────────────────────────────
  Timer? _pollingTimer;
  bool   _verified = false; // true لما يتحقق الإيميل

  late final AnimationController _ac = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 350))
    ..forward();
  late final Animation<double> _fade =
      CurvedAnimation(parent: _ac, curve: Curves.easeOut);

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _ac.dispose();
    for (final c in [_firstCtrl, _middleCtrl, _lastCtrl, _natIdCtrl,
        _phoneCtrl, _emailCtrl, _passCtrl, _confirmCtrl]) c.dispose();
    for (final c in _otpCtrl) c.dispose();
    for (final f in _otpFocus) f.dispose();
    super.dispose();
  }

  // ── يبدأ يفحص كل 3 ثواني ─────────────────────────────────────────────────
  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      await user.reload();
      if (FirebaseAuth.instance.currentUser!.emailVerified && mounted) {
        _pollingTimer?.cancel();
        setState(() => _verified = true);
        await _saveUserAndNavigate();
      }
    });
  }

  void _checkPass(String p) => setState(() {
    _passStarted = p.isNotEmpty;
    _hasLen   = p.length >= 8;
    _hasUpper = p.contains(RegExp(r'[A-Z]'));
    _hasLower = p.contains(RegExp(r'[a-z]'));
    _hasNum   = p.contains(RegExp(r'[0-9]'));
    _hasSpec  = p.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'));
  });

  bool get _passOk => _hasLen && _hasUpper && _hasLower && _hasNum && _hasSpec;

  Future<void> _checkEmailAvailability() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) return;
    setState(() { _emailChecking = true; _emailAvailable = null; });
    try {
      final query = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      if (mounted) setState(() {
        _emailChecking = false;
        _emailAvailable = query.docs.isEmpty;
      });
    } catch (_) {
      if (mounted) setState(() { _emailChecking = false; _emailAvailable = true; });
    }
  }

  Future<void> _nextToEmailOtp() async {
    if (!_step1Key.currentState!.validate()) return;
    if (!_passOk) {
      setState(() => _errorMsg = 'Please meet all password requirements');
      return;
    }
    if (_passCtrl.text != _confirmCtrl.text) {
      setState(() => _errorMsg = 'Passwords do not match');
      return;
    }
    if (_emailAvailable == null) await _checkEmailAvailability();
    if (_emailAvailable == false) {
      setState(() => _errorMsg = 'This email is already registered. Please sign in.');
      return;
    }
    if (!_termsAccepted) {
      setState(() => _errorMsg = 'Please accept the Privacy Policy and Terms of Service to continue');
      return;
    }
    await _sendEmailOtp();
  }

  Future<void> _sendEmailOtp({bool resend = false}) async {
    setState(() { _loading = true; _errorMsg = null; });
    try {
      if (!resend) {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text,
        );
        await cred.user!.sendEmailVerification();
      } else {
        await FirebaseAuth.instance.currentUser?.sendEmailVerification();
      }
      if (mounted) {
        setState(() { _loading = false; _step = 2; _verified = false; });
        _ac.forward(from: 0);
        _startCountdown();
        _startPolling(); // ← يبدأ الفحص التلقائي
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _loading = false;
        _errorMsg = switch (e.code) {
          'email-already-in-use' => 'This email is already registered.',
          'invalid-email'        => 'Invalid email address.',
          'weak-password'        => 'Password is too weak.',
          _                      => e.message ?? 'Failed to send code.',
        };
      });
    }
  }

  // ── يحفظ بيانات المستخدم في Firestore ويروح للـ Login ─────────────────────
  Future<void> _saveUserAndNavigate() async {
    try {
      final user = FirebaseAuth.instance.currentUser!;
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'firstName'    : _firstCtrl.text.trim(),
        'middleName'   : _middleCtrl.text.trim(),
        'lastName'     : _lastCtrl.text.trim(),
        'fullName'     : '${_firstCtrl.text.trim()} ${_lastCtrl.text.trim()}',
        'nationalId'   : _natIdCtrl.text.trim(),
        'phone'        : _phoneCtrl.text.trim(),
        'email'        : _emailCtrl.text.trim(),
        'emailVerified': true,
        'createdAt'    : FieldValue.serverTimestamp(),
      });
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .add({
        'type'   : 'system',
        'title'  : 'Welcome to QLife! 👋',
        'message': "We're glad you're here. Explore nearby hospitals or book your first queue.",
        'time'   : FieldValue.serverTimestamp(),
        'read'   : false,
      });
      if (mounted) {
        Navigator.pushReplacement(context,
            MaterialPageRoute(builder: (_) => const LoginScreen()));
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Account created! Please sign in.'),
            backgroundColor: AppColors.primaryTeal));
      }
    } catch (_) {
      if (mounted) setState(() { _loading = false; _errorMsg = 'An error occurred. Please try again.'; });
    }
  }

  void _startCountdown() {
    _countdown = 60;
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return false;
      setState(() => _countdown--);
      return _countdown > 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _K.pageBg,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fade,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _buildTopBar(),
              const SizedBox(height: 24),
              _StepBar(step: _step),
              const SizedBox(height: 28),
              if (_errorMsg != null) ...[_ErrorBanner(_errorMsg!), const SizedBox(height: 16)],
              if (_step == 1) _buildStep1(),
              if (_step == 2) _buildStep2(),
              const SizedBox(height: 32),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('Already have an account?  ',
                    style: TextStyle(fontSize: 14, color: _K.textMid)),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: const Text('Sign in',
                      style: TextStyle(fontSize: 14, color: _K.accent,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                          decorationColor: _K.accent)),
                ),
              ]),
              const SizedBox(height: 16),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() => Row(children: [
    GestureDetector(
      onTap: () {
        if (_step > 1) {
          _pollingTimer?.cancel();
          setState(() { _step--; _errorMsg = null; });
          _ac.forward(from: 0);
        } else {
          Navigator.pop(context);
        }
      },
      child: Container(
        width: 40, height: 40,
        decoration: BoxDecoration(
            color: _K.white,
            border: Border.all(color: _K.border),
            borderRadius: BorderRadius.circular(10)),
        child: const Icon(Icons.arrow_back_ios_rounded, size: 14, color: _K.textMid),
      ),
    ),
    const SizedBox(width: 16),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Create Account',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700,
              color: _K.textDark, letterSpacing: -0.4)),
      Text(
        _step == 1 ? 'Personal details & password' : 'Verify your email address',
        style: const TextStyle(fontSize: 13, color: _K.textMid),
      ),
    ]),
  ]);

  Widget _buildStep1() => Form(
    key: _step1Key,
    child: Column(children: [
      Row(children: [
        Expanded(child: _LabeledField(
          ctrl: _firstCtrl, label: 'First Name', hint: 'Ahmad',
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r"[a-zA-Z\s\-']"))],
          validator: (v) {
            if (v == null || v.isEmpty) return 'Required';
            if (RegExp(r'[0-9]').hasMatch(v)) return 'No numbers allowed';
            return null;
          },
        )),
        const SizedBox(width: 10),
        Expanded(child: _LabeledField(
          ctrl: _middleCtrl, label: 'Middle', hint: 'Ali', required: false,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r"[a-zA-Z\s\-']"))],
          validator: (v) {
            if (v != null && v.isNotEmpty && RegExp(r'[0-9]').hasMatch(v)) return 'No numbers';
            return null;
          },
        )),
        const SizedBox(width: 10),
        Expanded(child: _LabeledField(
          ctrl: _lastCtrl, label: 'Last Name', hint: 'Al-Rashid',
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r"[a-zA-Z\s\-']"))],
          validator: (v) {
            if (v == null || v.isEmpty) return 'Required';
            if (RegExp(r'[0-9]').hasMatch(v)) return 'No numbers allowed';
            return null;
          },
        )),
      ]),
      const SizedBox(height: 16),

      _LabeledField(
        ctrl: _natIdCtrl, label: 'National ID / Iqama', hint: '1234567890',
        keyboard: TextInputType.number, maxLen: 10,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        validator: (v) {
          if (v == null || v.isEmpty) return 'Required';
          if (v.length != 10) return 'Must be exactly 10 digits';
          return null;
        },
      ),
      const SizedBox(height: 16),

      _LabeledField(
        ctrl: _phoneCtrl, label: 'Phone Number', hint: '05xxxxxxxx',
        keyboard: TextInputType.phone, maxLen: 10,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        validator: (v) {
          if (v == null || v.isEmpty) return 'Required';
          if (v.length != 10) return 'Must be exactly 10 digits';
          return null;
        },
      ),
      const SizedBox(height: 16),

      _LabeledField(
        ctrl: _emailCtrl, label: 'Email Address', hint: 'example@qlife.com',
        keyboard: TextInputType.emailAddress,
        onEditingComplete: _checkEmailAvailability,
        suffixWidget: _emailChecking
            ? const SizedBox(width: 16, height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: _K.accent))
            : _emailAvailable == true
                ? const Icon(Icons.check_circle_rounded, color: _K.successColor, size: 18)
                : _emailAvailable == false
                    ? const Icon(Icons.cancel_rounded, color: _K.errorColor, size: 18)
                    : null,
        validator: (v) {
          if (v == null || v.isEmpty) return 'Required';
          if (!v.contains('@')) return 'Enter a valid email';
          if (_emailAvailable == false) return 'This email is already registered';
          return null;
        },
      ),
      if (_emailAvailable == true) ...[
        const SizedBox(height: 6),
        const Row(children: [
          SizedBox(width: 2),
          Icon(Icons.check_circle_rounded, size: 13, color: _K.successColor),
          SizedBox(width: 5),
          Text('Email is available', style: TextStyle(fontSize: 12, color: _K.successColor)),
        ]),
      ] else if (_emailAvailable == false) ...[
        const SizedBox(height: 6),
        Row(children: [
          const SizedBox(width: 2),
          const Icon(Icons.cancel_rounded, size: 13, color: _K.errorColor),
          const SizedBox(width: 5),
          Expanded(child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: const Text.rich(TextSpan(children: [
              TextSpan(text: 'Already registered. ',
                  style: TextStyle(fontSize: 12, color: _K.errorColor)),
              TextSpan(text: 'Sign in instead?',
                  style: TextStyle(fontSize: 12, color: _K.accent,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                      decorationColor: _K.accent)),
            ])),
          )),
        ]),
      ],
      const SizedBox(height: 16),

      _LabeledPasswordField(
          ctrl: _passCtrl, label: 'Password',
          obscure: _obscurePass,
          onToggle: () => setState(() => _obscurePass = !_obscurePass),
          onChanged: _checkPass),

      if (_passStarted) ...[
        const SizedBox(height: 10),
        _PassRequirements(hasLen: _hasLen, hasUpper: _hasUpper,
            hasLower: _hasLower, hasNum: _hasNum, hasSpec: _hasSpec),
      ],
      const SizedBox(height: 16),

      _LabeledPasswordField(
          ctrl: _confirmCtrl, label: 'Confirm Password',
          obscure: _obscureConf,
          onToggle: () => setState(() => _obscureConf = !_obscureConf)),
      const SizedBox(height: 24),

      GestureDetector(
        onTap: () => setState(() => _termsAccepted = !_termsAccepted),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _termsAccepted ? _K.accentFill : AppColors.gray100,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: _termsAccepted ? _K.accent : _K.border,
                width: _termsAccepted ? 2 : 1),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22, height: 22,
              decoration: BoxDecoration(
                color: _termsAccepted ? _K.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                    color: _termsAccepted ? _K.accent : _K.textLight,
                    width: 2),
              ),
              child: _termsAccepted
                  ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                  : const SizedBox(),
            ),
            const SizedBox(width: 12),
            Expanded(child: RichText(text: TextSpan(
              style: TextStyle(fontSize: 13, color: AppColors.textGray, height: 1.5),
              children: [
                const TextSpan(text: 'I have read and agree to the '),
                WidgetSpan(child: GestureDetector(
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen())),
                  child: const Text('Privacy Policy',
                      style: TextStyle(fontSize: 13, color: _K.accent,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                          decorationColor: _K.accent)),
                )),
                const TextSpan(text: ' and '),
                WidgetSpan(child: GestureDetector(
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen())),
                  child: const Text('Terms of Service',
                      style: TextStyle(fontSize: 13, color: _K.accent,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                          decorationColor: _K.accent)),
                )),
                const TextSpan(text: ' of QLife.'),
              ],
            ))),
          ]),
        ),
      ),
      const SizedBox(height: 16),

      _PrimaryBtn(
        label: 'Continue & Verify Email',
        loading: _loading || _emailChecking,
        onTap: _nextToEmailOtp,
        icon: Icons.email_rounded,
      ),
    ]),
  );

  // ── Step 2: polling تلقائي ────────────────────────────────────────────────
  Widget _buildStep2() => Column(children: [
    Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
          color: _K.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _K.border),
          boxShadow: [BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8, offset: const Offset(0, 2))]),
      child: Column(children: [

        // ── أيقونة تتغير بناءً على الحالة ───────────────────────────────
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          child: _verified
              ? const Icon(Icons.check_circle_rounded,
                  key: ValueKey('done'), size: 56, color: _K.successColor)
              : const Icon(Icons.mark_email_unread_rounded,
                  key: ValueKey('waiting'), size: 56, color: _K.accent),
        ),
        const SizedBox(height: 16),

        // ── عنوان يتغير ──────────────────────────────────────────────────
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Text(
            _verified ? 'Email Verified!' : 'Check your inbox',
            key: ValueKey(_verified),
            style: const TextStyle(
                fontSize: 17, fontWeight: FontWeight.w700, color: _K.textDark),
          ),
        ),
        const SizedBox(height: 8),

        Text(
          'We sent a verification link to\n${_emailCtrl.text.trim()}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: _K.textMid, height: 1.5),
        ),
        const SizedBox(height: 16),

        // ── Waiting indicator أو success ─────────────────────────────────
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          child: _verified
              ? Container(
                  key: const ValueKey('success_banner'),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                      color: _K.successBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _K.successBorder)),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_rounded, size: 14, color: _K.successColor),
                      SizedBox(width: 6),
                      Text('Verified! Redirecting you...',
                          style: TextStyle(fontSize: 12, color: _K.successColor,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                )
              : Container(
                  key: const ValueKey('waiting_banner'),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                      color: _K.accentFill,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _K.accentBorder)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 12, height: 12,
                        child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: _K.accent),
                      ),
                      const SizedBox(width: 8),
                      const Text('Waiting for verification...',
                          style: TextStyle(fontSize: 12, color: _K.textMid)),
                    ],
                  ),
                ),
        ),
      ]),
    ),
    const SizedBox(height: 24),

    // ── Resend ────────────────────────────────────────────────────────────
    if (!_verified)
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text("Didn't receive it?  ",
            style: TextStyle(fontSize: 13, color: _K.textMid)),
        if (_countdown > 0)
          Text('Resend in ${_countdown}s',
              style: const TextStyle(fontSize: 13, color: _K.textLight,
                  fontWeight: FontWeight.w600))
        else
          GestureDetector(
            onTap: () => _sendEmailOtp(resend: true),
            child: const Text('Resend email',
                style: TextStyle(fontSize: 13, color: _K.accent,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                    decorationColor: _K.accent)),
          ),
      ]),
  ]);
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED WIDGETS
// ─────────────────────────────────────────────────────────────────────────────

class _StepBar extends StatelessWidget {
  final int step;
  const _StepBar({required this.step});
  static const _labels = ['Details', 'Verify Email'];

  @override
  Widget build(BuildContext context) => Row(
    children: List.generate(2, (i) {
      final s = i + 1; final done = s < step; final active = s == step;
      return Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (i > 0) Expanded(child: Container(height: 2,
              color: s <= step ? _K.accent : _K.border)),
          AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            width: 32, height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? _K.accent : active ? _K.accentFill : _K.white,
              border: Border.all(
                  color: (done || active) ? _K.accent : _K.border,
                  width: active ? 2 : 1),
            ),
            child: Center(child: done
                ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                : Text('$s', style: TextStyle(fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: active ? _K.accent : _K.textLight))),
          ),
          if (i < 1) Expanded(child: Container(height: 2,
              color: s < step ? _K.accent : _K.border)),
        ]),
        const SizedBox(height: 5),
        Text(_labels[i], style: TextStyle(fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w400,
            color: active ? _K.accent : _K.textLight)),
      ]));
    }),
  );
}

class _LabeledField extends StatelessWidget {
  final TextEditingController ctrl;
  final String label, hint;
  final TextInputType? keyboard;
  final int? maxLen;
  final bool required;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? suffixWidget;
  final VoidCallback? onEditingComplete;
  final String? Function(String?)? validator;

  const _LabeledField({
    required this.ctrl, required this.label, required this.hint,
    this.keyboard, this.maxLen, this.required = true,
    this.inputFormatters, this.suffixWidget,
    this.onEditingComplete, this.validator,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(
          fontSize: 13, fontWeight: FontWeight.w600, color: _K.textDark)),
      const SizedBox(height: 6),
      TextFormField(
        controller: ctrl, keyboardType: keyboard, maxLength: maxLen,
        inputFormatters: inputFormatters,
        onEditingComplete: onEditingComplete,
        style: const TextStyle(color: _K.textDark, fontSize: 14),
        decoration: InputDecoration(
          hintText: hint, counterText: '',
          hintStyle: const TextStyle(color: _K.textLight, fontSize: 13),
          filled: true, fillColor: _K.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          suffixIcon: suffixWidget != null
              ? Padding(padding: const EdgeInsets.all(12), child: suffixWidget)
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _K.border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _K.border)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _K.borderFocus, width: 1.8)),
          errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _K.errorColor)),
          focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _K.errorColor, width: 1.8)),
          errorStyle: const TextStyle(color: _K.errorColor, fontSize: 11),
        ),
        validator: validator ?? (v) {
          if (required && (v == null || v.isEmpty)) return 'Required';
          return null;
        },
      ),
    ],
  );
}

class _LabeledPasswordField extends StatelessWidget {
  final TextEditingController ctrl;
  final String label;
  final bool obscure;
  final VoidCallback onToggle;
  final ValueChanged<String>? onChanged;

  const _LabeledPasswordField({required this.ctrl, required this.label,
      required this.obscure, required this.onToggle, this.onChanged});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(
          fontSize: 13, fontWeight: FontWeight.w600, color: _K.textDark)),
      const SizedBox(height: 6),
      TextFormField(
        controller: ctrl, obscureText: obscure, onChanged: onChanged,
        style: const TextStyle(color: _K.textDark, fontSize: 14),
        decoration: InputDecoration(
          hintText: '••••••••',
          hintStyle: const TextStyle(color: _K.textLight, fontSize: 13),
          filled: true, fillColor: _K.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          suffixIcon: IconButton(
            icon: Icon(obscure
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
                size: 18, color: _K.textLight),
            onPressed: onToggle,
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _K.border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _K.border)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _K.borderFocus, width: 1.8)),
          errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _K.errorColor)),
          errorStyle: const TextStyle(color: _K.errorColor, fontSize: 11),
        ),
        validator: (v) {
          if (v == null || v.isEmpty) return 'Required';
          return null;
        },
      ),
    ],
  );
}

class _PassRequirements extends StatelessWidget {
  final bool hasLen, hasUpper, hasLower, hasNum, hasSpec;
  const _PassRequirements({required this.hasLen, required this.hasUpper,
      required this.hasLower, required this.hasNum, required this.hasSpec});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: _K.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _K.border)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Password requirements',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _K.textMid)),
      const SizedBox(height: 10),
      _Req('At least 8 characters', hasLen),
      _Req('One uppercase letter (A–Z)', hasUpper),
      _Req('One lowercase letter (a–z)', hasLower),
      _Req('One number (0–9)', hasNum),
      _Req('One special character (!@#…)', hasSpec),
    ]),
  );
}

class _Req extends StatelessWidget {
  final String label; final bool met;
  const _Req(this.label, this.met);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(children: [
      Icon(met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 15, color: met ? _K.successColor : _K.textLight),
      const SizedBox(width: 8),
      Text(label, style: TextStyle(fontSize: 12,
          color: met ? _K.successColor : _K.textMid)),
    ]),
  );
}

class _PrimaryBtn extends StatelessWidget {
  final String label; final bool loading;
  final VoidCallback onTap; final IconData? icon;
  const _PrimaryBtn({required this.label, required this.loading,
      required this.onTap, this.icon});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity, height: 52,
    child: ElevatedButton(
      onPressed: loading ? null : onTap,
      style: ElevatedButton.styleFrom(
          backgroundColor: _K.accent, foregroundColor: Colors.white,
          disabledBackgroundColor: _K.accentBorder, elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      child: loading
          ? const SizedBox(width: 20, height: 20,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
          : Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700)),
              if (icon != null) ...[const SizedBox(width: 8), Icon(icon, size: 18)],
            ]),
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner(this.message);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
        color: _K.errorBg,
        border: Border.all(color: _K.errorBorder),
        borderRadius: BorderRadius.circular(10)),
    child: Row(children: [
      const Icon(Icons.error_outline_rounded, color: _K.errorColor, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Text(message,
          style: const TextStyle(fontSize: 13, color: _K.errorColor))),
    ]),
  );
}