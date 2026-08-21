import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart';
import '../models/review.dart';
import '../models/session.dart';
import '../services/api_service.dart';
import '../widgets/robot_avatar.dart';
import '../widgets/typing_dots.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'job_match_screen.dart';
import 'review_screen.dart';

/// The main screen: a Claude-style shell with a sidebar (drawer) of saved
/// chats + "New chat", and one continuous conversation per session:
/// intake questions -> review card -> coaching chat, all persisted.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();

  List<Session> _sessions = [];
  Session? _current;
  bool _loading = true;

  bool _typing = false;
  bool _reviewing = false;
  String? _error;
  RobotExpression _mood = RobotExpression.wave;

  final Set<String> _selectedEmployment = {};
  static const _employmentOptions = [
    'Full-time', 'Part-time', 'Contract', 'Internship', 'Open to anything'
  ];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final loaded = await SessionStore.load();
    setState(() {
      _sessions = loaded;
      _current = loaded.isNotEmpty ? loaded.first : _newSessionObj();
      if (loaded.isEmpty) _sessions.insert(0, _current!);
      _loading = false;
    });
    _save();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _mood == RobotExpression.wave) {
        setState(() => _mood = RobotExpression.happy);
      }
    });
  }

  Session _newSessionObj() => Session.fresh();

  void _save() => SessionStore.save(_sessions);

  void _newChat() {
    final s = _newSessionObj();
    setState(() {
      _sessions.insert(0, s);
      _current = s;
      _selectedEmployment.clear();
      _error = null;
    });
    _save();
    Navigator.of(context).pop(); // close drawer
    _scrollDown();
  }

  void _openSession(Session s) {
    setState(() {
      _current = s;
      _selectedEmployment.clear();
      _error = null;
    });
    Navigator.of(context).pop();
    _scrollDown();
  }

  void _deleteSession(Session s) {
    setState(() {
      _sessions.remove(s);
      if (_current == s) {
        _current = _sessions.isNotEmpty ? _sessions.first : _newSessionObj();
        if (_sessions.isEmpty) _sessions.insert(0, _current!);
      }
    });
    _save();
  }

  Future<void> _remiSays(String text, {String kind = 'text'}) async {
    setState(() {
      _typing = true;
      _mood = RobotExpression.thinking;
    });
    _scrollDown();
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() {
      _typing = false;
      _current!.messages.add(ChatMessage('assistant', text, kind: kind));
      _mood = RobotExpression.happy;
    });
    _save();
    _scrollDown();
  }

  Future<void> _send() async {
    final s = _current;
    if (s == null) return;
    final text = _controller.text.trim();
    if (text.isEmpty || _typing || _reviewing) return;
    _controller.clear();
    setState(() {
      s.messages.add(ChatMessage('user', text));
      _error = null;
    });
    _save();
    _scrollDown();

    switch (s.stage) {
      case 'askRole':
        s.targetRole = text;
        s.title = text.length > 28 ? '${text.substring(0, 28)}…' : text;
        s.stage = 'askEmployment';
        await _remiSays(
            'Nice — ${s.targetRole}! 🎯\n\nWhat kind of employment are you '
            'looking for? Tap all that apply below, then hit Done.');
      case 'askEmployment':
        _selectedEmployment.add(text);
        await _finishEmployment();
      case 'askJd':
        final lower = text.toLowerCase();
        if (text.length >= 80) {
          s.jobDescription = text;
          s.stage = 'askUpload';
          _save();
          await _remiSays(
              'Perfect, got the job description! 📋\n\nNow tap the 📎 '
              'paperclip and upload your resume — I\'ll review it for '
              '${s.targetRole} AND show you how well it matches this '
              'exact job.');
        } else if (lower.contains('no') || lower.contains('skip') ||
            lower.contains('just review')) {
          s.stage = 'askUpload';
          _save();
          await _remiSays(
              'No problem! ✨ Tap the 📎 paperclip and upload your '
              'resume (PDF or Word) — I\'ll review it for ${s.targetRole}.');
        } else {
          await _remiSays(
              'Hmm, that looks a bit short for a job description 🤔 — '
              'paste the full posting, or tap "Just review my resume" '
              'below.');
        }
      case 'askUpload':
        await _remiSays(
            'Tap the 📎 paperclip on the left of the text box to upload '
            'your resume (PDF or Word) — then I\'ll review it!');
      case 'coaching':
        if (s.jobsPrompt == 'pending') {
          final lower = text.toLowerCase();
          if (lower.startsWith('y') || lower.contains('yes') ||
              lower.contains('sure') || lower.contains('show')) {
            s.jobsPrompt = 'done';
            _addJobLinks();
            return;
          }
          if (lower.startsWith('n')) {
            s.jobsPrompt = 'done';
            _save();
            await _remiSays(
                'No problem! Just say "show me jobs" anytime. 😊\n\n'
                'Anything about your review I can explain?');
            return;
          }
          s.jobsPrompt = 'done';
          _save();
        }
        if (text.toLowerCase().contains('show me jobs') ||
            text.toLowerCase().contains('job links')) {
          _addJobLinks();
          return;
        }
        await _coachReply();
      default:
        break;
    }
  }

  Future<void> _finishEmployment() async {
    final s = _current!;
    s.employment = _selectedEmployment.join(', ');
    s.stage = 'askJd';
    _save();
    await _remiSays(
        'Got it: ${s.employment} ✅\n\nOne more thing — do you have a '
        'specific job posting in mind? 🎯\n\nIf yes, paste the full job '
        'description here and I\'ll score your resume against that exact '
        'job. If not, tap "Just review my resume" below.');
  }

  Future<void> _skipJd() async {
    final s = _current!;
    setState(() {
      s.messages.add(ChatMessage('user', 'Just review my resume'));
    });
    _save();
    _scrollDown();
    s.stage = 'askUpload';
    await _remiSays(
        'You got it! ✨ Tap the 📎 paperclip at the bottom-left and '
        'upload your resume (PDF or Word) — I\'ll review it for '
        '${s.targetRole} (${s.employment}).');
  }

  void _confirmEmployment() {
    if (_selectedEmployment.isEmpty || _typing) return;
    setState(() {
      _current!.messages
          .add(ChatMessage('user', _selectedEmployment.join(', ')));
    });
    _save();
    _scrollDown();
    _finishEmployment();
  }

  /// Post-review coaching: sends the recent conversation to the AI along
  /// with the stored review + resume.
  Future<void> _coachReply() async {
    final s = _current!;
    if (s.review == null) return;
    setState(() {
      _typing = true;
      _mood = RobotExpression.thinking;
    });
    _scrollDown();
    try {
      final review = ResumeReview.fromStored(s.review!);
      // Only text messages, and only from the review onward.
      final revIdx =
          s.messages.lastIndexWhere((m) => m.kind == 'review');
      final convo = s.messages
          .sublist(revIdx + 1)
          .where((m) => m.kind == 'text')
          .map((m) => {'role': m.role, 'content': m.content})
          .toList();
      final reply =
          await ApiService.chat(review: review, messages: convo);
      if (mounted) {
        setState(() {
          s.messages.add(ChatMessage('assistant', reply));
          _mood = RobotExpression.excited;
        });
        _save();
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted && !_typing) {
            setState(() => _mood = RobotExpression.happy);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          s.messages.add(ChatMessage('assistant',
              'Oops, I hit a snag: $e\nMind trying that again?'));
          _mood = RobotExpression.happy;
        });
        _save();
      }
    } finally {
      if (mounted) setState(() => _typing = false);
      _scrollDown();
    }
  }

  Future<void> _pickAndReview() async {
    final s = _current;
    if (s == null || _reviewing || _typing) return;
    if (s.stage == 'askRole' || s.stage == 'askEmployment') {
      setState(() =>
          _error = 'Answer Remi\'s questions first — then upload 🙂');
      return;
    }
    if (s.stage == 'askJd') {
      // Uploading now counts as skipping the job-description question.
      s.stage = 'askUpload';
      _save();
    }

    List<PlatformFile> result = [];
    try {
      result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'docx'],
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'File picker error: $e');
      return;
    }

    final file = result.firstOrNull;
    if (file == null) {
      if (mounted) {
        setState(() => _error =
            'The picker returned no file. Try picking from Internal storage → Downloads.');
      }
      return;
    }

    Uint8List fileBytes;
    try {
      fileBytes = await file.readAsBytes();
    } catch (e) {
      final p = file.path;
      if (p == null) {
        if (mounted) setState(() => _error = 'Could not read the file: $e');
        return;
      }
      fileBytes = await File(p).readAsBytes();
    }

    setState(() {
      _reviewing = true;
      _error = null;
      _mood = RobotExpression.thinking;
      s.messages.add(ChatMessage('assistant',
          'Got it — ${file.name} 📄\nAnalyzing it for ${s.targetRole}… '
          'give me about 30 seconds! ☕'));
    });
    _save();
    _scrollDown();
    try {
      final review = await ApiService.reviewResume(
        filename: file.name,
        fileBytes: fileBytes,
        profile: {
          'target_role': s.targetRole,
          'employment_type': s.employment,
        },
        jobDescription: s.jobDescription,
      );
      if (!mounted) return;
      setState(() {
        s.review = review.toStored();   // latest review: powers coaching + job match
        s.stage = 'coaching';
        s.messages.add(ChatMessage('assistant', '', kind: 'review',
            data: review.toStored()));    // frozen copy: this card forever
        final match =
            (review.jobMatch?['match_score'] as num?)?.round();
        s.messages.add(ChatMessage(
            'assistant',
            'Your score: ${review.score}/100 for ${s.targetRole}. 🎯'
            '${match != null ? '\nJob match: $match% against the job '
                'description you gave me — details in the "Job match" tab '
                'of the card above!' : ''}\n\n'
            'Tap the card above for the full breakdown.'));
        s.jobsPrompt = 'pending';
        s.messages.add(ChatMessage(
            'assistant',
            'By the way — want me to pull up live ${s.targetRole} '
            'openings you can apply to right now? 🔍'));
        _mood = RobotExpression.excited;
      });
      _save();
      _scrollDown();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _mood = RobotExpression.happy;
          s.messages.add(ChatMessage('assistant',
              'Hmm, something went wrong with the review: $e\n'
              'Tap the 📎 to try again.'));
        });
        _save();
      }
      _scrollDown();
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }
  }

  void _addJobLinks() {
    final s = _current!;
    setState(() {
      s.messages.add(ChatMessage('user', 'Yes, show me jobs!'));
      s.messages.add(ChatMessage('assistant', '', kind: 'joblinks',
          data: {'role': s.targetRole, 'employment': s.employment}));
      s.messages.add(ChatMessage('assistant',
          'There you go — fresh listings for ${s.targetRole}, one tap '
          'away. 🍀 Good luck, and remember: tailor the resume to each '
          'one (the 💼 button helps with that!).'));
      s.jobsPrompt = 'done';
    });
    _save();
    _scrollDown();
  }

  Future<void> _openLink(String url) async {
    final uri = Uri.parse(url);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open the link')));
      }
    }
  }

  Widget _jobLinkButton(String label, String url) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          side: BorderSide(color: AppColors.ink.withOpacity(0.2)),
          alignment: Alignment.centerLeft,
        ),
        onPressed: () => _openLink(url),
        icon: const Icon(Icons.open_in_new, size: 18),
        label: Text(label,
            style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }

  void _openStoredReview(Map<String, dynamic>? stored) {
    if (stored == null) return;
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) =>
            ReviewScreen(review: ResumeReview.fromStored(stored))));
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut);
      }
    });
  }

  String _dateLabel(DateTime d) {
    final now = DateTime.now();
    final diff = now.difference(d).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return '${d.day}/${d.month}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _current == null) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    final s = _current!;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            RobotAvatar(size: 40, expression: _mood),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Remi',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 17)),
                  Text(
                    _reviewing
                        ? 'reviewing your resume…'
                        : (_typing ? 'typing…' : s.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12, color: AppColors.inkSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'New chat',
            onPressed: () {
              final ns = _newSessionObj();
              setState(() {
                _sessions.insert(0, ns);
                _current = ns;
                _selectedEmployment.clear();
                _error = null;
              });
              _save();
            },
            icon: const Icon(Icons.add_comment_outlined),
          ),
        ],
      ),

      // ---------- sidebar ----------
      drawer: Drawer(
        backgroundColor: AppColors.paper,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const RobotAvatar(
                        size: 40, expression: RobotExpression.happy),
                    const SizedBox(width: 10),
                    Text('Resume Reviewer',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _newChat,
                    icon: const Icon(Icons.add),
                    label: const Text('New chat'),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  itemCount: _sessions.length,
                  itemBuilder: (context, i) {
                    final item = _sessions[i];
                    final selected = item == _current;
                    return ListTile(
                      selected: selected,
                      selectedTileColor:
                          AppColors.ink.withOpacity(0.06),
                      leading: Icon(
                          item.review != null
                              ? Icons.task_alt
                              : Icons.chat_bubble_outline,
                          size: 20,
                          color: AppColors.inkSoft),
                      title: Text(item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14)),
                      subtitle: Text(_dateLabel(item.createdAt),
                          style: const TextStyle(fontSize: 12)),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        color: AppColors.inkSoft,
                        onPressed: () => _deleteSession(item),
                      ),
                      onTap: () => _openSession(item),
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: const Text('Profile',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const ProfileScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Settings',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const SettingsScreen()));
                },
              ),
            ],
          ),
        ),
      ),

      // ---------- conversation ----------
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              itemCount:
                  s.messages.length + (_typing || _reviewing ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == s.messages.length) {
                  return const _Bubble(
                      role: 'assistant', dots: true, content: '');
                }
                final m = s.messages[i];
                if (m.kind == 'joblinks') {
                  final role = m.data?['role']?.toString() ?? s.targetRole;
                  final emp = m.data?['employment']?.toString() ?? '';
                  final q = Uri.encodeComponent(
                      emp.contains('Internship') ? '$role intern' : role);
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12, left: 40),
                      padding: const EdgeInsets.all(16),
                      constraints: BoxConstraints(
                          maxWidth:
                              MediaQuery.of(context).size.width * 0.8),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: AppColors.signal.withOpacity(0.5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('🔍 $role openings',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 10),
                          _jobLinkButton('Indeed',
                              'https://www.indeed.com/jobs?q=$q'),
                          const SizedBox(height: 8),
                          _jobLinkButton('LinkedIn Jobs',
                              'https://www.linkedin.com/jobs/search/?keywords=$q'),
                          const SizedBox(height: 8),
                          _jobLinkButton('Google Jobs',
                              'https://www.google.com/search?q=$q+jobs'),
                        ],
                      ),
                    ),
                  );
                }
                if (m.kind == 'review') {
                  final stored = m.data ?? s.review;
                  return _ReviewCard(
                      score: (stored?['score'] as num?)?.round() ?? 0,
                      role: s.targetRole,
                      onTap: () => _openStoredReview(stored));
                }
                final expr = (i == 0)
                    ? RobotExpression.wave
                    : RobotExpression.happy;
                return _Bubble(
                    role: m.role, content: m.content, expression: expr);
              },
            ),
          ),
          if (s.stage == 'askJd' && !_typing)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _skipJd,
                  icon: const Icon(Icons.fast_forward),
                  label: const Text('Just review my resume'),
                ),
              ),
            ),
          if (s.stage == 'coaching' &&
              s.jobsPrompt == 'pending' &&
              !_typing &&
              !_reviewing)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _addJobLinks,
                      icon: const Icon(Icons.search),
                      label: const Text('Yes, show jobs!'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final s2 = _current!;
                        setState(() {
                          s2.messages
                              .add(ChatMessage('user', 'No thanks'));
                          s2.jobsPrompt = 'done';
                        });
                        _save();
                        _scrollDown();
                        await _remiSays(
                            'No problem! Just say "show me jobs" '
                            'anytime. 😊 Anything about your review I '
                            'can explain?');
                      },
                      child: const Text('Not now'),
                    ),
                  ),
                ],
              ),
            ),
          if (s.stage == 'askEmployment' && !_typing)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: AppColors.ink.withOpacity(0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pick one or more:',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkSoft)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _employmentOptions.map((o) {
                      final on = _selectedEmployment.contains(o);
                      return FilterChip(
                        label: Text(o),
                        selected: on,
                        onSelected: (v) => setState(() {
                          v
                              ? _selectedEmployment.add(o)
                              : _selectedEmployment.remove(o);
                        }),
                        selectedColor: AppColors.ink,
                        labelStyle: TextStyle(
                            color: on ? AppColors.onInk : AppColors.ink,
                            fontWeight: FontWeight.w600),
                        backgroundColor: AppColors.paper,
                        checkmarkColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                              color: AppColors.ink.withOpacity(0.10)),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _selectedEmployment.isEmpty
                          ? null
                          : _confirmEmployment,
                      child: const Text('Done'),
                    ),
                  ),
                ],
              ),
            ),
          if (_reviewing)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: LinearProgressIndicator(
                  color: AppColors.signal,
                  backgroundColor: AppColors.track),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(_error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.bad)),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                children: [
                  if (s.review != null)
                    IconButton.filledTonal(
                      tooltip: 'Job Match — compare with a job description',
                      style: IconButton.styleFrom(
                          backgroundColor:
                              AppColors.good.withOpacity(0.15),
                          foregroundColor: AppColors.ink),
                      onPressed: (_reviewing || _typing)
                          ? null
                          : () {
                              final stored = s.review;
                              if (stored == null) return;
                              Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => JobMatchScreen(
                                      review: ResumeReview.fromStored(
                                          stored))));
                            },
                      icon: const Icon(Icons.work_outline),
                    ),
                  if (s.review != null) const SizedBox(width: 6),
                  IconButton.filledTonal(
                    tooltip: 'Upload resume (PDF or Word)',
                    style: IconButton.styleFrom(
                        backgroundColor:
                            AppColors.signal.withOpacity(0.18),
                        foregroundColor: AppColors.ink),
                    onPressed: (_reviewing || _typing)
                        ? null
                        : _pickAndReview,
                    icon: const Icon(Icons.attach_file),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                          hintText: s.stage == 'askRole'
                              ? 'Type the role you want…'
                              : (s.stage == 'askEmployment'
                                  ? 'Or type your own answer…'
                                  : (s.stage == 'coaching'
                                      ? 'Ask Remi anything…'
                                      : 'Type a message…'))),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                        backgroundColor: AppColors.ink,
                        foregroundColor: AppColors.onInk),
                    onPressed:
                        (_typing || _reviewing) ? null : _send,
                    icon: const Icon(Icons.arrow_upward),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final int score;
  final String role;
  final VoidCallback onTap;
  const _ReviewCard(
      {required this.score, required this.role, required this.onTap});

  Color get _scoreColor {
    if (score >= 75) return AppColors.good;
    if (score >= 50) return AppColors.signal;
    return AppColors.bad;
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12, left: 40),
          padding: const EdgeInsets.all(16),
          constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.8),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _scoreColor.withOpacity(0.5)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: score / 100,
                      strokeWidth: 5,
                      color: _scoreColor,
                      backgroundColor: AppColors.track,
                      strokeCap: StrokeCap.round,
                    ),
                    Center(
                        child: Text('$score',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16))),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Resume review — $role',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('Tap to see the full breakdown →',
                        style: TextStyle(
                            color: AppColors.inkSoft, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String role;
  final String content;
  final bool dots;
  final RobotExpression expression;
  const _Bubble({
    required this.role,
    required this.content,
    this.dots = false,
    this.expression = RobotExpression.happy,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = role == 'user';
    final bubble = Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.72),
      decoration: BoxDecoration(
        color: isUser ? AppColors.ink : AppColors.card,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(isUser ? 16 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 16),
        ),
        border: isUser
            ? null
            : Border.all(color: AppColors.ink.withOpacity(0.06)),
      ),
      child: dots
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: TypingDots(),
            )
          : Text(
              content,
              style: TextStyle(
                color: isUser ? AppColors.onInk : AppColors.ink,
                height: 1.4,
              ),
            ),
    );

    if (isUser) {
      return Align(alignment: Alignment.centerRight, child: bubble);
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12, right: 6),
            child: RobotAvatar(
                size: 34,
                expression:
                    dots ? RobotExpression.thinking : expression),
          ),
          Flexible(child: bubble),
        ],
      ),
    );
  }
}
