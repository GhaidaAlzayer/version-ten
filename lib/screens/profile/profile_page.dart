import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../constants/colors.dart';
import '../../services/notification_service.dart';
import 'medical_profile_page.dart';
import '../notifications/notification_page.dart';
import '../welcome_screen.dart';
import '../privacy_policy_screen.dart';
import '../help_support_screen.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _notificationsEnabled = true;
  bool _loadingNotifSetting = true;
  Map<String, dynamic>? _userData;
  bool _loadingUser = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await Future.wait([
      _loadUserData(),
      _loadNotifSetting(),
    ]);
  }

  Future<void> _loadUserData() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();

    if (mounted) {
      setState(() {
        _userData = doc.data();
        _loadingUser = false;
      });
    }
  }

  Future<void> _loadNotifSetting() async {
    final enabled = await NotificationService.areNotificationsEnabled();
    if (mounted) {
      setState(() {
        _notificationsEnabled = enabled;
        _loadingNotifSetting = false;
      });
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (r) => false,
      );
    }
  }

  // ── Edit Personal Info Bottom Sheet ──────────────────────────
  void _showEditPersonalInfo() {
    final nameController = TextEditingController(
      text: _userData?['fullName'] as String? ?? '',
    );
    final phoneController = TextEditingController(
      text: _userData?['phone'] as String? ?? '',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        bool isSaving = false;
        String? errorMsg;

        return StatefulBuilder(
          builder: (context, setModalState) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Container(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // عنوان
                  Text(
                    'Edit Personal Information',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryTeal,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Full Name
                  const Text(
                    'Full Name',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textGray,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFB),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Enter full name',
                        hintStyle: TextStyle(color: AppColors.textGray),
                      ),
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Phone Number
                  const Text(
                    'Phone Number',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textGray,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFB),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: phoneController,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: '05XXXXXXXX',
                        hintStyle: TextStyle(color: AppColors.textGray),
                      ),
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),

                  // Error Message
                  if (errorMsg != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      errorMsg!,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 13,
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final name = nameController.text.trim();
                                  final phone = phoneController.text.trim();

                                  // Validation
                                  if (name.isEmpty) {
                                    setModalState(() =>
                                        errorMsg = 'Please enter your name');
                                    return;
                                  }
                                  if (phone.isEmpty) {
                                    setModalState(() =>
                                        errorMsg = 'Please enter your phone number');
                                    return;
                                  }
                                  if (phone.length < 10) {
                                    setModalState(() =>
                                        errorMsg = 'Phone number must be at least 10 digits');
                                    return;
                                  }

                                  setModalState(() {
                                    isSaving = true;
                                    errorMsg = null;
                                  });

                                  try {
                                    final uid = FirebaseAuth
                                        .instance.currentUser?.uid;
                                    if (uid == null) return;

                                    // ── الحفظ في Firestore ──
                                    await FirebaseFirestore.instance
                                        .collection('users')
                                        .doc(uid)
                                        .update({
                                      'fullName': name,
                                      'phone': phone,
                                    });

                                    // ── تحديث الـ UI ──
                                    if (mounted) {
                                      setState(() {
                                        _userData = {
                                          ..._userData ?? {},
                                          'fullName': name,
                                          'phone': phone,
                                        };
                                      });
                                    }

                                    if (context.mounted) {
                                      Navigator.pop(context);
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              'Profile updated successfully'),
                                          backgroundColor: Color(0xFF27AE60),
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    setModalState(() {
                                      isSaving = false;
                                      errorMsg =
                                          'Failed to update. Please try again';
                                    });
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryTeal,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: isSaving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'Save Changes',
                                  style: TextStyle(color: Colors.white),
                                ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = _userData?['fullName'] as String? ?? 'User';
    final email = _userData?['email'] as String? ?? '';
    final natId = _userData?['nationalId'] as String? ?? '—';
    final phone = _userData?['phone'] as String? ?? '—';
    final bloodType = _userData?['bloodType'] as String? ?? '—';
    final allergies =
        (_userData?['allergies'] as List?)?.join(', ') ?? 'None';
    final chronic =
        (_userData?['chronicDiseases'] as List?)?.join(', ') ?? 'None';

    String dob = '—';
    final dobRaw = _userData?['dateOfBirth'];
    if (dobRaw != null) {
      final dobDate = dobRaw is DateTime
          ? dobRaw
          : (dobRaw as dynamic).toDate() as DateTime;
      dob = '${dobDate.day}/${dobDate.month}/${dobDate.year}';
    }

    final gender = _userData?['gender'] as String? ?? '—';
    final emergency = _userData?['emergencyContact'] as Map?;
    final emergencyName = emergency?['name'] as String? ?? '—';
    final emergencyPhone = emergency?['phone'] as String? ?? '—';

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: _loadingUser
          ? const Center(
              child:
                  CircularProgressIndicator(color: AppColors.primaryTeal))
          : CustomScrollView(
              slivers: [
                // ── Header ──────────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.only(
                      top: MediaQuery.of(context).padding.top + 16,
                      left: 24,
                      right: 24,
                      bottom: 48,
                    ),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.primaryTeal,
                          Color(0xFF056880),
                        ],
                      ),
                      borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(32)),
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        const CircleAvatar(
                          radius: 40,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.person,
                              size: 48, color: AppColors.primaryTeal),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          name,
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          email,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            color: Colors.white.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Body ────────────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [

                        // Personal Information
                        _ProfileCard(
                          icon: Icons.person_outline,
                          title: 'Personal Information',
                          trailing: TextButton(
                            onPressed: _showEditPersonalInfo, // ← هنا
                            child: const Text('Edit',
                                style: TextStyle(
                                    color: AppColors.primaryTeal)),
                          ),
                          children: [
                            _InfoRow(label: 'Full name', value: name),
                            _InfoRow(label: 'National ID', value: natId),
                            _InfoRow(label: 'Date of birth', value: dob),
                            _InfoRow(label: 'Gender', value: gender),
                            _InfoRow(label: 'Phone', value: phone),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Medical Profile
                        _ProfileCard(
                          icon: Icons.medical_services_outlined,
                          title: 'Medical Profile',
                          trailing: ElevatedButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => MedicalProfilePage()),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryTeal,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('View Full Profile'),
                          ),
                          children: [
                            _InfoRow(
                                label: 'Blood type', value: bloodType),
                            _InfoRow(
                                label: 'Allergies', value: allergies),
                            _InfoRow(
                                label: 'Chronic diseases', value: chronic),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Emergency Contact
                        _ProfileCard(
                          icon: Icons.phone_outlined,
                          title: 'Emergency Contact',
                          trailing: TextButton(
                            onPressed: () {},
                            child: const Text('Add Contact',
                                style: TextStyle(
                                    color: AppColors.primaryTeal)),
                          ),
                          children: emergency != null
                              ? [
                                  _InfoRow(
                                      label: 'Name',
                                      value: emergencyName),
                                  _InfoRow(
                                      label: 'Phone',
                                      value: emergencyPhone),
                                ]
                              : [
                                  const _InfoRow(
                                      label: '—',
                                      value: 'No contact added'),
                                ],
                        ),
                        const SizedBox(height: 24),

                        // Settings
                        Text(
                          'Settings',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 8),

                        _SettingsTile(
                          icon: Icons.language,
                          title: 'Language',
                          subtitle: 'English / العربية',
                          trailing: Switch(
                            value: false,
                            onChanged: (_) {},
                          ),
                        ),

                        _SettingsTile(
                          icon: Icons.notifications_outlined,
                          title: 'Notifications',
                          trailing: _loadingNotifSetting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.primaryTeal,
                                  ),
                                )
                              : Switch(
                                  value: _notificationsEnabled,
                                  activeColor: AppColors.primaryTeal,
                                  onChanged: (val) async {
                                    setState(() =>
                                        _notificationsEnabled = val);
                                    await NotificationService
                                        .setNotificationsEnabled(val);
                                  },
                                ),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const NotificationPage()),
                          ),
                        ),

                        _SettingsTile(
                          icon: Icons.privacy_tip_outlined,
                          title: 'Privacy Policy',
                          trailing: const Icon(Icons.arrow_forward_ios,
                              size: 14),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen())),
                        ),
                        _SettingsTile(
                          icon: Icons.description_outlined,
                          title: 'Terms of Service',
                          trailing: const Icon(Icons.arrow_forward_ios,
                              size: 14),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen())),
                        ),
                        _SettingsTile(
                          icon: Icons.help_outline,
                          title: 'Help & Support',
                          trailing: const Icon(Icons.arrow_forward_ios,
                              size: 14),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpSupportScreen())),
                        ),
                        _SettingsTile(
                          icon: Icons.info_outline,
                          title: 'App Version',
                          subtitle: '1.0.0',
                          trailing: const SizedBox.shrink(),
                        ),
                        const SizedBox(height: 32),

                        // Logout
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: OutlinedButton(
                            onPressed: _logout,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side:
                                  const BorderSide(color: AppColors.error),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text('Logout'),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

// ── Reusable Widgets ──────────────────────────────────────────────────────────

class _ProfileCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;
  final Widget trailing;

  const _ProfileCard({
    required this.icon,
    required this.title,
    required this.children,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primaryTeal, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              trailing,
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                  fontSize: 14, color: AppColors.textGray),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textDark,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppColors.primaryTeal, size: 22),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppColors.textDark,
        ),
      ),
      subtitle: subtitle != null
          ? Text(subtitle!,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textGray))
          : null,
      trailing: trailing,
    );
  }
}