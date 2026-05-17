import 'dart:convert';

import 'package:flutter_test_app/models/mood_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists mood entries to local storage (localStorage on Flutter web,
/// platform equivalents elsewhere) via [SharedPreferences].
///
/// Kept intentionally small: the view-model holds the in-memory copy and
/// asks this service to read/write the canonical list.
class MoodService {
  static const _storageKey = 'mood_entries_v1';

  /// All entries we have persisted, newest first.
  List<MoodEntry> _entries = [];

  /// In-memory view of the entries, newest first. Safe to read after
  /// [loadEntries] has completed at least once.
  List<MoodEntry> get entries => List.unmodifiable(_entries);

  /// The most recent [count] entries, newest first.
  List<MoodEntry> recent({int count = 7}) =>
      _entries.take(count).toList(growable: false);

  /// Hydrates [_entries] from local storage. Call once on startup.
  Future<void> loadEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_storageKey) ?? const <String>[];
    _entries = raw
        .map((s) => MoodEntry.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  /// Appends a new entry (using [DateTime.now]) and persists. The
  /// [description] is stored as-is; pass an empty string for "no note".
  Future<MoodEntry> logMood(MoodType mood, {String description = ''}) async {
    final entry = MoodEntry(
      mood: mood,
      timestamp: DateTime.now(),
      description: description,
    );
    _entries = [entry, ..._entries];
    await _persist();
    return entry;
  }

  /// Removes the entry whose timestamp matches [timestamp] (timestamps
  /// are unique per log call). No-op if not found.
  Future<void> deleteEntry(DateTime timestamp) async {
    _entries = _entries.where((e) => e.timestamp != timestamp).toList();
    await _persist();
  }

  /// Replaces the description of the entry identified by [timestamp].
  /// Returns the updated entry, or null if no match.
  Future<MoodEntry?> updateDescription(
    DateTime timestamp,
    String description,
  ) async {
    var found = false;
    MoodEntry? updated;
    _entries = _entries.map((e) {
      if (e.timestamp == timestamp) {
        found = true;
        updated = MoodEntry(
          mood: e.mood,
          timestamp: e.timestamp,
          description: description,
        );
        return updated!;
      }
      return e;
    }).toList();
    if (!found) return null;
    await _persist();
    return updated;
  }

  /// Removes every persisted entry. Handy for tests / debug.
  Future<void> clear() async {
    _entries = [];
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = _entries.map((e) => jsonEncode(e.toJson())).toList();
    await prefs.setStringList(_storageKey, raw);
  }
}
