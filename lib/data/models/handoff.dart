// Model: Handoff, HandoffRole, HandoffStatus (FR-3).

import '../../core/utils/time_formatter.dart';

enum HandoffRole {
  movingOut,
  movingIn;

  /// The `?role=` value used in routes: `moving-out` or `moving-in`.
  String get routeParam => this == movingOut ? 'moving-out' : 'moving-in';

  static HandoffRole fromRouteParam(String? value) => value == 'moving-in' ? movingIn : movingOut;

  static HandoffRole fromName(String? name) => name == movingIn.name ? movingIn : movingOut;
}

enum HandoffStatus {
  active,
  completed,
  closed;

  static HandoffStatus fromName(String? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => HandoffStatus.active);
}

/// One user moving out of or into one unit (FR-3). A user can have several at
/// once, for example moving out of one apartment and into another.
/// Stored in `handoffs/{id}`.
///
/// [addressLabel] and [unitLabel] are copied from the Address and Unit so Home
/// can show each card without extra reads.
class Handoff {
  Handoff({
    required this.id,
    required this.userId,
    required this.addressId,
    required this.unitId,
    required this.role,
    required this.moveDate,
    required this.createdAt,
    this.addressLabel = '',
    this.unitLabel = '',
    this.status = HandoffStatus.active,
    this.closedAt,
  });

  final String id;
  final String userId;
  final String addressId;
  final String unitId;
  final HandoffRole role;

  /// The move date and time, in UTC. For moving out it is the exact move-out
  /// time, which ends listings (FR-25) and caps confirmation windows (FR-20).
  /// For moving in it is noon Boston time on the move-in day.
  DateTime moveDate;
  final DateTime createdAt;
  final String addressLabel;
  final String unitLabel;
  HandoffStatus status;
  DateTime? closedAt;

  bool get isMovingOut => role == HandoffRole.movingOut;
  bool get isActive => status == HandoffStatus.active;

  /// Calendar days in Boston until the move: 0 on the day, negative after.
  int daysUntilMove(DateTime now) => TimeFormatter.bostonDaysBetween(now, moveDate);

  void changeMoveDate(DateTime date) => moveDate = date.toUtc();

  /// Ends this handoff without completing it, for example when the user leaves the address.
  void close(DateTime now) {
    status = HandoffStatus.closed;
    closedAt = now;
  }

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'addressId': addressId,
        'unitId': unitId,
        'role': role.name,
        'moveDate': moveDate,
        'addressLabel': addressLabel,
        'unitLabel': unitLabel,
        'status': status.name,
        'createdAt': createdAt,
        'closedAt': closedAt,
      };

  factory Handoff.fromMap(String id, Map<String, dynamic> map) {
    final createdAt = map['createdAt'] as DateTime? ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return Handoff(
      id: id,
      userId: map['userId'] as String? ?? '',
      addressId: map['addressId'] as String? ?? '',
      unitId: map['unitId'] as String? ?? '',
      role: HandoffRole.fromName(map['role'] as String?),
      moveDate: (map['moveDate'] as DateTime? ?? createdAt).toUtc(),
      addressLabel: map['addressLabel'] as String? ?? '',
      unitLabel: map['unitLabel'] as String? ?? '',
      status: HandoffStatus.fromName(map['status'] as String?),
      createdAt: createdAt,
      closedAt: map['closedAt'] as DateTime?,
    );
  }
}
