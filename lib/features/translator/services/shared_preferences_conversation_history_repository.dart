import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/conversation_entry.dart';
import 'conversation_history_repository.dart';

class SharedPreferencesConversationHistoryRepository
    implements ConversationHistoryRepository {
  static const String _storageKey = "translator_history_v1";
  static const int _maxItems = 25;

  @override
  Future<List<ConversationEntry>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return <ConversationEntry>[];
    }
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(ConversationEntry.fromJson)
        .toList();
  }

  @override
  Future<void> saveHistory(List<ConversationEntry> history) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = history.take(_maxItems).map((item) => item.toJson()).toList();
    await prefs.setString(_storageKey, jsonEncode(trimmed));
  }

  @override
  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}
