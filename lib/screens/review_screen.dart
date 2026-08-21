import 'package:flutter/material.dart';

import '../main.dart';
import '../models/review.dart';
import 'improve_screen.dart';

class ReviewScreen extends StatelessWidget {
  final ResumeReview review;
  const ReviewScreen({super.key, required this.review});

  Color get _scoreColor {
    if (review.score >= 75) return AppColors.good;
    if (review.score >= 50) return AppColors.signal;
    return AppColors.bad;
  }

  bool get _hasNewData => review.dimensions.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final tabs = <Tab>[
      const Tab(text: 'Overview'),
      if (_hasNewData) const Tab(text: 'Breakdown'),
      if (_hasNewData) const Tab(text: 'Red flags'),
      if (review.jobMatch != null) const Tab(text: 'Job match'),
      const Tab(text: 'Sections'),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Your review',
              style: TextStyle(fontWeight: FontWeight.w700)),
          bottom: TabBar(
            tabs: tabs,
            labelColor: AppColors.ink,
            unselectedLabelColor: AppColors.inkSoft,
            indicatorColor: AppColors.signal,
            labelStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: TabBarView(
          children: [
            _OverviewTab(review: review, scoreColor: _scoreColor),
            if (_hasNewData) _BreakdownTab(review: review),
            if (_hasNewData) _RedFlagsTab(review: review),
            if (review.jobMatch != null)
              _JobMatchTab(match: review.jobMatch!),
            _SectionsTab(review: review),
          ],
        ),
        floatingActionButtonLocation:
            FloatingActionButtonLocation.centerFloat,
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.ink,
          foregroundColor: AppColors.onInk,
          icon: const Icon(Icons.auto_fix_high),
          label: const Text('Improve my bullets'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ImproveScreen(review: review))),
        ),
      ),
    );
  }
}

// ---------------- Overview ----------------

