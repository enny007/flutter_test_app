import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test_app/models/mood_entry.dart';
import 'package:flutter_test_app/ui/common/ui_helpers.dart';
import 'package:flutter_test_app/ui/widgets/common/mood_face/mood_face.dart';
import 'package:stacked/stacked.dart';

import 'home_viewmodel.dart';

/// Single-screen mood tracker.
///
/// Top: pick-a-mood row (5 faces, drawn by [MoodFace]).
/// Below: horizontal timeline of the last 7 entries, newest first.
///
/// Tapping a picker face pops a small inline dialog asking for an optional
/// note before the entry is saved. Tapping a timeline card asks the
/// view-model to replay it; the [AnimationController] in [_HomeBody]
/// watches `replayingIndex` and drives a brief pulse on the selected card.
class HomeView extends StackedView<HomeViewModel> {
  const HomeView({Key? key}) : super(key: key);

  @override
  Widget builder(
    BuildContext context,
    HomeViewModel viewModel,
    Widget? child,
  ) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF7F2),
      body: SafeArea(child: _HomeBody(viewModel: viewModel)),
    );
  }

  @override
  HomeViewModel viewModelBuilder(BuildContext context) => HomeViewModel();

  @override
  void onViewModelReady(HomeViewModel viewModel) {
    SchedulerBinding.instance
        .addPostFrameCallback((_) => viewModel.initialise());
  }
}

/// Stateful inner body: owns the [AnimationController] used to animate
/// whichever timeline entry the view-model currently flags as replaying.
class _HomeBody extends StatefulWidget {
  const _HomeBody({required this.viewModel});

  final HomeViewModel viewModel;

  @override
  State<_HomeBody> createState() => _HomeBodyState();
}

class _HomeBodyState extends State<_HomeBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int? _lastReplayedIndex;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.viewModel.onReplayFinished();
          _controller.reset();
        }
      });
  }

  @override
  void didUpdateWidget(covariant _HomeBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final idx = widget.viewModel.replayingIndex;
    if (idx != null && idx != _lastReplayedIndex) {
      _lastReplayedIndex = idx;
      _controller.forward(from: 0);
    } else if (idx == null) {
      _lastReplayedIndex = null;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Pops a small dialog to collect an optional note, then forwards to
  /// the view-model. Cancelling means the mood is *not* logged.
  Future<void> _handlePick(MoodType mood) async {
    final note = await showDialog<String?>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.35),
      builder: (_) => _MoodNoteDialog(mood: mood),
    );
    if (note == null) return; // user cancelled
    await widget.viewModel.logMood(mood, description: note);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          verticalSpaceLarge,
          const Text(
            'How are you feeling?',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1F2937),
            ),
          ),
          verticalSpaceSmall,
          Text(
            _todayLabel(),
            style: const TextStyle(fontSize: 14, color: Color(0xFF6B7280)),
          ),
          verticalSpaceLarge,
          _MoodPicker(onPick: _handlePick),
          verticalSpaceLarge,
          Row(
            children: [
              const Text(
                'Last 7 entries',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1F2937),
                ),
              ),
              const Spacer(),
              if (vm.hasEntries)
                Text(
                  '${vm.recentEntries.length} logged',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B7280),
                  ),
                ),
            ],
          ),
          verticalSpaceMedium,
          SizedBox(
            height: 110,
            child: _Timeline(viewModel: vm, controller: _controller),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  static String _todayLabel() {
    final now = DateTime.now();
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[now.month - 1]} ${now.day}, ${now.year}';
  }
}

/// Row of 5 mood faces the user can tap to log how they feel.
///
/// Faces sit close together (small fixed gap) so the row feels like a
/// single picker rather than five separate buttons.
class _MoodPicker extends StatelessWidget {
  const _MoodPicker({required this.onPick});

  final void Function(MoodType) onPick;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 28.0;
        final faceSize =
            ((constraints.maxWidth - 4 * gap) / 5).clamp(44.0, 64.0);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (int i = 0; i < MoodType.values.length; i++)
              _PickerButton(
                mood: MoodType.values[i],
                size: faceSize,
                onTap: () => onPick(MoodType.values[i]),
              ),
          ],
        );
      },
    );
  }
}

class _PickerButton extends StatefulWidget {
  const _PickerButton({
    required this.mood,
    required this.size,
    required this.onTap,
  });

  final MoodType mood;
  final double size;
  final VoidCallback onTap;

  @override
  State<_PickerButton> createState() => _PickerButtonState();
}

