import 'package:flutter/material.dart';

import '../../core/doom_apps.dart';
import '../../core/format.dart';
import '../../state/judgy_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/shame_chart.dart';

/// Today's doomscrolling numbers. In memory for now; Phase 5 adds SQLite
/// and fl_chart.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.controller});
  final JudgyController controller;

  @override
  Widget build(BuildContext context) {
    final t = controller.today;
    final apps = t.perApp.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxApp = apps.isEmpty ? Duration.zero : apps.first.value;

    return Scaffold(
      appBar: AppBar(title: const Text('Today')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          IntrinsicHeight(
              child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                  child: StatTile(
                      value: formatDuration(t.doomTime), label: 'Doom time')),
              const SizedBox(width: 12),
              Expanded(
                  child:
                      StatTile(value: '${t.sessions}', label: 'Doom sessions')),
            ],
          )),
          const SizedBox(height: 12),
          IntrinsicHeight(
              child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                  child: StatTile(
                      value: formatDuration(t.longestStreak),
                      label: 'Longest streak')),
              const SizedBox(width: 12),
              Expanded(
                  child: StatTile(
                      value: t.worstMood.label,
                      label: 'Worst mood',
                      color: JudgyColors.forMood(t.worstMood))),
            ],
          )),
          const SectionLabel('Shame meter today'),
          JudgyCard(
            child: t.timeline.length < 2
                ? const SizedBox(
                    height: 140,
                    child: Center(
                        child: Text('Not much to show yet.',
                            style: TextStyle(color: JudgyColors.muted))))
                : ShameChart(samples: t.timeline),
          ),
          const SectionLabel('By app'),
          JudgyCard(
            child: apps.isEmpty
                ? const Text('No doom apps today. Judgy is proud.',
                    style: TextStyle(color: JudgyColors.muted))
                : Column(
                    children: [
                      for (final e in apps)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              SizedBox(
                                  width: 90,
                                  child: Text(_appName(e.key),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600))),
                              Expanded(
                                child: MeterBar(
                                  value: maxApp == Duration.zero
                                      ? 0
                                      : 100 *
                                          e.value.inMilliseconds /
                                          maxApp.inMilliseconds,
                                  color: JudgyColors.coral,
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 56,
                                child: Text(formatDuration(e.value),
                                    textAlign: TextAlign.right),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  static String _appName(int id) {
    if (id == 0) return 'Simulated';
    return kDoomApps.firstWhere((a) => a.id == id).name;
  }
}
