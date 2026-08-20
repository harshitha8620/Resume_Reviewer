class SectionFeedback {
  final String title;
  final String feedback;
  SectionFeedback({required this.title, required this.feedback});

  factory SectionFeedback.fromJson(Map<String, dynamic> json) =>
      SectionFeedback(
        title: json['title']?.toString() ?? 'Section',
        feedback: json['feedback']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {'title': title, 'feedback': feedback};
}

class ResumeReview {
  final int score;
  final String summary;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<SectionFeedback> sections;
  final List<String> questions;
  final String resumeText;
  final Map<String, String> profile;

  ResumeReview({
    required this.score,
    required this.summary,
    required this.strengths,
    required this.weaknesses,
    required this.sections,
    required this.questions,
    required this.resumeText,
    required this.profile,
  });

  factory ResumeReview.fromJson(Map<String, dynamic> json,
      String resumeText, Map<String, String> profile) {
    final review = json;
    List<String> strs(String key) =>
        (review[key] as List? ?? []).map((e) => e.toString()).toList();
    return ResumeReview(
      score: (review['score'] as num?)?.round() ?? 0,
      summary: review['summary']?.toString() ?? '',
      strengths: strs('strengths'),
      weaknesses: strs('weaknesses'),
      sections: (review['sections'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(SectionFeedback.fromJson)
          .toList(),
      questions: strs('questions'),
      resumeText: resumeText,
      profile: profile,
    );
  }

  /// For saving inside a Session.
  Map<String, dynamic> toStored() => {
        'score': score,
        'summary': summary,
        'strengths': strengths,
        'weaknesses': weaknesses,
        'sections': sections.map((s) => s.toJson()).toList(),
        'questions': questions,
        'resume_text': resumeText,
        'profile': profile,
      };

  factory ResumeReview.fromStored(Map<String, dynamic> j) =>
      ResumeReview.fromJson(
        j,
        j['resume_text']?.toString() ?? '',
        Map<String, String>.from(
            (j['profile'] as Map?)?.map((k, v) =>
                    MapEntry(k.toString(), v.toString())) ??
                {}),
      );
}
