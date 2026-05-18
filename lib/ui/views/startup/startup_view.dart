import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test_app/models/mood_entry.dart';
import 'package:flutter_test_app/ui/common/ui_helpers.dart';
import 'package:flutter_test_app/ui/widgets/common/mood_face/mood_face.dart';
import 'package:stacked/stacked.dart';

import 'startup_viewmodel.dart';

/// Branded splash. A single [MoodFace] cycles through the five
/// expressions while the viewmodel runs its (very short) startup logic,
/// giving the user a quick teaser of the custom-painted faces.
class StartupView extends StackedView<StartupViewModel> {
  const StartupView({Key? key}) : super(key: key);

  @override
  Widget builder(
    BuildContext context,
    StartupViewModel viewModel,
    Widget? child,
  ) {
    return const Scaffold(
      backgroundColor: Color(0xFFFAF7F2),
      body: SafeArea(child: Center(child: _SplashContent())),
    );
  }

  @override
  StartupViewModel viewModelBuilder(BuildContext context) => StartupViewModel();

  @override
  void onViewModelReady(StartupViewModel viewModel) => SchedulerBinding.instance
      .addPostFrameCallback((_) => viewModel.runStartupLogic());
}

class _SplashContent extends StatefulWidget {
  const _SplashContent();

  @override
  State<_SplashContent> createState() => _SplashContentState();
}

class _SplashContentState extends State<_SplashContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _moodIndex = 0;

  @override
  void initState() {
    super.initState();
    // Each cycle pulses the face (animation 0→1) and, when complete,
    // advances to the next mood. Pacing matches the splash duration.
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          if (!mounted) return;
          setState(() =>
              _moodIndex = (_moodIndex + 1) % MoodType.values.length);
          _controller.forward(from: 0);
        }
      });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (_, __) => MoodFace(
            mood: MoodType.values[_moodIndex],
            size: 120,
            animation: _controller.value,
          ),
        ),
        verticalSpaceLarge,
        const Text(
          'Mood Tracker',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1F2937),
            letterSpacing: -0.5,
          ),
        ),
        verticalSpaceTiny,
        const Text(
          'How are you feeling today?',
          style: TextStyle(
            fontSize: 14,
            color: Color(0xFF6B7280),
          ),
        ),
      ],
    );
  }
}
