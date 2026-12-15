import '../core/errors/app_exception.dart';
import '../data/models/deal.dart';
import '../data/models/handoff.dart';
import '../data/models/item.dart';
import '../data/repositories/deal_repository.dart';
import '../data/repositories/handoff_repository.dart';
import '../data/repositories/item_repository.dart';
import '../data/repositories/request_repository.dart';
import 'listing_service.dart';
import 'request_service.dart';

/// Deleting a move from Home (FR-3), for example after adding the wrong
/// address. A user has at most one move-out and one move-in at a time
/// (AddressService.join), so deleting one lets them add another.
///
/// Deleting is refused while a deal on that move is still going, so nobody is
/// left with half a handoff. Otherwise:
/// - Moving out: unsold listings come off Browse, like "Remove item".
/// - Moving in: open requests are withdrawn, and requests in line leave the line.
///
/// The Handoff is closed, not erased, so History keeps it.
class HandoffService {
  /// Creates the service with its repositories and the listing and request
  /// services. [clock] sets the current time in tests.
  HandoffService({
    required this._handoffs,
    required this._items,
    required this._requests,
    required this._deals,
    required this._listings,
    required this._requestService,
    DateTime Function()? clock,
  }) : _now = clock ?? (() => DateTime.now().toUtc());

  final HandoffRepository _handoffs;
  final ItemRepository _items;
  final RequestRepository _requests;
  final DealRepository _deals;
  final ListingService _listings;
  final RequestService _requestService;
  final DateTime Function() _now;

  /// Item states that mean a deal on the item is still going.
  static const Set<ItemStatus> _inDeal = {
    ItemStatus.accepted,
    ItemStatus.advancePending,
    ItemStatus.sold,
    ItemStatus.checked,
  };

  /// Deal states that mean the buyer's side isn't finished.
  static const Set<DealStatus> _dealGoing = {
    DealStatus.awaitingConfirmation,
    DealStatus.advancePending,
    DealStatus.sold,
    DealStatus.checked,
  };

  /// Deletes [handoff] for its owner [userId], as described above.
  ///
  /// Throws [AppException] if [userId] doesn't own it or a deal on it is still going.
  Future<void> delete(Handoff handoff, {required String userId}) async {
    if (handoff.userId != userId) {
      throw const AppException('Only you can delete your move.', kind: AppErrorKind.permission);
    }
    if (!handoff.isActive) return;

    if (handoff.isMovingOut) {
      final items = (await _items.watchForSeller(userId).first).where((i) => i.sellerHandoffId == handoff.id).toList();
      if (items.any((i) => _inDeal.contains(i.status))) {
        throw const AppException(
          'An item from this move is in a deal. Finish or cancel the deal first.',
          kind: AppErrorKind.validation,
        );
      }
      // Remove before closing: the rules only let a seller change items under an active move.
      for (final item in items.where((i) => i.isEditable)) {
        await _listings.removeItem(item, userId: userId);
      }
    } else {
      final deals = await _deals.findForBuyer(userId);
      if (deals.any((d) => d.buyerHandoffId == handoff.id && _dealGoing.contains(d.status))) {
        throw const AppException(
          'You have a deal for this move. Finish or cancel it first.',
          kind: AppErrorKind.validation,
        );
      }
      final requests = await _requests.watchForBuyer(userId).first;
      for (final request in requests.where((r) => r.buyerHandoffId == handoff.id && r.canWithdraw)) {
        await _requestService.withdraw(request, buyerId: userId);
      }
    }

    handoff.close(_now());
    await _handoffs.update(handoff);
  }
}
