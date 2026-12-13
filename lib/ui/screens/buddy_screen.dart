import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/mood.dart';
import '../../state/judgy_controller.dart';
import '../judgy_face.dart';
import 'lock_screen.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// The main screen: Judgy's face, the shame meter and a mood tweak.
class BuddyScreen extends StatelessWidget {
  const BuddyScreen({super.key, required this.controller});
  final JudgyController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final mood = c.mood;
    final color = JudgyColors.forMood(mood);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Judgy'),
        actions: [
          if (c.demoMode)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Chip(label: Text('Demo 10×')),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: c.leisureMode ? _asleep(c) : _awake(c, mood, color),
      ),
    );
  }

  /// Leisure Mode: only the mode switch and Judgy asleep.
  List<Widget> _asleep(JudgyController c) => [
        const SizedBox(height: 4),
        _ModeSwitch(controller: c),
        const SizedBox(height: 40),
        const Center(
            child: JudgyFace(mood: Mood.happy, size: 300, sleeping: true)),
        const SizedBox(height: 28),
        Text('ZZZ…',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: 3,
                color: SleepPainter.color,
                shadows: JudgyColors.glow(SleepPainter.color))),
        const SizedBox(height: 6),
        const Text('Judgy is asleep. Enjoy your leisure time.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: JudgyColors.muted)),
      ];

  /// Productivity Mode: everything.
  List<Widget> _awake(JudgyController c, Mood mood, Color color) => [
        if (!c.hasUsageAccess) _AccessBanner(controller: c),
        const SizedBox(height: 4),
        _ModeSwitch(controller: c),
        const SizedBox(height: 16),
        Center(child: JudgyFace(mood: mood, size: 300)),
        const SizedBox(height: 28),
        Text(mood.label.toUpperCase(),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: 3,
                color: color,
                shadows: JudgyColors.glow(color))),
        const SizedBox(height: 6),
        Text(mood.line,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: JudgyColors.muted)),
        const SizedBox(height: 24),
        JudgyCard(
          glow: color,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('SHAME METER',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, letterSpacing: 2)),
                  const Spacer(),
                  Text(c.meter.toStringAsFixed(0).padLeft(3, '0'),
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: color,
                          shadows: JudgyColors.glow(color, blur: 6))),
                ],
              ),
              const SizedBox(height: 10),
              MeterBar(value: c.meter, color: color),
              const SizedBox(height: 10),
              Text(_status(c),
                  style: const TextStyle(color: JudgyColors.muted)),
            ],
          ),
        ),
        if (c.previewMood != null) ...[
          const SizedBox(height: 12),
          Center(
            child: ActionChip(
              avatar: const Icon(Icons.visibility_outlined, size: 16),
              label: Text('Previewing ${c.previewMood!.label}. Tap to go live'),
              onPressed: () => c.setPreviewMood(null),
            ),
          ),
        ],
        const SizedBox(height: 16),
        _LockButton(controller: c),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: c.forgive,
          icon: const Icon(Icons.favorite_outline),
          label: const Text('I put the phone down (reset)'),
        ),
      ];

  String _status(JudgyController c) {
    if (c.simulateDoom) return 'Simulating a doom app.';
    final app = c.currentDoomApp;
    if (app == null) {
      return c.screenOn
          ? 'No doom apps in sight.'
          : 'Screen off. Judgy is calm.';
    }
    final streak = formatClock(c.engine.doomStreak);
    return c.engine.inGrace
        ? 'In ${app.name} for $streak. Judgy is letting it slide…'
        : 'In ${app.name} for $streak.';
  }
}

class _AccessBanner extends StatelessWidget {
  const _AccessBanner({required this.controller});
  final JudgyController controller;

  @override
  Widget build(BuildContext context) {
    return JudgyCard(
      glow: JudgyColors.coral,
      child: Row(
        children: [
          const Icon(Icons.visibility_off_outlined, color: JudgyColors.coral),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
                'Judgy is blindfolded. Turn on Usage access so it can see.'),
          ),
          TextButton(
            onPressed: controller.openUsageAccessSettings,
            child: const Text('Fix'),
          ),
        ],
      ),
    );
  }
}

/// Big lock button: locks the doom apps, or shows that they're locked.
/// Leisure Mode (Judgy doesn't watch) or Productivity Mode (Judgy watches).
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.controller});
  final JudgyController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return SegmentedButton<bool>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
            value: false,
            icon: Icon(Icons.work_outline),
            label: Text('PRODUCTIVITY')),
        ButtonSegment(
            value: true,
            icon: Icon(Icons.weekend_outlined),
            label: Text('LEISURE')),
      ],
      selected: {c.leisureMode},
      onSelectionChanged: (s) => c.setLeisureMode(s.first),
    );
  }
}

class _LockButton extends StatelessWidget {
  const _LockButton({required this.controller});
  final JudgyController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (!c.doomLock) {
      return FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: JudgyColors.sad,
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        icon: const Icon(Icons.lock_outline),
        label: const Text('LOCK DOOM APPS'),
        onPressed: () async {
          final on = await c.setDoomLock(true);
          if (!on && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Turn on "Display over other apps" for Judgy, '
                  'then come back. The lock switches on by itself.'),
            ));
          }
        },
      );
    }
    return JudgyCard(
      glow: JudgyColors.sad,
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.lock, color: JudgyColors.sad),
              const SizedBox(width: 10),
              Text('DOOM APPS LOCKED',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                      color: JudgyColors.sad,
                      shadows: JudgyColors.glow(JudgyColors.sad, blur: 6))),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            c.canDrawOverlays
                ? 'Open one and Judgy jumps in front of it.'
                : 'Judgy lost "Display over other apps", so it can\'t block. '
                    'Tap to allow it again.',
            style: const TextStyle(color: JudgyColors.muted),
          ),
          if (!c.canDrawOverlays)
            TextButton(
              onPressed: c.openOverlaySettings,
              child: const Text('Allow'),
            ),
          UnlockButton(controller: c),
        ],
      ),
    );
  }
}
