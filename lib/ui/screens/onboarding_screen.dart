import 'package:flutter/material.dart';

import '../../core/mood.dart';
import '../../state/judgy_controller.dart';
import '../judgy_face.dart';
import '../theme.dart';

/// Explains Judgy and walks the user through granting Usage access.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen(
      {super.key, required this.controller, required this.onDone});

  final JudgyController controller;
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the settings screen: check whether access was granted.
    if (state == AppLifecycleState.resumed) {
      widget.controller.refreshAccess().then((_) {
        if (mounted && widget.controller.hasUsageAccess) widget.onDone();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              const JudgyFace(mood: Mood.suspicious, size: 240),
              const SizedBox(height: 40),
              const Text(
                'Meet Judgy',
                style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: JudgyColors.ink),
              ),
              const SizedBox(height: 12),
              const Text(
                "Judgy watches which app is on your screen. Stay off TikTok and "
                "it's happy. Doomscroll and it gets suspicious, then "
                "disappointed, then sad, then it turns away.",
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16, height: 1.4, color: JudgyColors.muted),
              ),
              const SizedBox(height: 12),
              const Text(
                'To see which app is open, Android needs you to turn on Usage '
                'access for Judgy. Nothing leaves your phone.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14, height: 1.4, color: JudgyColors.muted),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4)),
                  ),
                  onPressed: widget.controller.openUsageAccessSettings,
                  child: const Text('Turn on Usage access',
                      style: TextStyle(fontSize: 16)),
                ),
              ),
              TextButton(
                onPressed: widget.onDone,
                child: const Text('Skip for now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
