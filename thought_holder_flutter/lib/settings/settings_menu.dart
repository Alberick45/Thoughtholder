import 'dart:async';
import '../onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../desktop_manager.dart';
import 'look_group.dart';
import 'ideas_group.dart';
import 'voice_group.dart';
import 'sounds_group.dart';
import 'notifications_group.dart';
import 'devices_group.dart';
import 'computer_group.dart';
import 'gestures_group.dart';
import '../widgets/keyboard_safe_sheet.dart';
import 'diagnostics_screen.dart';
import 'settings_registry.dart';
import 'updates_group.dart';
import 'labs_group.dart';
import '../library/tidy_screen.dart';
import '../direction/direction_screen.dart';
import '../weekly_checkin_screen.dart';

class SettingsMenuScreen extends StatefulWidget {
  const SettingsMenuScreen({super.key});

  @override
  State<SettingsMenuScreen> createState() => _SettingsMenuScreenState();
}

class _SettingsMenuScreenState extends State<SettingsMenuScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _advancedOpen = false;
  Timer? _debounceTimer;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }


  String _getThemeSummary(String theme) {
    switch (theme) {
      case 'light':
        return 'Soft light theme';
      case 'calm':
        return 'Calm theme';
      default:
        return 'Dark theme';
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final thoughtProvider = context.watch<ThoughtProvider>();
    final colors = AppColors.of(settings.theme);
    final isDesktop = DesktopManager.isDesktop;

    // Live summaries
    final lookSummary = _getThemeSummary(settings.theme);
    final bucketsCount = thoughtProvider.buckets.length;
    final unsortedOrder = settings.unsortedOrder == 'oldest' ? 'oldest' : 'newest';
    final ideasSummary = '$bucketsCount buckets · $unsortedOrder first';
    final voiceSummary = settings.groqApiKey.trim().isNotEmpty
        ? 'Groq key saved'
        : 'Groq not set up yet';
    final soundsSummary = settings.soundsEnabled
        ? 'On · volume ${(settings.soundVolume * 100).round()}%'
        : 'Off';
    final nudgesOn = settings.startHereFrequency != 'off';
    final remindersOn = settings.captureReminderFrequency != 'off';
    final notificationsSummary = 'Nudges ${nudgesOn ? 'on' : 'off'} · reminders ${remindersOn ? 'on' : 'off'}';
    const devicesSummary = 'Wi-Fi sync, export, import, backups';
    final gesturesTabs = (settings.swipeSortedUnsorted || settings.swipeCaptureStream)
        ? 'Tab swipe on'
        : 'Tab swipe off';
    final gesturesCards = settings.swipeActionsOnIdeas ? 'card actions on' : 'card actions off';
    final gesturesSummary = '$gesturesTabs · $gesturesCards';
    final trayStatus = settings.closeToTray ? 'on' : 'off';
    final startupStatus = settings.launchAtStartup ? 'on' : 'off';
    final computerSummary = 'Pointer, tray $trayStatus, startup $startupStatus';

    return KeyboardSafeSheet(
      openingHeight: MediaQuery.of(context).size.height * 0.94,
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
      backgroundColor: colors.bg,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header: Plain "Settings" title with close button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Settings',
                style: appFont(
                  color: colors.text,
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, color: colors.mute, size: 24),
                onPressed: () => Navigator.pop(context),
                tooltip: 'Close settings',
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 2. Search bar directly under header
          SizedBox(
            height: 52,
            child: TextField(
              controller: _searchController,
              style: appFont(color: colors.text, fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Search settings',
                hintStyle: appFont(color: colors.mute, fontSize: 15),
                prefixIcon: Icon(Icons.search, color: colors.gold, size: 22),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: colors.mute, size: 18),
                        onPressed: () {
                          _debounceTimer?.cancel();
                          setState(() {
                            _searchController.clear();
                            _searchQuery = '';
                          });
                        },
                      )
                    : null,
                filled: true,
                fillColor: colors.card,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: colors.line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: colors.line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: colors.gold, width: 1.5),
                ),
              ),
              onChanged: (text) {
                _debounceTimer?.cancel();
                if (text.trim().isEmpty) {
                  setState(() {
                    _searchQuery = '';
                  });
                } else {
                  _debounceTimer = Timer(const Duration(milliseconds: 150), () {
                    if (mounted) {
                      setState(() {
                        _searchQuery = text.trim();
                      });
                    }
                  });
                  setState(() {});
                }
              },
            ),
          ),
          const SizedBox(height: 16),

          // 3. Menu Rows or Search Results
          Expanded(
            child: _searchQuery.isNotEmpty
                ? _buildSearchResults(context, settings, colors, isDesktop)
                : _buildMenuRows(
                    context,
                    colors,
                    isDesktop,
                    lookSummary,
                    ideasSummary,
                    voiceSummary,
                    soundsSummary,
                    notificationsSummary,
                    devicesSummary,
                    gesturesSummary,
                    computerSummary,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults(
    BuildContext context,
    SettingsService settings,
    AppColors colors,
    bool isDesktop,
  ) {
    final allEntries = SettingsRegistry.getEntries();
    final matchingEntries = allEntries.where((entry) {
      if (entry.isDesktopOnly && !isDesktop) return false;
      return entry.matches(_searchQuery);
    }).toList();

    if (matchingEntries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40.0, horizontal: 24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search_off, size: 44, color: colors.mute),
              const SizedBox(height: 14),
              Text(
                'No settings match. Try another word.',
                textAlign: TextAlign.center,
                style: appFont(
                  color: colors.mute,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    const groupsOrder = [
      'Look and feel',
      'Notifications',
      'Sounds',
      'Gestures',
      'Ideas and buckets',
      'Voice and AI',
      'Devices and backup',
      'This computer',
    ];

    final Map<String, List<SettingEntry>> grouped = {};
    for (final entry in matchingEntries) {
      grouped.putIfAbsent(entry.group, () => []).add(entry);
    }

    return ListView(
      controller: _scrollController,
      children: [
        for (final groupName in groupsOrder)
          if (grouped.containsKey(groupName) && grouped[groupName]!.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8, left: 4),
              child: Text(
                groupName.toUpperCase(),
                style: appFont(
                  color: colors.gold,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < grouped[groupName]!.length; i++) ...[
                    if (i > 0) Divider(color: colors.line, height: 24),
                    grouped[groupName]![i].builder(context, settings, colors),
                  ],
                ],
              ),
            ),
          ],
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildMenuRows(
    BuildContext context,
    AppColors colors,
    bool isDesktop,
    String lookSummary,
    String ideasSummary,
    String voiceSummary,
    String soundsSummary,
    String notificationsSummary,
    String devicesSummary,
    String gesturesSummary,
    String computerSummary,
  ) {
    void open(Widget screen) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    }

    Widget row(IconData icon, String title, String summary, Widget screen) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _buildMenuRow(
            icon: icon,
            title: title,
            summary: summary,
            colors: colors,
            onTap: () => open(screen),
          ),
        );

    // Grouped so the list reads as four small choices, not ten equal ones.
    return ListView(
      controller: _scrollController,
      children: [
        _sectionLabel('Everyday', colors, first: true),
        row(Icons.palette_outlined, 'Look and feel', lookSummary, const LookGroupScreen()),
        row(Icons.science_outlined, 'Labs', 'Show or hide optional experiments', const LabsGroupScreen()),
        row(Icons.flag_outlined, 'My direction', 'What you want, and your goals', const DirectionScreen()),
        row(Icons.insights_outlined, 'My goals and check-in', 'See your goals and what helps them', const WeeklyCheckinScreen()),
        row(Icons.auto_fix_high_outlined, 'Re-sort old buckets', 'Give each one a kind, or sort again', const TidyBucketsScreen()),
        row(Icons.notifications_none_outlined, 'Notifications', notificationsSummary,
            const NotificationsGroupScreen()),
        row(Icons.volume_up_outlined, 'Sounds', soundsSummary, const SoundsGroupScreen()),
        row(Icons.swipe_outlined, 'Gestures', gesturesSummary, const GesturesGroupScreen()),
        if (isDesktop)
          row(Icons.mouse_outlined, 'This computer', computerSummary, const ComputerGroupScreen()),
        row(Icons.explore_outlined, 'Take the tour', 'A one-minute walkthrough of the app',
            const OnboardingScreen()),

        _sectionLabel('Your ideas', colors),
        row(Icons.folder_outlined, 'Ideas and buckets', ideasSummary, const IdeasGroupScreen()),
        row(Icons.mic_none_outlined, 'Voice and AI', voiceSummary, const VoiceGroupScreen()),

        _sectionLabel('Data and devices', colors),
        row(Icons.system_update_outlined, 'Updates and safety',
            'Check for updates, beta channel, and backups', const UpdatesGroupScreen()),
        row(Icons.devices_outlined, 'Devices and backup', devicesSummary, const DevicesGroupScreen()),

        // Technical items tucked away until asked for.
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _advancedOpen = !_advancedOpen),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Row(children: [
              Expanded(
                child: Text(
                  'ADVANCED',
                  style: appFont(color: colors.mute, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                ),
              ),
              Text(_advancedOpen ? 'Hide' : 'Show',
                  style: appFont(color: colors.mute, fontSize: 13, fontWeight: FontWeight.w600)),
              Icon(_advancedOpen ? Icons.expand_less : Icons.expand_more, color: colors.mute, size: 22),
            ]),
          ),
        ),
        if (_advancedOpen) ...[
          row(Icons.health_and_safety_outlined, 'Diagnostics', 'Database health, backups, and self-checks',
              const DiagnosticsScreen()),
        ],
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _sectionLabel(String text, AppColors colors, {bool first = false}) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, first ? 0 : 10, 4, 10),
      child: Text(
        text.toUpperCase(),
        style: appFont(color: colors.gold, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2),
      ),
    );
  }

  Widget _buildMenuRow({
    required IconData icon,
    required String title,
    required String summary,
    required AppColors colors,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.line),
        ),
        child: Row(
          children: [
            // 44px rounded icon square (gold on soft gold background)
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.goldBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.gold.withValues(alpha: 0.3)),
              ),
              child: Icon(icon, color: colors.gold, size: 22),
            ),
            const SizedBox(width: 16),

            // Title and live one-line summary
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: appFont(
                      color: colors.text,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: appFont(
                      color: colors.mute,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // Chevron
            Icon(Icons.chevron_right, color: colors.mute, size: 22),
          ],
        ),
      ),
    );
  }
}
