import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test_app/models/mood_entry.dart';
import 'package:flutter_test_app/ui/common/ui_helpers.dart';
import 'package:flutter_test_app/ui/widgets/common/mood_face/mood_face.dart';
import 'package:flutter_test_app/ui/widgets/common/mood_sparkline/mood_sparkline.dart';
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
  final FocusNode _shortcutsFocus = FocusNode(debugLabel: 'mood-shortcuts');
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
    // Claim focus on first frame so the digit shortcuts work without
    // the user clicking the page first.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _shortcutsFocus.requestFocus();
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
    _shortcutsFocus.dispose();
    super.dispose();
  }

  /// Maps digits 1–5 to the five mood types in picker order.
  /// Returns true when the event was consumed.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    // Don't steal keys while a dialog (with its own focus) is open.
    if (ModalRoute.of(context)?.isCurrent != true)
      return KeyEventResult.ignored;

    final map = <LogicalKeyboardKey, MoodType>{
      LogicalKeyboardKey.digit1: MoodType.veryHappy,
      LogicalKeyboardKey.digit2: MoodType.happy,
      LogicalKeyboardKey.digit3: MoodType.neutral,
      LogicalKeyboardKey.digit4: MoodType.sad,
      LogicalKeyboardKey.digit5: MoodType.verySad,
      LogicalKeyboardKey.numpad1: MoodType.veryHappy,
      LogicalKeyboardKey.numpad2: MoodType.happy,
      LogicalKeyboardKey.numpad3: MoodType.neutral,
      LogicalKeyboardKey.numpad4: MoodType.sad,
      LogicalKeyboardKey.numpad5: MoodType.verySad,
    };
    final mood = map[event.logicalKey];
    if (mood == null) return KeyEventResult.ignored;
    _handlePick(mood);
    return KeyEventResult.handled;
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

  Future<void> _handleEdit(int index, MoodEntry entry) async {
    final note = await showDialog<String?>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.35),
      builder: (_) => _MoodNoteDialog(
        mood: entry.mood,
        initialText: entry.description,
        isEdit: true,
      ),
    );
    if (note == null) return;
    await widget.viewModel.updateEntryDescription(index, note);
  }

  Future<void> _handleDelete(int index, MoodEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text('Delete this entry?'),
        content: Text(
          'This will remove your ${entry.mood.label.toLowerCase()} '
          'entry. This can\'t be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.viewModel.deleteEntry(index);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    return Focus(
      focusNode: _shortcutsFocus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Padding(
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
            verticalSpaceSmall,
            const Center(
              child: Text(
                'Tip: press 1–5 to log fast · Enter to save · Esc to cancel',
                style: TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
              ),
            ),
            verticalSpaceLarge,
            if (vm.hasEntries) ...[
              const Text(
                'This week',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1F2937),
                ),
              ),
              verticalSpaceSmall,
              Container(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: MoodSparkline(entries: vm.entriesLastWeek),
              ),
              verticalSpaceLarge,
            ],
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
            Expanded(
              child: SingleChildScrollView(
                child: _Timeline(
                  viewModel: vm,
                  controller: _controller,
                  onEdit: _handleEdit,
                  onDelete: _handleDelete,
                ),
              ),
            ),
          ],
        ),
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

/// Compact note-prompt that pops after a mood is picked, or when editing
/// an existing entry. Returns the entered description on save, `null` on
/// cancel.
class _MoodNoteDialog extends StatefulWidget {
  const _MoodNoteDialog({
    required this.mood,
    this.initialText = '',
    this.isEdit = false,
  });

  final MoodType mood;
  final String initialText;
  final bool isEdit;

  @override
  State<_MoodNoteDialog> createState() => _MoodNoteDialogState();
}

class _MoodNoteDialogState extends State<_MoodNoteDialog> {
  late final _controller = TextEditingController(text: widget.initialText);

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
                        widget.isEdit
                            ? 'Edit note'
                            : 'Feeling ${widget.mood.label.toLowerCase()}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F2937),
                        ),
                      ),
                      Text(
                        widget.isEdit
                            ? widget.mood.label.toLowerCase()
                            : 'Add a note (optional)',
                        style: const TextStyle(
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

/// Wrapping grid of past entries.
///
/// We pick how many cards fit per row from the available width, divide
/// the width by that count, and let [Wrap] reflow when the user resizes
/// the window. Cards never get cut off — they just move to the next row.
class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.viewModel,
    required this.controller,
    required this.onEdit,
    required this.onDelete,
  });

  final HomeViewModel viewModel;
  final AnimationController controller;
  final Future<void> Function(int index, MoodEntry entry) onEdit;
  final Future<void> Function(int index, MoodEntry entry) onDelete;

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
        const gap = 10.0;
        const minCard = 150.0; // narrowest card before we drop a column

        // How many cards can we honestly fit in one row?
        final width = constraints.maxWidth;
        final maxColumns = ((width + gap) / (minCard + gap)).floor();
        final columns = maxColumns.clamp(1, entries.length);

        // Divide the width evenly between those columns.
        final cardWidth = (width - gap * (columns - 1)) / columns;
        final faceSize = (cardWidth * 0.32).clamp(40.0, 64.0);

        return AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (int i = 0; i < entries.length; i++)
                  _TimelineCard(
                    entry: entries[i],
                    animationValue:
                        viewModel.replayingIndex == i ? controller.value : 0,
                    onTap: () => viewModel.replayEntry(i),
                    onEdit: () => onEdit(i, entries[i]),
                    onDelete: () => onDelete(i, entries[i]),
                    width: cardWidth,
                    faceSize: faceSize,
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Compact horizontal card: face on the left, text column on the right.
///
/// Width is decided by [_Timeline] based on how many cards fit per row,
/// so cards always reflow cleanly when the window is resized.
///
/// On hover (web/desktop), edit + delete buttons fade in on the top-right.
class _TimelineCard extends StatefulWidget {
  const _TimelineCard({
    required this.entry,
    required this.animationValue,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.width,
    required this.faceSize,
  });

  final MoodEntry entry;
  final double animationValue;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final double width;
  final double faceSize;

  @override
  State<_TimelineCard> createState() => _TimelineCardState();
}

class _TimelineCardState extends State<_TimelineCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final animationValue = widget.animationValue;
    // Same easing as the painter so card+face pulse together.
    final pulse = (animationValue == 0)
        ? 0.0
        : (animationValue < 0.5
            ? animationValue * 2
            : (1 - animationValue) * 2);
    final scale = 1.0 + pulse * 0.1;
    final hasNote = entry.description.isNotEmpty;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Transform.scale(
          scale: scale,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: widget.width,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                      size: widget.faceSize,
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
              // Hover-revealed action buttons (edit / delete).
              Positioned(
                top: 4,
                right: 4,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: _hovering ? 1 : 0,
                  child: IgnorePointer(
                    ignoring: !_hovering,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _CardActionButton(
                          icon: Icons.edit_outlined,
                          tooltip: 'Edit note',
                          onTap: widget.onEdit,
                        ),
                        const SizedBox(width: 2),
                        _CardActionButton(
                          icon: Icons.close,
                          tooltip: 'Delete',
                          onTap: widget.onDelete,
                          danger: true,
                        ),
                      ],
                    ),
                  ),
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

/// Small circular icon button used in the timeline card's hover overlay.
class _CardActionButton extends StatelessWidget {
  const _CardActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        elevation: 1,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(
              icon,
              size: 14,
              color: danger ? Colors.red : const Color(0xFF6B7280),
            ),
          ),
        ),
      ),
    );
  }
}
