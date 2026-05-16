import 'package:flutter/material.dart';

/// The five mood expressions a user can log.
///
/// Visually distinct on purpose: mouth-arc sweep, eyebrow angle and eye
/// shape all vary across the values, so [MoodFacePainter] can render each
/// one with primitives only (no emoji, icons or bitmaps).
enum MoodType {
  veryHappy,
  happy,
  neutral,
  sad,
  verySad,
}

extension MoodTypeX on MoodType {
  /// Short label shown under the picker buttons.
  String get label {
    switch (this) {
      case MoodType.veryHappy:
        return 'Great';
      case MoodType.happy:
        return 'Good';
      case MoodType.neutral:
        return 'Okay';
      case MoodType.sad:
        return 'Low';
      case MoodType.verySad:
        return 'Awful';
    }
  }

  /// Accent colour used for the timeline card border and dot.
  Color get accent {
    switch (this) {
      case MoodType.veryHappy:
        return const Color(0xFF22C55E); // green
      case MoodType.happy:
        return const Color(0xFF84CC16); // lime
      case MoodType.neutral:
        return const Color(0xFFFBBF24); // amber
      case MoodType.sad:
        return const Color(0xFFF97316); // orange
      case MoodType.verySad:
        return const Color(0xFFEF4444); // red
    }
  }
}

/// A single mood log entry.
@immutable
class MoodEntry {
  const MoodEntry({
    required this.mood,
    required this.timestamp,
    this.description = '',
  });

  final MoodType mood;
  final DateTime timestamp;

  /// Optional free-text note the user attached when logging this mood.
  /// Empty string when unset.
  final String description;

  Map<String, dynamic> toJson() => {
        'mood': mood.name,
        'timestamp': timestamp.toIso8601String(),
        'description': description,
      };

  factory MoodEntry.fromJson(Map<String, dynamic> json) => MoodEntry(
        mood: MoodType.values.firstWhere(
          (m) => m.name == json['mood'],
          orElse: () => MoodType.neutral,
        ),
        timestamp: DateTime.parse(json['timestamp'] as String),
        // Older entries (pre-description) decode with an empty string.
        description: (json['description'] as String?) ?? '',
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MoodEntry &&
          other.mood == mood &&
          other.timestamp == timestamp &&
          other.description == description;

  @override
  int get hashCode => Object.hash(mood, timestamp, description);
}
