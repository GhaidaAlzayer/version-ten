import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../constants/app_colors.dart';
import 'login_screen.dart';
import 'privacy_policy_screen.dart';

class _K {
  static const white        = Color(0xFFFFFFFF);
  static const pageBg       = Color(0xFFF5F8F7);
  static const accent       = Color(0xFF0A8C7C);
  static const accentFill   = Color(0xFFE8F5F3);
  static const accentBorder = Color(0xFFADD8D1);
  static const textDark     = Color(0xFF0F1F1D);
  static const textMid      = Color(0xFF4D6D69);
  static const textLight    = Color(0xFF9BB8B4);
  static const border       = Color(0xFFDEE8E6);
  static const borderFocus  = Color(0xFF0A8C7C);
  static const errorColor   = Color(0xFFDC2626);
  static const errorBg      = Color(0xFFFEF2F2);
  static const errorBorder  = Color(0xFFFCA5A5);
  static const successColor = Color(0xFF16A34A);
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
  final _emailCtrl   = TextEditingController();
  final _passCtrl    = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _step1Key    = GlobalKey<FormState>();
  bool _obscurePass  = true;
  bool _obscureConf  = true;
  bool _termsAccepted = false;

  // Email availability check
  bool _emailChecking = false;
  bool? _emailAvailable; // null=unchecked, true=available, false=taken

  bool _hasLen = false, _hasUpper = false, _hasLower = false,
       _hasNum = false, _hasSpec  = false;

  final _phoneCtrl = TextEditingController();
  String _countryCode = '+966';

  final List<TextEditingController> _otpCtrl =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocus =
      List.generate(6, (_) => FocusNode());
  String? _verificationId;
  int?    _resendToken;
  int     _countdown = 0;

  bool    _loading  = false;
  String? _errorMsg;

