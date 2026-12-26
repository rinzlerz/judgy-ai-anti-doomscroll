import 'package:flutter/material.dart';

import '../../core/doom_apps.dart';
import '../../core/format.dart';
import '../../core/mood.dart';
import '../../core/shame_engine.dart';
import '../../state/judgy_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/habit_reminders.dart';

/// Doom app list, demo mode, background watching and permissions. The doom
/// app list and demo switches are in memory until Phase 5 adds
/// shared_preferences.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});
  final JudgyController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          const SectionLabel('Habit reminders'),
          HabitReminderCard(habits: c.habits),
          const SectionLabel('Doom apps'),
          JudgyCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final app in kDoomApps)
                  SwitchListTile(
                    title: Text(app.name),
                    subtitle: Text(app.packages.join('\n'),
                        style: const TextStyle(
                            fontSize: 11, color: JudgyColors.muted)),
                    value: c.enabledDoomApps.contains(app.id),
                    onChanged: (v) => c.setDoomAppEnabled(app.id, v),
                  ),
              ],
            ),
          ),
          const SectionLabel('Mood timing'),
          JudgyCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final mood in ShameConfig.timedMoods)
                  ListTile(
                    title: Text(mood.label),
                    subtitle: Text('Then ${mood.next!.label.toLowerCase()}'),
                    trailing: Text(
                      formatSeconds(c.moodTime(mood)),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    onTap: () => _editMoodTime(context, mood),
                  ),
                ListTile(
                  title: Text(Mood.done.label),
                  subtitle: const Text('The last stop.'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Seconds of doomscrolling Judgy spends in each mood '
                          'before moving on. Demo mode runs 10× faster.',
                          style:
                              TextStyle(fontSize: 12, color: JudgyColors.muted),
                        ),
                      ),
                      TextButton(
                        onPressed: c.resetMoodTimes,
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SectionLabel('Stage'),
          JudgyCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Demo mode (10× speed)'),
                  subtitle: const Text(
                      'Runs the whole mood arc in about two minutes.'),
                  value: c.demoMode,
                  onChanged: c.setDemoMode,
                ),
                SwitchListTile(
                  title: const Text('Pretend I\'m doomscrolling'),
                  subtitle: const Text(
                      'Counts as a doom app even without usage access.'),
                  value: c.simulateDoom,
                  onChanged: c.setSimulateDoom,
                ),
                ExpansionTile(
                  title: const Text('Preview a mood'),
                  subtitle: Text(c.previewMood == null
                      ? 'Live. The face follows the real mood.'
                      : 'Showing ${c.previewMood!.label} on the Buddy face.'),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedAlignment: Alignment.centerLeft,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Live'),
                          selected: c.previewMood == null,
                          onSelected: (_) => c.setPreviewMood(null),
                        ),
                        for (final m in Mood.values)
                          ChoiceChip(
                            label: Text(m.label),
                            selected: c.previewMood == m,
                            onSelected: (_) => c.setPreviewMood(m),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SectionLabel('Background'),
          JudgyCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Keep watching when closed'),
                  subtitle: Text(_backgroundStatus(c)),
                  value: c.backgroundWanted,
                  onChanged: c.setBackgroundWatching,
                ),
                SwitchListTile(
                  title: const Text('Alert me when Judgy gets worse'),
                  subtitle: const Text(
                      'Pops up with sound when the mood moves to the next one.'),
                  value: c.moodAlerts,
                  onChanged: c.setMoodAlerts,
                ),
                ListTile(
                  title: const Text('Notifications'),
                  subtitle: Text(
                    c.notificationsAllowed
                        ? 'Allowed. Judgy shows its mood there.'
                        : 'Blocked. Tap to allow, or you won\'t see Judgy.',
                  ),
                  trailing: Icon(
                    c.notificationsAllowed
                        ? Icons.check_circle
                        : Icons.error_outline,
                    color: c.notificationsAllowed
                        ? JudgyColors.happy
                        : JudgyColors.coral,
                  ),
                  onTap: c.openNotificationSettings,
                ),
                ListTile(
                  title: const Text('Battery: no limits'),
                  subtitle: Text(c.batteryUnrestricted
                      ? 'Allowed. Android won\'t put Judgy to sleep.'
                      : 'Tap to allow, so Android doesn\'t stop Judgy.'),
                  trailing: Icon(
                    c.batteryUnrestricted
                        ? Icons.check_circle
                        : Icons.error_outline,
                    color: c.batteryUnrestricted
                        ? JudgyColors.happy
                        : JudgyColors.coral,
                  ),
                  onTap:
                      c.batteryUnrestricted ? null : c.requestBatteryExemption,
                ),
              ],
            ),
          ),
          const SectionLabel('Permissions'),
          JudgyCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              title: const Text('Usage access'),
              subtitle: Text(c.hasUsageAccess ? 'Granted' : 'Not granted'),
              trailing: Icon(
                c.hasUsageAccess ? Icons.check_circle : Icons.error_outline,
                color: c.hasUsageAccess ? JudgyColors.happy : JudgyColors.coral,
              ),
              onTap: c.openUsageAccessSettings,
            ),
          ),
          const SectionLabel('Buddy'),
          const JudgyCard(
            child: Text(
              'Bluetooth link to the desk buddy is coming in Phase 6.',
              style: TextStyle(color: JudgyColors.muted),
            ),
          ),
        ],
      ),
    );
  }

  static String _backgroundStatus(JudgyController c) {
    if (!c.backgroundWanted) {
      return 'Off. Judgy only watches while the app is open.';
    }
    if (!c.hasUsageAccess) return 'Needs Usage access first.';
    if (c.backgroundWatching) {
      return 'On. Look for Judgy in your notifications.';
    }
    return 'Not running yet. Reopen Judgy to start it.';
  }

  Future<void> _editMoodTime(BuildContext context, Mood mood) async {
    final seconds = await showDialog<int>(
      context: context,
      builder: (_) => _MoodTimeDialog(
        mood: mood,
        initial: controller.moodTime(mood).inSeconds,
      ),
    );
    if (seconds != null) await controller.setMoodTime(mood, seconds);
  }
}

/// Asks for one mood's time in seconds.
class _MoodTimeDialog extends StatefulWidget {
  const _MoodTimeDialog({required this.mood, required this.initial});
  final Mood mood;
  final int initial;

  @override
  State<_MoodTimeDialog> createState() => _MoodTimeDialogState();
}

class _MoodTimeDialogState extends State<_MoodTimeDialog> {
  late final TextEditingController _text =
      TextEditingController(text: '${widget.initial}');
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final v = int.tryParse(_text.text.trim());
    if (v == null || v < ShameConfig.minSeconds || v > ShameConfig.maxSeconds) {
      setState(() => _error =
          'Enter ${ShameConfig.minSeconds} to ${ShameConfig.maxSeconds} seconds');
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final next = widget.mood.next!.label.toLowerCase();
    return AlertDialog(
      title: Text(widget.mood.label),
      content: TextField(
        controller: _text,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: 'Seconds before $next',
          suffixText: 's',
          errorText: _error,
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