class _OverviewTab extends StatelessWidget {
  final ResumeReview review;
  final Color scoreColor;
  const _OverviewTab({required this.review, required this.scoreColor});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
      children: [
        Center(
          child: SizedBox(
            width: 150,
            height: 150,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: review.score / 100,
                  strokeWidth: 10,
                  color: scoreColor,
                  backgroundColor: AppColors.track,
                  strokeCap: StrokeCap.round,
                ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${review.score}',
                          style: Theme.of(context)
                              .textTheme
                              .displaySmall
                              ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink)),
                      Text('out of 100',
                          style: TextStyle(
                              color: AppColors.inkSoft, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (review.firstImpression.isNotEmpty) ...[
          _CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.visibility_outlined,
                      size: 20, color: AppColors.signal),
                  const SizedBox(width: 8),
                  const Text('Recruiter\'s first 7 seconds',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 8),
                Text(review.firstImpression,
                    style: TextStyle(color: AppColors.inkSoft, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        _CardBox(child: Text(review.summary)),
        const SizedBox(height: 12),
        _ListCard(
            title: 'Strengths',
            icon: Icons.check_circle_outline,
            color: AppColors.good,
            items: review.strengths),
        const SizedBox(height: 12),
        _ListCard(
            title: 'Weaknesses',
            icon: Icons.error_outline,
            color: AppColors.bad,
            items: review.weaknesses),
      ],
    );
  }
}

// ---------------- Breakdown ----------------

class _BreakdownTab extends StatelessWidget {
  final ResumeReview review;
  const _BreakdownTab({required this.review});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
      children: [
        Text(
          'Your score is the sum of 7 things recruiters actually judge. '
          'Here\'s where your points come from — and where to win more:',
          style: TextStyle(color: AppColors.inkSoft, height: 1.4),
        ),
        const SizedBox(height: 16),
        ...review.dimensions.map((d) {
          final pct = d.max == 0 ? 0.0 : d.score / d.max;
          final color = pct >= 0.75
              ? AppColors.good
              : (pct >= 0.5 ? AppColors.signal : AppColors.bad);
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _CardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(d.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700)),
                      ),
                      Text('${d.score}/${d.max}',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, color: color)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 8,
                      color: color,
                      backgroundColor: AppColors.track,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(d.feedback,
                      style: TextStyle(
                          color: AppColors.inkSoft, height: 1.35)),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

// ---------------- Red flags ----------------

class _RedFlagsTab extends StatelessWidget {
  final ResumeReview review;
  const _RedFlagsTab({required this.review});

  ({Color color, IconData icon, String label}) _style(String sev) {
    switch (sev) {
      case 'dealbreaker':
        return (color: AppColors.bad, icon: Icons.dangerous_outlined,
                label: 'Dealbreaker');
      case 'warning':
        return (color: AppColors.signal, icon: Icons.warning_amber_outlined,
                label: 'Warning');
      default:
        return (color: AppColors.inkSoft, icon: Icons.info_outline,
                label: 'Minor');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (review.redFlags.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.celebration_outlined,
                  size: 56, color: AppColors.good),
              const SizedBox(height: 12),
              const Text('No red flags found!',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 18)),
              const SizedBox(height: 6),
              Text('Recruiters won\'t find dealbreakers here. Nice. 🎉',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.inkSoft)),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
      children: review.redFlags.map((f) {
        final s = _style(f.severity);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _CardBox(
            borderColor: s.color.withOpacity(0.5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(s.icon, size: 20, color: s.color),
                  const SizedBox(width: 8),
                  Text(s.label,
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: s.color)),
                ]),
                const SizedBox(height: 8),
                Text(f.issue,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, height: 1.35)),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.build_outlined,
                        size: 16, color: AppColors.inkSoft),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(f.fix,
                          style: TextStyle(
                              color: AppColors.inkSoft, height: 1.35)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ---------------- Sections ----------------

class _SectionsTab extends StatelessWidget {
  final ResumeReview review;
  const _SectionsTab({required this.review});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
      children: review.sections
          .map((s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _CardBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(s.feedback,
                          style: TextStyle(
                              color: AppColors.inkSoft, height: 1.35)),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }
}

// ---------------- shared ----------------

class _CardBox extends StatelessWidget {
  final Widget child;
  final Color? borderColor;
  const _CardBox({required this.child, this.borderColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: borderColor ?? AppColors.ink.withOpacity(0.06)),
      ),
      child: child,
    );
  }
}

class _ListCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<String> items;
  const _ListCard(
      {required this.title,
      required this.icon,
      required this.color,
      required this.items});

  @override
  Widget build(BuildContext context) {
    return _CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Text(title,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 10),
          ...items.map((i) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                              color: color, shape: BoxShape.circle)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(i,
                            style:
                                TextStyle(color: AppColors.inkSoft))),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}


// ---------------- Job match (from upload-time JD) ----------------

class _JobMatchTab extends StatelessWidget {
  final Map<String, dynamic> match;
  const _JobMatchTab({required this.match});

  @override
  Widget build(BuildContext context) {
    final score = (match['match_score'] as num?)?.round() ?? 0;
    final color = score >= 75
        ? AppColors.good
        : (score >= 50 ? AppColors.signal : AppColors.bad);
    List<String> items(String key) =>
        (match[key] as List? ?? []).map((e) => e.toString()).toList();

    Widget chips(String title, List<String> list, Color c) {
      if (list.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _CardBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: list
                    .map((k) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: c.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                            border:
                                Border.all(color: c.withOpacity(0.4)),
                          ),
                          child: Text(k,
                              style: TextStyle(
                                  color: c,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13)),
                        ))
                    .toList(),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
      children: [
        Center(
          child: SizedBox(
            width: 120,
            height: 120,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: score / 100,
                  strokeWidth: 9,
                  color: color,
                  backgroundColor: AppColors.track,
                  strokeCap: StrokeCap.round,
                ),
                Center(
                  child: Text('$score%',
                      style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _CardBox(
            child: Text(match['verdict']?.toString() ?? '',
                style: const TextStyle(height: 1.4))),
        const SizedBox(height: 12),
        chips('\u2705 Already on your resume',
            items('present_keywords'), AppColors.good),
        chips('\u{1F6AB} Missing from your resume',
            items('missing_keywords'), AppColors.bad),
        _CardBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('How to raise your match',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              ...items('suggestions').map((s) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.arrow_right,
                            size: 20, color: AppColors.signal),
                        const SizedBox(width: 6),
                        Expanded(
                            child: Text(s,
                                style: TextStyle(
                                    color: AppColors.inkSoft,
                                    height: 1.35))),
                      ],
                    ),
                  )),
            ],
          ),
        ),
      ],
    );
  }
}
