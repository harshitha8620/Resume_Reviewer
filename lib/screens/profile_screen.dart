import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:flutter/material.dart';

import '../main.dart';
import '../services/auth_service.dart';
import '../widgets/robot_avatar.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, String> _attrs = {};
  bool _loading = true;
  bool _editing = false;
  bool _saving = false;
  String? _message;
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await Amplify.Auth.fetchUserAttributes();
      final map = <String, String>{};
      for (final a in list) {
        map[a.userAttributeKey.key] = a.value;
      }
      if (mounted) {
        setState(() {
          _attrs = map;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _startEdit() {
    _nameCtrl.text = _attrs['name'] ?? '';
    _phoneCtrl.text = _attrs['phone_number'] ?? '';
    setState(() {
      _editing = true;
      _message = null;
    });
  }

  String? _phoneE164(String raw) {
    final phone = raw.trim();
    if (phone.isEmpty) return '';
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10 || digits.length > 15) return null; // invalid
    if (phone.startsWith('+')) return '+$digits';
    if (digits.length == 10) return '+1$digits';
    return '+$digits';
  }

  Future<void> _saveEdit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _message = 'Your name can\'t be empty 🙂');
      return;
    }
    final phone = _phoneE164(_phoneCtrl.text);
    if (phone == null) {
      setState(() => _message =
          'That contact number looks off — use 10 to 15 digits, or '
          'leave it empty.');
      return;
    }
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      await AuthService.updateProfile(
          fullName: name, phone: phone.isEmpty ? null : phone);
      await _load();
      if (mounted) {
        setState(() {
          _editing = false;
          _message = 'Saved! Looking good ✨';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _message = 'Couldn\'t save: $e');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _signOut() async {
    await AuthService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false);
  }

  Widget _row(IconData icon, String label, String? value) {
    final has = value != null && value.isNotEmpty;
    return ListTile(
      leading: Icon(icon, color: AppColors.inkSoft),
      title: Text(label,
          style: TextStyle(fontSize: 12, color: AppColors.inkSoft)),
      subtitle: Text(
        has ? value : 'Not added yet — tap ✏️ to add',
        style: TextStyle(
            fontSize: 16,
            color: has ? AppColors.ink : AppColors.inkSoft,
            fontWeight: has ? FontWeight.w600 : FontWeight.w400),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile',
            style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          if (!_loading && !_editing)
            IconButton(
              tooltip: 'Edit profile',
              onPressed: _startEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Center(
                    child: RobotAvatar(
                        size: 80, expression: RobotExpression.happy)),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    _attrs['name']?.isNotEmpty == true
                        ? _attrs['name']!
                        : 'Hey there! 👋',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 16),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(_message!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: _message!.startsWith('Saved')
                                ? AppColors.good
                                : AppColors.bad)),
                  ),
                if (_editing) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: AppColors.ink.withOpacity(0.06)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Full name',
                            style: TextStyle(
                                fontSize: 12,
                                color: AppColors.inkSoft)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _nameCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                              hintText: 'Your full name'),
                        ),
                        const SizedBox(height: 14),
                        Text('Contact number (optional)',
                            style: TextStyle(
                                fontSize: 12,
                                color: AppColors.inkSoft)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                              hintText: 'e.g. 405 555 0134'),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _saving
                                    ? null
                                    : () => setState(
                                        () => _editing = false),
                                child: const Text('Cancel'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                onPressed: _saving ? null : _saveEdit,
                                child: _saving
                                    ? SizedBox(
                                        height: 20,
                                        width: 20,
                                        child:
                                            CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color:
                                                    AppColors.onInk))
                                    : const Text('Save'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: AppColors.ink.withOpacity(0.06)),
                    ),
                    child: Column(
                      children: [
                        _row(Icons.person_outline, 'Full name',
                            _attrs['name']),
                        const Divider(height: 1, indent: 56),
                        _row(Icons.email_outlined, 'Email',
                            _attrs['email']),
                        const Divider(height: 1, indent: 56),
                        _row(Icons.phone_outlined, 'Contact number',
                            _attrs['phone_number']),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: _signOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.bad,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
    );
  }
}
