// Model: Handoff, HandoffRole, HandoffStatus (FR-3).

import '../../core/utils/time_formatter.dart';

/// Whether the user is moving out of the unit or into it.
enum HandoffRole {
  /// Leaving the unit; the user lists items.
  movingOut,
  /// Arriving in the unit; the user buys items.
  movingIn;

  /// The `?role=` value used in routes: `moving-out` or `moving-in`.
  String get routeParam => this == movingOut ? 'moving-out' : 'moving-in';

  /// The role for a `?role=` value. Anything but `moving-in` means moving out.
  static HandoffRole fromRouteParam(String? value) => value == 'moving-in' ? movingIn : movingOut;

  /// The role stored as [name]. Anything else reads as moving out.
  static HandoffRole fromName(String? name) => name == movingIn.name ? movingIn : movingOut;
}

/// Where a handoff is in its life.
enum HandoffStatus {
  /// Still in progress. Shown on Home.
  active,
  /// Nothing left to do. Set by a Cloud Function; shown in History.
  completed,
  /// Ended without completing, for example when the user leaves the address.
  closed;

  /// The status stored as [name], or [active] if it is missing or unknown.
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
  /// Creates a handoff for one user and one unit.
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

  /// The handoff's document id.
  final String id;
  /// The id of the user who is moving.
  final String userId;
  /// The id of the building's Address.
  final String addressId;
  /// The id of the unit they move out of or into.
  final String unitId;
  /// Moving out or moving in.
  final HandoffRole role;

  /// The move date and time, in UTC. For moving out it is the exact move-out
  /// time, which ends listings (FR-25) and caps confirmation windows (FR-20).
  /// For moving in it is noon Boston time on the move-in day.
  DateTime moveDate;
  /// When the user added this handoff.
  final DateTime createdAt;
  /// The building's street address.
  final String addressLabel;
  /// The unit's label, for example "Unit 2".
  final String unitLabel;
  /// Active, completed, or closed.
  HandoffStatus status;
  /// When it was completed or closed. Null while active.
  DateTime? closedAt;

  /// True when the user is moving out of the unit.
  bool get isMovingOut => role == HandoffRole.movingOut;
  /// True while the handoff is still in progress.
  bool get isActive => status == HandoffStatus.active;

  /// Calendar days in Boston until the move: 0 on the day, negative after.
  int daysUntilMove(DateTime now) => TimeFormatter.bostonDaysBetween(now, moveDate);

  /// Sets a new move date, stored in UTC.
  void changeMoveDate(DateTime date) => moveDate = date.toUtc();

  /// Ends this handoff without completing it, for example when the user leaves the address.
  void close(DateTime now) {
    status = HandoffStatus.closed;
    closedAt = now;
  }

  /// The Firestore fields for this handoff.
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

  /// Reads a handoff stored under [id].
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
