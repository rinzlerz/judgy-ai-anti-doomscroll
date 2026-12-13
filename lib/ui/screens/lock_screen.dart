import 'package:flutter/material.dart';

import '../../core/mood.dart';
import '../../state/judgy_controller.dart';
import '../judgy_face.dart';
import '../theme.dart';

/// Shown in front of a locked doom app.
class LockScreen extends StatelessWidget {
  const LockScreen({super.key, required this.controller});
  final JudgyController controller;

  @override
  Widget build(BuildContext context) {
    final app = controller.blockedApp?.name ?? 'That app';
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              const JudgyFace(mood: Mood.disappointed, size: 260),
              const SizedBox(height: 36),
              Text(
                '${app.toUpperCase()} IS LOCKED',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                  color: JudgyColors.sad,
                  shadows: JudgyColors.glow(JudgyColors.sad),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Nice try. Judgy locked the doom apps.\nGo do something real.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 15, height: 1.4, color: JudgyColors.muted),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16)),
                  onPressed: controller.dismissBlock,
                  child: const Text("OK, I'LL PUT IT DOWN"),
                ),
              ),
              const SizedBox(height: 8),
              UnlockButton(controller: controller),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Hold to unlock": a long press, so unlocking takes a moment of intent.
class UnlockButton extends StatelessWidget {
  const UnlockButton({super.key, required this.controller});
  final JudgyController controller;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Press and hold to unlock.')),
      ),
      onLongPress: () => controller.setDoomLock(false),
      child: const Text('Hold to unlock doom apps',
          style: TextStyle(color: JudgyColors.muted)),
    );
  }
}

/// Pops up when the Shame Meter hits 100: asks to lock the doom apps.
class LockPrompt extends StatelessWidget {
  const LockPrompt({super.key, required this.controller});
  final JudgyController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Stack(
      children: [
        ModalBarrier(
          color: Colors.black.withValues(alpha: 0.75),
          onDismiss: c.dismissLockPrompt,
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Material(
              color: JudgyColors.card,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: JudgyColors.sad, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                        color: JudgyColors.sad.withValues(alpha: 0.4),
                        blurRadius: 24),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const JudgyFace(mood: Mood.done, size: 200),
                    const SizedBox(height: 20),
                    Text(
                      'SHAME METER HIT 100',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                        color: JudgyColors.sad,
                        shadows: JudgyColors.glow(JudgyColors.sad, blur: 6),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Judgy has seen enough.\nLock your doom apps?',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, color: JudgyColors.muted),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: JudgyColors.sad,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        icon: const Icon(Icons.lock_outline),
                        label: const Text('LOCK DOOM APPS'),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.maybeOf(context);
                          final on = await c.acceptLockPrompt();
                          if (!on) {
                            messenger?.showSnackBar(const SnackBar(
                              content: Text(
                                  'Turn on "Display over other apps" for '
                                  'Judgy, then come back. The lock switches '
                                  'on by itself.'),
                            ));
                          }
                        },
                      ),
                    ),
                    TextButton(
                      onPressed: c.dismissLockPrompt,
                      child: const Text('Not now'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
