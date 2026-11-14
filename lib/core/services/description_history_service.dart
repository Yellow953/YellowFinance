import 'dart:convert';

import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the descriptions typed on past transactions, per category, so the
/// Add Transaction form can offer them back as one-tap suggestions.
///
/// Stored on the device only: deliberately *not* keyed by account (unlike
/// `UserPrefs`) and never synced to Firestore, so the suggestions are shared by
/// every account signed in on this device and survive sign-out.
class DescriptionHistoryService extends GetxService {
  static const _prefKey = 'description_history_v1';

  /// Suggestions kept per category, most recent first.
  static const maxPerCategory = 8;

  /// Longest description worth remembering as a suggestion.
  static const _maxLength = 40;

  /// Descriptions keyed by `"<type>|<category>"` (income and expense share
  /// category names such as "Other").
  final RxMap<String, List<String>> _history = <String, List<String>>{}.obs;

  /// Loads persisted history. Register with `Get.putAsync`.
  Future<DescriptionHistoryService> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw != null) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _history.assignAll({
          for (final e in decoded.entries)
            e.key: List<String>.from(e.value as List),
        });
      }
    } catch (_) {
      // Corrupt or unreadable history is only a convenience — start empty.
    }
    return this;
  }

  static String _key(String type, String category) => '$type|$category';

  /// Suggestions for [category] of the given transaction [type], newest first.
  /// Reactive when read inside an `Obx`.
  List<String> suggestionsFor(String type, String category) =>
      _history[_key(type, category)] ?? const <String>[];

  /// Records [description] as the newest suggestion for the category.
  ///
  /// Blank or overly long text is ignored; a repeat (case-insensitive) moves to
  /// the front instead of duplicating.
  Future<void> remember({
    required String type,
    required String category,
    required String description,
  }) async {
    final text = description.trim();
    if (text.isEmpty || text.length > _maxLength) return;

    final key = _key(type, category);
    final list = [...(_history[key] ?? const <String>[])]
      ..removeWhere((d) => d.toLowerCase() == text.toLowerCase())
      ..insert(0, text);
    _history[key] = list.take(maxPerCategory).toList();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, jsonEncode(_history));
    } catch (_) {
      // In-memory suggestions still work for this session.
    }
  }
}