class _PickerButtonState extends State<_PickerButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 150),
          scale: _hovering ? 1.08 : 1.0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MoodFace(mood: widget.mood, size: widget.size),
              verticalSpaceTiny,
              Text(
                widget.mood.label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact note-prompt that pops after a mood is picked.
///
/// Returns the entered description on save, `null` on cancel.
class _MoodNoteDialog extends StatefulWidget {
  const _MoodNoteDialog({required this.mood});

  final MoodType mood;

  @override
  State<_MoodNoteDialog> createState() => _MoodNoteDialogState();
}

class _MoodNoteDialogState extends State<_MoodNoteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                MoodFace(mood: widget.mood, size: 44),
                horizontalSpaceSmall,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Feeling ${widget.mood.label.toLowerCase()}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F2937),
                        ),
                      ),
                      const Text(
                        'Add a note (optional)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            verticalSpaceMedium,
            TextField(
              controller: _controller,
              autofocus: true,
              maxLines: 3,
              maxLength: 140,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: "What's on your mind?",
                hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
                filled: true,
                fillColor: const Color(0xFFF9FAFB),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: widget.mood.accent, width: 2),
                ),
              ),
              onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
            ),
            verticalSpaceSmall,
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(null),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Color(0xFF6B7280)),
                  ),
                ),
                horizontalSpaceSmall,
                ElevatedButton(
                  onPressed: () =>
                      Navigator.of(context).pop(_controller.text.trim()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.mood.accent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                  ),
                  child: const Text(
                    'Save',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal scrolling list of past entries.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.viewModel, required this.controller});

  final HomeViewModel viewModel;
  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    final entries = viewModel.recentEntries;

    if (entries.isEmpty) {
      return const Center(
        child: Text(
          'No moods logged yet — tap a face above to start.',
          style: TextStyle(color: Color(0xFF9CA3AF)),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Cards grow with the window: a wide card takes ~55% of the
        // visible width, a narrow card ~35%. Only a lower clamp so the
        // cards stay readable on tiny phones — no upper clamp, so on a
        // resized desktop window the cards visibly stretch.
        final wideCardWidth =
            math.max(180.0, constraints.maxWidth * 0.55);
        final narrowCardWidth =
            math.max(130.0, constraints.maxWidth * 0.35);
        final faceSize = math.min(64.0, math.max(40.0, wideCardWidth * 0.22));

        return AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            return ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: entries.length,
              separatorBuilder: (_, __) => horizontalSpaceSmall,
              itemBuilder: (context, index) {
                final entry = entries[index];
                final isReplaying = viewModel.replayingIndex == index;
                return _TimelineCard(
                  entry: entry,
                  animationValue: isReplaying ? controller.value : 0,
                  onTap: () => viewModel.replayEntry(index),
                  wideWidth: wideCardWidth,
                  narrowWidth: narrowCardWidth,
                  faceSize: faceSize,
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Compact horizontal card: face on the left, text column on the right.
///
/// Width adapts to the description (cards with a note are wider) and to
/// the available screen width via [wideWidth] / [narrowWidth], so the row
/// looks balanced on phones and tablets alike.
class _TimelineCard extends StatelessWidget {
  const _TimelineCard({
    required this.entry,
    required this.animationValue,
    required this.onTap,
    required this.wideWidth,
    required this.narrowWidth,
    required this.faceSize,
  });

  final MoodEntry entry;
  final double animationValue;
  final VoidCallback onTap;
  final double wideWidth;
  final double narrowWidth;
  final double faceSize;

  @override
  Widget build(BuildContext context) {
    // Same easing as the painter so card+face pulse together.
    final pulse = (animationValue == 0)
        ? 0.0
        : (animationValue < 0.5
            ? animationValue * 2
            : (1 - animationValue) * 2);
    final scale = 1.0 + pulse * 0.1;
    final hasNote = entry.description.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: hasNote ? wideWidth : narrowWidth,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: entry.mood.accent, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: entry.mood.accent.withOpacity(0.15),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              MoodFace(
                mood: entry.mood,
                size: faceSize,
                animation: animationValue,
              ),
              horizontalSpaceSmall,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: entry.mood.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            entry.mood.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: entry.mood.accent,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${_dateLabel(entry.timestamp)} · '
                      '${_timeLabel(entry.timestamp)}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF9CA3AF),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (hasNote) ...[
                      const SizedBox(height: 4),
                      Text(
                        entry.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF1F2937),
                          height: 1.25,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _dateLabel(DateTime ts) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final that = DateTime(ts.year, ts.month, ts.day);
    final diff = today.difference(that).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[ts.month - 1]} ${ts.day}';
  }

  static String _timeLabel(DateTime ts) {
    final h = ts.hour.toString().padLeft(2, '0');
    final m = ts.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
