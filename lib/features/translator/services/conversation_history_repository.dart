import '../models/conversation_entry.dart';

abstract class ConversationHistoryRepository {
  Future<List<ConversationEntry>> loadHistory();

  Future<void> saveHistory(List<ConversationEntry> history);

  Future<void> clearHistory();
}
