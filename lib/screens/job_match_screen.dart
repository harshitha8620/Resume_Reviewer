import 'package:flutter/material.dart';

import '../main.dart';
import '../models/review.dart';
import '../services/api_service.dart';
import '../widgets/robot_avatar.dart';

/// Paste a job description → get a match score, keyword gaps, and edits.
class JobMatchScreen extends StatefulWidget {
  final ResumeReview review;
  const JobMatchScreen({super.key, required this.review});

  @override
  State<JobMatchScreen> createState() => _JobMatchScreenState();
}

class _JobMatchScreenState extends State<JobMatchScreen> {
  final _jdController = TextEditingController();
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  Future<void> _check() async {
    final jd = _jdController.text.trim();
    if (jd.length < 50) {
      setState(() => _error =
          'Paste the full job description (at least a few lines) 🙂');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await ApiService.jobMatch(
          review: widget.review, jobDescription: jd);
      if (mounted) setState(() => _result = result);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final score = (r?['match_score'] as num?)?.round() ?? 0;
    final scoreColor = score >= 75
        ? AppColors.good
        : (score >= 50 ? AppColors.signal : AppColors.bad);
    return Scaffold(
      appBar: AppBar(
          title: const Text('Job Match',
              style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (r == null) ...[
            Row(
              children: [
                RobotAvatar(
                    size: 56,
                    expression: _busy
                        ? RobotExpression.thinking
                        : RobotExpression.happy),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Found a job you like? Paste the job description below '
                    'and I\'ll check how well your resume matches it — and '
                    'what\'s missing.',
                    style: TextStyle(color: AppColors.inkSoft, height: 1.4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _jdController,
              minLines: 8,
              maxLines: 16,
              decoration: const InputDecoration(
                  hintText: 'Paste the job description here…'),
            ),
            const SizedBox(height: 12),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(_error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.bad)),
              ),
            FilledButton.icon(
              onPressed: _busy ? null : _check,
              icon: const Icon(Icons.compare_arrows),
              label: Text(_busy ? 'Comparing…' : 'Check my match'),
            ),
            if (_busy) ...[
              const SizedBox(height: 14),
              LinearProgressIndicator(
                  color: AppColors.signal,
                  backgroundColor: AppColors.track),
            ],
          ] else ...[
            // ---------- result ----------
            Center(
              child: SizedBox(
                width: 130,
                height: 130,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: score / 100,
                      strokeWidth: 9,
                      color: scoreColor,
                      backgroundColor: AppColors.track,
                      strokeCap: StrokeCap.round,
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('$score%',
                              style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink)),
                          Text('match',
                              style: TextStyle(
                                  color: AppColors.inkSoft,
                                  fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _box(Text(r['verdict']?.toString() ?? '',
                style: const TextStyle(height: 1.4))),
            const SizedBox(height: 12),
            _keywords('✅ Already on your resume',
                r['present_keywords'], AppColors.good),
            const SizedBox(height: 12),
            _keywords('🚫 Missing from your resume',
                r['missing_keywords'], AppColors.bad),
            const SizedBox(height: 12),
            _box(Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('How to raise your match',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                ...((r['suggestions'] as List? ?? []).map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.arrow_right,
                              size: 20, color: AppColors.signal),
                          const SizedBox(width: 6),
                          Expanded(
                              child: Text(s.toString(),
                                  style: TextStyle(
                                      color: AppColors.inkSoft,
                                      height: 1.35))),
                        ],
                      ),
                    ))),
              ],
            )),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _result = null;
                _jdController.clear();
              }),
              icon: const Icon(Icons.refresh),
              label: const Text('Try another job description'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _box(Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.ink.withOpacity(0.06)),
        ),
        child: child,
      );

  Widget _keywords(String title, dynamic list, Color color) {
    final items =
        (list as List? ?? []).map((e) => e.toString()).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return _box(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: items
              .map((k) => Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: color.withOpacity(0.4)),
                    ),
                    child: Text(k,
                        style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w600,
                            fontSize: 13)),
                  ))
              .toList(),
        ),
      ],
    ));
  }
}
