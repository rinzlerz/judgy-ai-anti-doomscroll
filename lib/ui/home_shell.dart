import 'package:flutter/material.dart';

import '../state/judgy_controller.dart';
import 'screens/buddy_screen.dart';
import 'screens/habits_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/today_screen.dart';

/// Bottom navigation between Buddy, Today, Habits and Settings.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});
  final JudgyController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  static const _habitsTab = 2;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openHabitsIfTapped();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    widget.controller.refreshAccess();
    widget.controller.habits.refreshReminders();
    _openHabitsIfTapped();
  }

  /// A tapped habit reminder opens the Habits tab.
  Future<void> _openHabitsIfTapped() async {
    final tapped = await widget.controller.watcher.takeOpenHabits();
    if (tapped && mounted) setState(() => _index = _habitsTab);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final screens = [
          BuddyScreen(controller: c),
          TodayScreen(controller: c),
          HabitsScreen(habits: c.habits),
          SettingsScreen(controller: c),
        ];
        return Scaffold(
          body: screens[_index],
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.face_outlined),
                  selectedIcon: Icon(Icons.face),
                  label: 'Buddy'),
              NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined),
                  selectedIcon: Icon(Icons.bar_chart),
                  label: 'Today'),
              NavigationDestination(
                  icon: Icon(Icons.event_repeat_outlined),
                  selectedIcon: Icon(Icons.event_repeat),
                  label: 'Habits'),
              NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Settings'),
            ],
          ),
        );
      },
    );
  }
}