  late final AnimationController _ac = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 350))
    ..forward();
  late final Animation<double> _fade =
      CurvedAnimation(parent: _ac, curve: Curves.easeOut);

  @override
  void dispose() {
    _ac.dispose();
    for (final c in [_firstCtrl, _middleCtrl, _lastCtrl, _natIdCtrl,
        _emailCtrl, _passCtrl, _confirmCtrl, _phoneCtrl]) c.dispose();
    for (final c in _otpCtrl) c.dispose();
    for (final f in _otpFocus) f.dispose();
    super.dispose();
  }

  void _checkPass(String p) => setState(() {
    _hasLen   = p.length >= 8;
    _hasUpper = p.contains(RegExp(r'[A-Z]'));
    _hasLower = p.contains(RegExp(r'[a-z]'));
    _hasNum   = p.contains(RegExp(r'[0-9]'));
    _hasSpec  = p.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'));
  });

  bool get _passOk => _hasLen && _hasUpper && _hasLower && _hasNum && _hasSpec;

  // ── Check email availability: try sign-in with wrong password ─────────────
  // fetchSignInMethodsForEmail is deprecated and unreliable.
  // Instead we attempt signInWithEmailAndPassword with a dummy password:
  //   - wrong-password  → email EXISTS
  //   - user-not-found  → email is FREE
  //   - invalid-email   → bad format
  Future<void> _checkEmailAvailability() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) return;
    setState(() { _emailChecking = true; _emailAvailable = null; });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: '___dummy_check___',
      );
      // Should never succeed, but if it does somehow the email exists
      if (mounted) setState(() { _emailChecking = false; _emailAvailable = false; });
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() {
        _emailChecking = false;
        _emailAvailable = switch (e.code) {
          'wrong-password'        => false, // email exists
          'invalid-credential'    => false, // email exists (newer SDK)
          'user-not-found'        => true,  // email is free
          'invalid-email'         => null,  // bad format — let validator handle it
          _                       => null,  // unknown — don't block
        };
      });
    }
  }

  Future<void> _nextToPhone() async {
    if (!_step1Key.currentState!.validate()) return;
    if (!_passOk) { setState(() => _errorMsg = 'Please meet all password requirements'); return; }
    if (_passCtrl.text != _confirmCtrl.text) { setState(() => _errorMsg = 'Passwords do not match'); return; }
    // Always check email before proceeding — covers case where user didn't leave the field
    if (_emailAvailable == null) {
      await _checkEmailAvailability();
    }
    if (_emailAvailable == false) { setState(() => _errorMsg = 'This email is already registered. Please sign in.'); return; }
    if (!_termsAccepted) { setState(() => _errorMsg = 'Please accept the Privacy Policy and Terms of Service to continue'); return; }
    setState(() { _errorMsg = null; _step = 2; });
    _ac.forward(from: 0);
  }

  Future<void> _sendOtp({bool resend = false}) async {
    final phone = _countryCode + _phoneCtrl.text.trim();
    if (_phoneCtrl.text.trim().length < 9) { setState(() => _errorMsg = 'Please enter a valid phone number'); return; }
    setState(() { _loading = true; _errorMsg = null; });
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone,
      forceResendingToken: _resendToken,
      verificationCompleted: (cred) async { await _createAccount(cred); },
      verificationFailed: (e) {
        if (mounted) setState(() { _loading = false; _errorMsg = e.message ?? 'Phone verification failed.'; });
      },
      codeSent: (verificationId, resendToken) {
        if (mounted) setState(() {
          _verificationId = verificationId; _resendToken = resendToken;
          _loading = false; _step = 3; _startCountdown();
        });
        _ac.forward(from: 0);
      },
      codeAutoRetrievalTimeout: (id) => _verificationId = id,
      timeout: const Duration(seconds: 60),
    );
  }

  Future<void> _verifyOtp() async {
    final otp = _otpCtrl.map((c) => c.text).join();
    if (otp.length < 6) { setState(() => _errorMsg = 'Please enter the complete 6-digit code'); return; }
    if (_verificationId == null) return;
    setState(() { _loading = true; _errorMsg = null; });
    try {
      final cred = PhoneAuthProvider.credential(verificationId: _verificationId!, smsCode: otp);
      await _createAccount(cred);
    } on FirebaseAuthException catch (e) {
      setState(() {
        _loading = false;
        _errorMsg = e.code == 'invalid-verification-code' ? 'Incorrect code. Please try again.' : (e.message ?? 'Verification failed.');
      });
    }
  }

  Future<void> _createAccount(PhoneAuthCredential phoneCred) async {
    try {
      final emailCred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailCtrl.text.trim(), password: _passCtrl.text);
      await emailCred.user!.linkWithCredential(phoneCred);
      final uid = emailCred.user!.uid;
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'firstName': _firstCtrl.text.trim(), 'middleName': _middleCtrl.text.trim(),
        'lastName': _lastCtrl.text.trim(),
        'fullName': '${_firstCtrl.text.trim()} ${_lastCtrl.text.trim()}',
        'nationalId': _natIdCtrl.text.trim(), 'email': _emailCtrl.text.trim(),
        'phone': _countryCode + _phoneCtrl.text.trim(),
        'phoneVerified': true, 'createdAt': FieldValue.serverTimestamp(),
      });
      await FirebaseFirestore.instance.collection('users').doc(uid)
          .collection('notifications').add({
        'type': 'system', 'title': 'Welcome to QLife! 👋',
        'message': "We're glad you're here. Explore nearby hospitals or book your first queue.",
        'time': FieldValue.serverTimestamp(), 'read': false,
      });
      if (mounted) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Account created! Please sign in.'), backgroundColor: Color(0xFF0A8C7C)));
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _loading = false;
        _errorMsg = switch (e.code) {
          'email-already-in-use'      => 'This email is already registered.',
          'invalid-email'             => 'Invalid email address.',
          'weak-password'             => 'Password is too weak.',
          'credential-already-in-use' => 'This phone number is linked to another account.',
          _                           => 'Registration failed. Please try again.',
        };
      });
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
              if (_step == 3) _buildStep3(),
              const SizedBox(height: 32),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('Already have an account?  ', style: TextStyle(fontSize: 14, color: _K.textMid)),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: const Text('Sign in', style: TextStyle(fontSize: 14, color: _K.accent,
                      fontWeight: FontWeight.w700, decoration: TextDecoration.underline, decorationColor: _K.accent)),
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
        if (_step > 1) { setState(() { _step--; _errorMsg = null; }); _ac.forward(from: 0); }
        else { Navigator.pop(context); }
      },
      child: Container(width: 40, height: 40,
        decoration: BoxDecoration(color: _K.white, border: Border.all(color: _K.border), borderRadius: BorderRadius.circular(10)),
        child: const Icon(Icons.arrow_back_ios_rounded, size: 14, color: _K.textMid)),
    ),
    const SizedBox(width: 16),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Create Account', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: _K.textDark, letterSpacing: -0.4)),
      Text(_step == 1 ? 'Personal details & password' : _step == 2 ? 'Verify your phone number' : 'Enter the verification code',
          style: const TextStyle(fontSize: 13, color: _K.textMid)),
    ]),
  ]);

  Widget _buildStep1() => Form(
    key: _step1Key,
    child: Column(children: [
      // ── Names: letters only ────────────────────────────────────────────────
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

      // ── National ID: digits only ───────────────────────────────────────────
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

      // ── Email: live availability check ────────────────────────────────────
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
      // Status message under email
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
              TextSpan(text: 'Already registered. ', style: TextStyle(fontSize: 12, color: _K.errorColor)),
              TextSpan(text: 'Sign in instead?', style: TextStyle(fontSize: 12, color: _K.accent,
                  fontWeight: FontWeight.w700, decoration: TextDecoration.underline, decorationColor: _K.accent)),
            ])),
          )),
        ]),
      ],
      const SizedBox(height: 16),

      _LabeledPasswordField(ctrl: _passCtrl, label: 'Password', obscure: _obscurePass,
          onToggle: () => setState(() => _obscurePass = !_obscurePass), onChanged: _checkPass),
      const SizedBox(height: 10),
      _PassRequirements(hasLen: _hasLen, hasUpper: _hasUpper, hasLower: _hasLower, hasNum: _hasNum, hasSpec: _hasSpec),
      const SizedBox(height: 16),
      _LabeledPasswordField(ctrl: _confirmCtrl, label: 'Confirm Password', obscure: _obscureConf,
          onToggle: () => setState(() => _obscureConf = !_obscureConf)),
      const SizedBox(height: 24),

      // Terms checkbox
      GestureDetector(
        onTap: () => setState(() => _termsAccepted = !_termsAccepted),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _termsAccepted ? const Color(0xFFE8F5F3) : const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _termsAccepted ? const Color(0xFF0A8C7C) : const Color(0xFFDEE8E6), width: _termsAccepted ? 2 : 1),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22, height: 22,
              decoration: BoxDecoration(
                color: _termsAccepted ? const Color(0xFF0A8C7C) : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: _termsAccepted ? const Color(0xFF0A8C7C) : const Color(0xFF9BB8B4), width: 2),
              ),
              child: _termsAccepted ? const Icon(Icons.check_rounded, size: 14, color: Colors.white) : const SizedBox(),
            ),
            const SizedBox(width: 12),
            Expanded(child: RichText(text: TextSpan(
              style: const TextStyle(fontSize: 13, color: Color(0xFF4D6D69), height: 1.5),
              children: [
                const TextSpan(text: 'I have read and agree to the '),
                WidgetSpan(child: GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen())),
                  child: const Text('Privacy Policy', style: TextStyle(fontSize: 13, color: Color(0xFF0A8C7C),
                      fontWeight: FontWeight.w700, decoration: TextDecoration.underline, decorationColor: Color(0xFF0A8C7C))),
                )),
                const TextSpan(text: ' and '),
                WidgetSpan(child: GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen())),
                  child: const Text('Terms of Service', style: TextStyle(fontSize: 13, color: Color(0xFF0A8C7C),
                      fontWeight: FontWeight.w700, decoration: TextDecoration.underline, decorationColor: Color(0xFF0A8C7C))),
                )),
                const TextSpan(text: ' of QLife.'),
              ],
            ))),
          ]),
        ),
      ),
      const SizedBox(height: 16),
      _PrimaryBtn(label: 'Continue to Phone Verification', loading: _emailChecking, onTap: () => _nextToPhone(), icon: Icons.arrow_forward_rounded),
    ]),
  );

  Widget _buildStep2() => Column(children: [
    Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: _K.white, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _K.border),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Phone Number', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _K.textDark)),
        const SizedBox(height: 4),
        const Text('A 6-digit verification code will be sent to this number.',
            style: TextStyle(fontSize: 12, color: _K.textMid, height: 1.4)),
        const SizedBox(height: 14),
        Row(children: [
          GestureDetector(
            onTap: _pickCountryCode,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(color: _K.accentFill, border: Border.all(color: _K.accentBorder), borderRadius: BorderRadius.circular(10)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(_countryCode, style: const TextStyle(color: _K.textDark, fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(width: 4),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: _K.textMid),
              ]),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: TextField(
            controller: _phoneCtrl, keyboardType: TextInputType.phone,
            style: const TextStyle(color: _K.textDark, fontSize: 14),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              hintText: '5xxxxxxxx', hintStyle: const TextStyle(color: _K.textLight, fontSize: 13),
              filled: true, fillColor: _K.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.border)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.borderFocus, width: 1.8)),
            ),
          )),
        ]),
      ]),
    ),
    const SizedBox(height: 24),
    _PrimaryBtn(label: 'Send Verification Code', loading: _loading, onTap: () => _sendOtp(), icon: Icons.send_rounded),
  ]);

  void _pickCountryCode() => showModalBottomSheet(
    context: context, backgroundColor: _K.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) {
      const codes = [
        ('+966', '🇸🇦  Saudi Arabia'), ('+971', '🇦🇪  UAE'), ('+965', '🇰🇼  Kuwait'),
        ('+973', '🇧🇭  Bahrain'), ('+974', '🇶🇦  Qatar'), ('+968', '🇴🇲  Oman'),
        ('+20',  '🇪🇬  Egypt'), ('+962', '🇯🇴  Jordan'), ('+1', '🇺🇸  USA / Canada'), ('+44', '🇬🇧  UK'),
      ];
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Container(margin: const EdgeInsets.symmetric(vertical: 10), width: 36, height: 4,
            decoration: BoxDecoration(color: _K.border, borderRadius: BorderRadius.circular(2))),
        const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Text('Select Country Code', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _K.textDark))),
        Divider(height: 1, color: Colors.grey.shade100),
        ListView(shrinkWrap: true, children: codes.map((c) => ListTile(
          title: Text(c.$2, style: const TextStyle(color: _K.textDark, fontSize: 14)),
          trailing: Text(c.$1, style: const TextStyle(color: _K.accent, fontSize: 13, fontWeight: FontWeight.w700)),
          onTap: () { setState(() => _countryCode = c.$1); Navigator.pop(context); },
        )).toList()),
        SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
      ]);
    },
  );

  Widget _buildStep3() => Column(children: [
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(color: _K.accentFill, borderRadius: BorderRadius.circular(12), border: Border.all(color: _K.accentBorder)),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.smartphone_rounded, size: 16, color: _K.accent),
        const SizedBox(width: 8),
        Text('Code sent to: $_countryCode ${_phoneCtrl.text}',
            style: const TextStyle(fontSize: 14, color: _K.textDark, fontWeight: FontWeight.w500)),
      ]),
    ),
    const SizedBox(height: 28),
    const Align(alignment: Alignment.centerLeft,
        child: Text('Enter verification code', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _K.textDark))),
    const SizedBox(height: 12),
    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(6, (i) => _OtpBox(
          controller: _otpCtrl[i], focusNode: _otpFocus[i],
          onChanged: (v) {
            if (v.isNotEmpty && i < 5) _otpFocus[i + 1].requestFocus();
            else if (v.isEmpty && i > 0) _otpFocus[i - 1].requestFocus();
          },
          onSubmitted: (_) { if (i == 5) _verifyOtp(); },
        ))),
    const SizedBox(height: 28),
    _PrimaryBtn(label: 'Verify & Create Account', loading: _loading, onTap: _verifyOtp, icon: Icons.verified_user_rounded),
    const SizedBox(height: 16),
    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Text("Didn't receive a code?  ", style: TextStyle(fontSize: 13, color: _K.textMid)),
      if (_countdown > 0)
        Text('Resend in ${_countdown}s', style: const TextStyle(fontSize: 13, color: _K.textLight, fontWeight: FontWeight.w600))
      else
        GestureDetector(
          onTap: () => _sendOtp(resend: true),
          child: const Text('Resend code', style: TextStyle(fontSize: 13, color: _K.accent,
              fontWeight: FontWeight.w700, decoration: TextDecoration.underline, decorationColor: _K.accent)),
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
  static const _labels = ['Details', 'Phone', 'Verify'];

  @override
  Widget build(BuildContext context) => Row(
    children: List.generate(3, (i) {
      final s = i + 1; final done = s < step; final active = s == step;
      return Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (i > 0) Expanded(child: Container(height: 2, color: s <= step ? _K.accent : _K.border)),
          AnimatedContainer(
            duration: const Duration(milliseconds: 280), width: 32, height: 32,
            decoration: BoxDecoration(shape: BoxShape.circle,
              color: done ? _K.accent : active ? _K.accentFill : _K.white,
              border: Border.all(color: (done || active) ? _K.accent : _K.border, width: active ? 2 : 1)),
            child: Center(child: done
                ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                : Text('$s', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: active ? _K.accent : _K.textLight))),
          ),
          if (i < 2) Expanded(child: Container(height: 2, color: s < step ? _K.accent : _K.border)),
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
    this.inputFormatters, this.suffixWidget, this.onEditingComplete, this.validator,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _K.textDark)),
      const SizedBox(height: 6),
      TextFormField(
        controller: ctrl, keyboardType: keyboard, maxLength: maxLen,
        inputFormatters: inputFormatters, onEditingComplete: onEditingComplete,
        style: const TextStyle(color: _K.textDark, fontSize: 14),
        decoration: InputDecoration(
          hintText: hint, counterText: '',
          hintStyle: const TextStyle(color: _K.textLight, fontSize: 13),
          filled: true, fillColor: _K.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          suffixIcon: suffixWidget != null
              ? Padding(padding: const EdgeInsets.all(12), child: suffixWidget)
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.border)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.borderFocus, width: 1.8)),
          errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.errorColor)),
          focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.errorColor, width: 1.8)),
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
      Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _K.textDark)),
      const SizedBox(height: 6),
      TextFormField(
        controller: ctrl, obscureText: obscure, onChanged: onChanged,
        style: const TextStyle(color: _K.textDark, fontSize: 14),
        decoration: InputDecoration(
          hintText: '••••••••', hintStyle: const TextStyle(color: _K.textLight, fontSize: 13),
          filled: true, fillColor: _K.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          suffixIcon: IconButton(
            icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18, color: _K.textLight),
            onPressed: onToggle,
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.border)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.borderFocus, width: 1.8)),
          errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.errorColor)),
          errorStyle: const TextStyle(color: _K.errorColor, fontSize: 11),
        ),
        validator: (v) { if (v == null || v.isEmpty) return 'Required'; return null; },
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
    decoration: BoxDecoration(color: _K.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: _K.border)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Password requirements', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _K.textMid)),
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
      Text(label, style: TextStyle(fontSize: 12, color: met ? _K.successColor : _K.textMid)),
    ]),
  );
}

