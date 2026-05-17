import 'package:flutter_test_app/app/app.locator.dart';
import 'package:flutter_test_app/models/mood_entry.dart';
import 'package:flutter_test_app/services/mood_service.dart';
import 'package:stacked/stacked.dart';

/// View-model for the mood tracker screen.
///
/// Holds:
///   * the most recent 7 entries (newest first) for the timeline,
///   * the index of the timeline entry that's currently being "replayed"
///     by the tap-to-animate effect, so the view can scale it up briefly.
class HomeViewModel extends BaseViewModel {
  final _moodService = locator<MoodService>();

  /// How many entries we show in the timeline.
  static const int timelineSize = 7;

  /// Index (into [recentEntries]) of the entry currently animating, or
  /// `null` if nothing is being replayed.
  int? _replayingIndex;
  int? get replayingIndex => _replayingIndex;

  List<MoodEntry> get recentEntries =>
      _moodService.recent(count: timelineSize);

  /// Every entry within the last 7 calendar days — used to feed the
  /// sparkline so days with multiple entries still show their average.
  List<MoodEntry> get entriesLastWeek {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return _moodService.entries
        .where((e) => e.timestamp.isAfter(cutoff))
        .toList(growable: false);
  }

  bool get hasEntries => recentEntries.isNotEmpty;

  /// Called from the view's `onViewModelReady` to hydrate from storage.
  Future<void> initialise() async {
    setBusy(true);
    await _moodService.loadEntries();
    setBusy(false);
    rebuildUi();
  }

  /// Logs a new mood (now) with an optional [description] note, then
  /// replays the freshly-added entry so the user sees feedback that their
  /// tap registered.
  Future<void> logMood(MoodType mood, {String description = ''}) async {
    await _moodService.logMood(mood, description: description);
    rebuildUi();
    replayEntry(0);
  }

  /// Triggers the brief scale-pulse on the timeline entry at [index].
  /// The view drives the actual animation; we just publish which one.
  void replayEntry(int index) {
    if (index < 0 || index >= recentEntries.length) return;
    _replayingIndex = index;
    rebuildUi();
  }

  /// Called by the view when the replay animation completes.
  void onReplayFinished() {
    _replayingIndex = null;
    rebuildUi();
  }

  /// Removes the entry at [index] in [recentEntries].
  Future<void> deleteEntry(int index) async {
    final entries = recentEntries;
    if (index < 0 || index >= entries.length) return;
    await _moodService.deleteEntry(entries[index].timestamp);
    if (_replayingIndex == index) _replayingIndex = null;
    rebuildUi();
  }

  /// Updates the description of the entry at [index] in [recentEntries].
  Future<void> updateEntryDescription(int index, String description) async {
    final entries = recentEntries;
    if (index < 0 || index >= entries.length) return;
    await _moodService.updateDescription(
      entries[index].timestamp,
      description,
    );
    rebuildUi();
  }
}
