import 'package:flutter/material.dart';

import '../main.dart';
import '../models/session.dart';
import '../services/theme_service.dart';
import '../widgets/robot_avatar.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _clearChats() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all chats?'),
        content: const Text(
            'This deletes every saved conversation on this phone. '
            'Remi will miss them… but a fresh start can be nice too. 🙂'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep them')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Delete all',
                  style: TextStyle(color: AppColors.bad))),
        ],
      ),
    );
    if (sure == true) {
      await SessionStore.save([]);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'All chats cleared. Head back and start a fresh one!')));
      }
    }
  }

  Widget _card(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.ink.withOpacity(0.06)),
      ),
      child: Column(children: children),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Settings',
              style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Appearance',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.inkSoft)),
          const SizedBox(height: 8),
          _card([
            ValueListenableBuilder<bool>(
              valueListenable: ThemeService.isDark,
              builder: (context, dark, _) => SwitchListTile(
                secondary: Icon(
                    dark ? Icons.dark_mode : Icons.light_mode,
                    color: AppColors.inkSoft),
                title: const Text('Dark mode',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(dark
                    ? 'Easy on the eyes 🌙'
                    : 'Bright and sunny ☀️'),
                value: dark,
                activeColor: AppColors.signal,
                onChanged: (v) => ThemeService.set(v),
              ),
            ),
          ]),
          const SizedBox(height: 20),
          Text('Data',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.inkSoft)),
          const SizedBox(height: 8),
          _card([
            ListTile(
              leading:
                  Icon(Icons.delete_sweep_outlined, color: AppColors.bad),
              title: const Text('Clear all chats',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text(
                  'Deletes every saved conversation on this phone'),
              onTap: _clearChats,
            ),
          ]),
          const SizedBox(height: 20),
          Text('About',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.inkSoft)),
          const SizedBox(height: 8),
          _card([
            ListTile(
              leading: const Padding(
                padding: EdgeInsets.only(top: 2),
                child: RobotAvatar(
                    size: 36, expression: RobotExpression.happy),
              ),
              title: const Text('Resume Reviewer',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text(
                  'Version 1.0 — made with ❤️ and one very hard-working '
                  'robot named Remi.'),
            ),
          ]),
        ],
      ),
    );
  }
}