class _OtpBox extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  const _OtpBox({required this.controller, required this.focusNode,
      required this.onChanged, required this.onSubmitted});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 46, height: 56,
    child: TextField(
      controller: controller, focusNode: focusNode,
      maxLength: 1, keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: onChanged, onSubmitted: onSubmitted,
      style: const TextStyle(color: _K.textDark, fontSize: 20, fontWeight: FontWeight.w700),
      decoration: InputDecoration(
        counterText: '', filled: true, fillColor: _K.white, contentPadding: EdgeInsets.zero,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _K.borderFocus, width: 2)),
      ),
    ),
  );
}

class _PrimaryBtn extends StatelessWidget {
  final String label; final bool loading;
  final VoidCallback onTap; final IconData? icon;
  const _PrimaryBtn({required this.label, required this.loading, required this.onTap, this.icon});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity, height: 52,
    child: ElevatedButton(
      onPressed: loading ? null : onTap,
      style: ElevatedButton.styleFrom(backgroundColor: _K.accent, foregroundColor: Colors.white,
          disabledBackgroundColor: _K.accentBorder, elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      child: loading
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
          : Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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
    decoration: BoxDecoration(color: _K.errorBg, border: Border.all(color: _K.errorBorder), borderRadius: BorderRadius.circular(10)),
    child: Row(children: [
      const Icon(Icons.error_outline_rounded, color: _K.errorColor, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Text(message, style: const TextStyle(fontSize: 13, color: _K.errorColor))),
    ]),
  );
}