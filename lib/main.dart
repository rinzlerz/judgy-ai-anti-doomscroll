import 'package:flutter/material.dart';

import 'state/judgy_controller.dart';
import 'ui/home_shell.dart';
import 'ui/screens/lock_screen.dart';
import 'ui/screens/onboarding_screen.dart';
import 'ui/theme.dart';
import 'ui/widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = JudgyController()..start();
  runApp(JudgyApp(controller: controller));
}

class JudgyApp extends StatefulWidget {
  const JudgyApp({super.key, required this.controller});
  final JudgyController controller;

  @override
  State<JudgyApp> createState() => _JudgyAppState();
}

class _JudgyAppState extends State<JudgyApp> {
  bool _onboarded = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Judgy',
      debugShowCheckedModeBanner: false,
      theme: buildJudgyTheme(),
      builder: (context, child) =>
          NeonGridBackground(child: child ?? const SizedBox()),
      home: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          if (widget.controller.blockedApp != null) {
            return LockScreen(controller: widget.controller);
          }
          final showOnboarding =
              !_onboarded && !widget.controller.hasUsageAccess;
          return showOnboarding
              ? OnboardingScreen(
                  controller: widget.controller,
                  onDone: () => setState(() => _onboarded = true),
                )
              : Stack(
                  children: [
                    HomeShell(controller: widget.controller),
                    if (widget.controller.askLock)
                      LockPrompt(controller: widget.controller),
                  ],
                );
        },
      ),
    );
  }
}
