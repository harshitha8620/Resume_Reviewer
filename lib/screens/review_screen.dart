import 'package:flutter/material.dart';

import '../main.dart';
import '../models/review.dart';

class ReviewScreen extends StatelessWidget {
  final ResumeReview review;
  const ReviewScreen({super.key, required this.review});

  Color get _scoreColor {
    if (review.score >= 75) return AppColors.good;
    if (review.score >= 50) return AppColors.signal;
    return AppColors.bad;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Your review',
              style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          // Score dial — the one loud element on the page.
          Center(
            child: SizedBox(
              width: 150,
              height: 150,
              child: Stack(
                fit: StackFit.expand,
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: review.score / 100,
                    strokeWidth: 10,
                    color: _scoreColor,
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
          _Card(child: Text(review.summary)),
          const SizedBox(height: 16),
          _ListCard(
            title: 'Strengths',
            icon: Icons.check_circle_outline,
            color: AppColors.good,
            items: review.strengths,
          ),
          const SizedBox(height: 16),
          _ListCard(
            title: 'Weaknesses',
            icon: Icons.error_outline,
            color: AppColors.bad,
            items: review.weaknesses,
          ),
          const SizedBox(height: 16),
          Text('Section by section',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ...review.sections.map((s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(s.feedback,
                          style: TextStyle(
                              color: AppColors.inkSoft)),
                    ],
                  ),
                ),
              )),
        ],
      ),
      floatingActionButtonLocation:
          FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.onInk,
        icon: const Icon(Icons.chat_bubble_outline),
        label: const Text('Back to chat'),
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.ink.withOpacity(0.06)),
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
    return _Card(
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
                            style: TextStyle(
                                color: AppColors.inkSoft))),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}
