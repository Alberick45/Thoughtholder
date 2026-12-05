import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_theme.dart';
import 'settings_service.dart';

class _TourPage {
  final IconData icon;
  final String title;
  final String body;
  const _TourPage(this.icon, this.title, this.body);
}

const List<_TourPage> kTourPages = [
  _TourPage(
    Icons.lightbulb_outline,
    'ThoughtHolder holds your thoughts',
    'Set down any thought, anywhere: speak it or type it, from the app, the widget or Ctrl+Shift+B. '
        'Then sort it, break it into small steps and finish it. '
        'Capture, Sort, Make it doable, Focus, Done.',
  ),
  _TourPage(
    Icons.edit_note,
    'Get it out of your head',
    'Open Capture and type or speak. That is all you have to do with a thought. '
        'No folders, no decisions. It waits safely in Unsorted.',
  ),
  _TourPage(
    Icons.mic_none,
    'Voice notes (optional)',
    'Speaking turns into text using Groq, a free service. You add a key once in '
        'Settings > Voice and AI. Until then your recordings are still saved safely.',
  ),
  _TourPage(
    Icons.today_outlined,
    'Today: just the next step',
    'Today shows your Main tasks. Pick two or three from your ideas, then press Start focus. '
        'Big tasks can be broken into small steps, and "Not now" brings a task back later.',
  ),
  _TourPage(
    Icons.folder_open_outlined,
    'Sort when you have energy',
    'In the Library, Sort shows one idea at a time with the best buckets first. '
        'You can also play the sorting game in Games. Short and easy beats perfect.',
  ),
  _TourPage(
    Icons.emoji_events_outlined,
    'Small wins add up',
    'Finishing tasks and sorting ideas earns coins and daily quests. '
        'It is there to make starting feel good, not to pressure you.',
  ),
];

/// A short, skippable welcome tour. Shown once, and can be replayed from Settings.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    // Saved in the background: leaving the tour should never wait on disk.
    unawaited(context.read<SettingsService>().setHasSeenWelcomeTour(true));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final last = _page == kTourPages.length - 1;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _finish,
                  child: Text('Skip', style: appFont(color: colors.mute, fontSize: 14)),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: kTourPages.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) {
                    final p = kTourPages[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 40),
                            Container(
                              width: 96,
                              height: 96,
                              decoration: BoxDecoration(
                                color: colors.gold.withOpacity(0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(p.icon, color: colors.gold, size: 48),
                            ),
                            const SizedBox(height: 28),
                            Text(p.title,
                                textAlign: TextAlign.center,
                                style: appFont(color: colors.text, fontSize: 24, fontWeight: FontWeight.w800, height: 1.15)),
                            const SizedBox(height: 14),
                            Text(p.body,
                                textAlign: TextAlign.center,
                                style: appFont(color: colors.mute, fontSize: 16, height: 1.45)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < kTourPages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? colors.gold : colors.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    onPressed: last
                        ? _finish
                        : () => _controller.nextPage(
                            duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                    child: Text(last ? 'Get started' : 'Next',
                        style: appFont(fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
