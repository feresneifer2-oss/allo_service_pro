/// Lifecycle state of a request-bound chat room.
enum ChatStatus { active, closed }

/// Why a chat room is unavailable right now (drives UI messaging).
enum ChatClosureReason { none, adminClosed, expired }

/// A chat room opens when an order is accepted (10 tokens deducted) and closes
/// at [expiresAt], counted from the appointment, or earlier by the admin.
class ChatSession {
  final String requestId;
  final bool active;
  final DateTime activatedAt;
  final DateTime? closedAt;
  final DateTime expiresAt;

  const ChatSession({
    required this.requestId,
    this.active = true,
    required this.activatedAt,
    this.closedAt,
    required this.expiresAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  /// Whole hours remaining before the automatic closure.
  int get hoursUntilAutoClose {
    final d = expiresAt.difference(DateTime.now());
    return d.isNegative ? 0 : d.inHours;
  }

  /// Whole minutes remaining (used for the final-hour countdown).
  int get minutesUntilAutoClose {
    final d = expiresAt.difference(DateTime.now());
    return d.isNegative ? 0 : d.inMinutes;
  }
}
