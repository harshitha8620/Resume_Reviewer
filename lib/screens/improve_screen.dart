import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart';
import '../models/review.dart';
import '../services/api_service.dart';
import '../widgets/robot_avatar.dart';
import '../widgets/typing_dots.dart';

/// AI rewrites the 5 weakest bullet points, with copy buttons.
class ImproveScreen extends StatefulWidget {
  final ResumeReview review;
  const ImproveScreen({super.key, required this.review});

  @override
  State<ImproveScreen> createState() => _ImproveScreenState();
}

class _ImproveScreenState extends State<ImproveScreen> {
  List<Map<String, dynamic>>? _rewrites;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _rewrites = null;
      _error = null;
    });
    try {
      final r = await ApiService.improve(review: widget.review);
      if (mounted) setState(() => _rewrites = r);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Copied! Paste it into your resume ✂️'),
        duration: Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Improve my bullets',
              style: TextStyle(fontWeight: FontWeight.w700))),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.bad)),
                    const SizedBox(height: 12),
                    FilledButton(
                        onPressed: _load, child: const Text('Try again')),
                  ],
                ),
              ),
            )
          : _rewrites == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const RobotAvatar(
                          size: 72,
                          expression: RobotExpression.thinking),
                      const SizedBox(height: 16),
                      const TypingDots(),
                      const SizedBox(height: 12),
                      Text(
                          'Finding your weakest lines and\nmaking them shine…',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.inkSoft)),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      'I picked the ${_rewrites!.length} lines holding your '
                      'resume back and rewrote them. Numbers in [brackets] '
                      'are for you to fill in — never guess, real numbers '
                      'only! Tap 📋 to copy.',
                      style:
                          TextStyle(color: AppColors.inkSoft, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    ..._rewrites!.map((r) {
                      final original = r['original']?.toString() ?? '';
                      final improved = r['improved']?.toString() ?? '';
                      final why = r['why']?.toString() ?? '';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Container(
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
                              Text('BEFORE',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.bad,
                                      letterSpacing: 1)),
                              const SizedBox(height: 4),
                              Text(original,
                                  style: TextStyle(
                                      color: AppColors.inkSoft,
                                      decoration:
                                          TextDecoration.lineThrough,
                                      decorationColor: AppColors.inkSoft,
                                      height: 1.35)),
                              const SizedBox(height: 12),
                              Text('AFTER',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.good,
                                      letterSpacing: 1)),
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(improved,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            height: 1.35)),
                                  ),
                                  IconButton(
                                    tooltip: 'Copy',
                                    icon: const Icon(Icons.copy, size: 20),
                                    color: AppColors.signal,
                                    onPressed: () => _copy(improved),
                                  ),
                                ],
                              ),
                              if (why.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.lightbulb_outline,
                                        size: 16,
                                        color: AppColors.signal),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(why,
                                          style: TextStyle(
                                              color: AppColors.inkSoft,
                                              fontSize: 13,
                                              height: 1.3)),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
    );
  }
}
