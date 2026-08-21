class Dimension {
  final String name;
  final int score;
  final int max;
  final String feedback;
  Dimension({required this.name, required this.score, required this.max,
      required this.feedback});

  factory Dimension.fromJson(Map<String, dynamic> j) => Dimension(
        name: j['name']?.toString() ?? '',
        score: (j['score'] as num?)?.round() ?? 0,
        max: (j['max'] as num?)?.round() ?? 0,
        feedback: j['feedback']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() =>
      {'name': name, 'score': score, 'max': max, 'feedback': feedback};
}

class RedFlag {
  final String severity; // dealbreaker | warning | minor
  final String issue;
  final String fix;
  RedFlag({required this.severity, required this.issue, required this.fix});

  factory RedFlag.fromJson(Map<String, dynamic> j) => RedFlag(
        severity: j['severity']?.toString() ?? 'minor',
        issue: j['issue']?.toString() ?? '',
        fix: j['fix']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() =>
      {'severity': severity, 'issue': issue, 'fix': fix};
}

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
  final String firstImpression;
  final List<Dimension> dimensions;
  final List<RedFlag> redFlags;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<SectionFeedback> sections;
  final List<String> questions;
  final String resumeText;
  final Map<String, String> profile;

  /// Present only when the user supplied a job description at upload time.
  final Map<String, dynamic>? jobMatch;

  ResumeReview({
    required this.score,
    required this.summary,
    this.firstImpression = '',
    this.dimensions = const [],
    this.redFlags = const [],
    required this.strengths,
    required this.weaknesses,
    required this.sections,
    required this.questions,
    required this.resumeText,
    required this.profile,
    this.jobMatch,
  });

  factory ResumeReview.fromJson(Map<String, dynamic> json,
      String resumeText, Map<String, String> profile) {
    final review = json;
    List<String> strs(String key) =>
        (review[key] as List? ?? []).map((e) => e.toString()).toList();
    return ResumeReview(
      score: (review['score'] as num?)?.round() ?? 0,
      summary: review['summary']?.toString() ?? '',
      firstImpression: review['first_impression']?.toString() ?? '',
      dimensions: (review['dimensions'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(Dimension.fromJson)
          .toList(),
      redFlags: (review['red_flags'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(RedFlag.fromJson)
          .toList(),
      strengths: strs('strengths'),
      weaknesses: strs('weaknesses'),
      sections: (review['sections'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(SectionFeedback.fromJson)
          .toList(),
      questions: strs('questions'),
      resumeText: resumeText,
      profile: profile,
      jobMatch: review['job_match'] as Map<String, dynamic>?,
    );
  }

  /// For saving inside a Session.
  Map<String, dynamic> toStored() => {
        'score': score,
        'summary': summary,
        'first_impression': firstImpression,
        'dimensions': dimensions.map((d) => d.toJson()).toList(),
        'red_flags': redFlags.map((r) => r.toJson()).toList(),
        'strengths': strengths,
        'weaknesses': weaknesses,
        'sections': sections.map((s) => s.toJson()).toList(),
        'questions': questions,
        'resume_text': resumeText,
        'profile': profile,
        'job_match': jobMatch,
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
