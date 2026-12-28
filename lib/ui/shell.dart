import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app_version.dart';
import '../models/changelog.dart';
import '../state/providers.dart';
import '../state/refresh_providers.dart';
import 'first_run_language_screen.dart';
import 'home_screen.dart';
import 'refresh_screen.dart';
import 'flashcards_screen.dart';
import 'search_screen.dart';
import 'reference_screen.dart';
import 'whats_new.dart';

/// Root scaffold: four tabs in an IndexedStack so each keeps its state.
class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});

  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> with WidgetsBindingObserver {
  int _index = 0;
  StreamSubscription<int>? _taps;

  /// Whether the reminder that started the app has been looked for.
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final scheduler = ref.read(reminderSchedulerProvider);
    _taps = scheduler.taps.listen(_openRefresh);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      unawaited(ref.read(refreshControllerProvider).reschedule());
      final launched = await scheduler.launchLesson();
      _started = true;
      if (!mounted) return;
      if (launched != null && await _openRefresh(launched)) return;
      if (!mounted) return;
      if (!ref.read(langChosenProvider)) {
        // A fresh install has nothing to catch up on.
        _markVersionSeen();
        Navigator.of(context).push(
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => const FirstRunLanguageScreen(),
          ),
        );
      } else if (ref.read(lastSeenVersionProvider) != appVersion) {
        _showWhatsNew();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _taps?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(refreshControllerProvider).reschedule();
      if (_started) unawaited(_openLaunchReminder());
    }
  }

  /// On Android the app can outlive its screen (a paused lesson keeps its
  /// media notification), and a reminder that then opens a new screen is not
  /// among the scheduler's taps.
  Future<void> _openLaunchReminder() async {
    final lesson = await ref.read(reminderSchedulerProvider).launchLesson();
    if (lesson != null && mounted) await _openRefresh(lesson);
  }

  /// Opens the refresh a reminder points at, if that lesson is still done.
  Future<bool> _openRefresh(int lesson) async {
    final states = await ref.read(reviewStoreProvider).all();
    if (states[lesson]?.doneAt == null || !mounted) return false;
    unawaited(
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => RefreshScreen(lesson: lesson))),
    );
    return true;
  }

  void _markVersionSeen() {
    ref.read(lastSeenVersionProvider.notifier).state = appVersion;
    ref.read(settingsStoreProvider).setLastSeenVersion(appVersion);
  }

  /// After an update: list the changes since the version last seen, once.
  Future<void> _showWhatsNew() async {
    final lastSeen = ref.read(lastSeenVersionProvider);
    _markVersionSeen();
    final List<ChangelogEntry> entries;
    try {
      entries = await ref.read(changelogProvider.future);
    } catch (_) {
      return;
    }
    final unseen = unseenEntries(
      entries,
      lastSeen: lastSeen,
      current: appVersion,
    );
    if (unseen.isEmpty || !mounted) return;
    await showWhatsNewSheet(context, unseen);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [
          HomeScreen(),
          FlashcardsScreen(),
          SearchScreen(),
          ReferenceScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: 'Courses',
          ),
          NavigationDestination(
            icon: Icon(Icons.style_outlined),
            selectedIcon: Icon(Icons.style),
            label: 'Practice',
          ),
          NavigationDestination(icon: Icon(Icons.search), label: 'Dictionary'),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Reference',
          ),
        ],
      ),
    );
  }
}
