import '../core/errors/app_exception.dart';
import '../data/models/balance_payment.dart';
import '../data/models/deal.dart';
import '../data/models/handoff.dart';
import '../data/models/item.dart';
import '../data/models/move_in_check.dart';
import '../data/models/photo.dart';
import '../data/repositories/deal_repository.dart';
import '../data/repositories/handoff_repository.dart';
import '../data/repositories/move_in_check_repository.dart';
import '../data/repositories/photo_storage.dart';

/// The move-in check (US-7, FR-26). On move-in day the buyer answers "Here" or
/// "Missing" and "Matches photos" or not for every item they bought, then
/// confirms. Confirming marks the items checked and creates one balance per
/// seller, with missing items taken off (FR-28).
///
/// Sellers are told about missing and mismatched items by a Cloud Function
/// (functions/src/movein), since the app can't write alerts.
class MoveInService {
  /// Creates the service with its repositories and photo storage. [clock] sets
  /// the current time in tests.
  MoveInService({
    required this._deals,
    required this._checks,
    required this._handoffs,
    required this._storage,
    DateTime Function()? clock,
  }) : _now = clock ?? (() => DateTime.now().toUtc());

  final DealRepository _deals;
  final MoveInCheckRepository _checks;
  final HandoffRepository _handoffs;
  final PhotoStorage _storage;
  final DateTime Function() _now;

  /// Streams the move-in check for one moving-in handoff, or null before it starts.
  Stream<MoveInCheck?> watchCheck(String buyerHandoffId) => _checks.watchById(buyerHandoffId);

  /// Starts the check, or continues it with any newly sold items added.
  Future<MoveInCheck> start({required String buyerId, required String buyerHandoffId}) async {
    final handoff = await _handoffs.getById(buyerHandoffId);
    if (handoff == null || handoff.userId != buyerId || handoff.role != HandoffRole.movingIn) {
      throw const AppException("We couldn't find this move-in.", kind: AppErrorKind.notFound);
    }
    final existing = await _checks.getById(buyerHandoffId);
    if (existing != null && existing.isConfirmed) return existing;

    final sold = (await _deals.findForBuyer(buyerId))
        .where((d) => d.buyerHandoffId == buyerHandoffId && d.status == DealStatus.sold);
    final check = existing ?? MoveInCheck(id: buyerHandoffId, buyerId: buyerId, addressId: handoff.addressId, entries: []);
    check
      ..syncDeals(sold)
      ..start(_now());
    if (check.entries.isEmpty) {
      throw const AppException('Nothing to check yet. Items show up here once they are yours.',
          kind: AppErrorKind.validation);
    }
    if (existing == null) {
      await _checks.create(check);
    } else {
      await _checks.update(check);
    }
    return check;
  }

  /// Saves the answers so far, so nothing is lost if the app closes (NFR-10).
  Future<void> saveProgress(MoveInCheck check, {required String buyerId}) async {
    _checkOpen(check, buyerId);
    for (final e in check.entries) {
      if ((e.note?.length ?? 0) > MoveInEntry.maxNoteLength) {
        throw const AppException('Keep each note under ${MoveInEntry.maxNoteLength} characters.',
            kind: AppErrorKind.validation);
      }
    }
    await _checks.update(check);
  }

  /// Adds the buyer's own photo next to the seller's.
  Future<MoveInCheck> addPhoto(MoveInCheck check, String dealId, LocalPhoto photo, {required String buyerId}) async {
    _checkOpen(check, buyerId);
    final entry = check.entryFor(dealId);
    if (entry == null) throw const AppException("We couldn't find this item.", kind: AppErrorKind.notFound);
    if (entry.buyerPhotos.length >= MoveInEntry.maxPhotos) {
      throw const AppException('Add up to ${MoveInEntry.maxPhotos} photos per item.', kind: AppErrorKind.validation);
    }
    final saved = await _storage.upload(
      photo,
      folder: listingPhotoFolder(check.addressId, buyerId),
      uploadedBy: buyerId,
      kind: PhotoKind.moveIn,
      order: entry.buyerPhotos.length,
    );
    entry.buyerPhotos.add(saved);
    await _checks.update(check);
    return check;
  }

  /// Confirms the check (FR-26). In one transaction: the items are checked,
  /// and each seller gets a balance with missing items taken off (FR-28). A
  /// seller with nothing left to pay is settled at once.
  Future<List<BalancePayment>> confirm(MoveInCheck check, {required String buyerId, required String buyerName}) async {
    _checkOpen(check, buyerId);
    if (!check.isReadyToConfirm()) {
      throw const AppException('Answer every item first.', kind: AppErrorKind.validation);
    }
    final now = _now();
    return _deals.runTransaction((tx) async {
      final saved = await tx.moveInCheck(check.id);
      if (saved != null && saved.isConfirmed) {
        throw const AppException('You already confirmed this move-in.', kind: AppErrorKind.validation);
      }
      final deals = <String, Deal>{};
      final items = <String, Item>{};
      for (final e in check.entries) {
        final d = await tx.deal(e.dealId);
        final item = await tx.item(e.itemId);
        if (d == null || item == null || d.status != DealStatus.sold) {
          throw const AppException('One of your items changed. Open the check again.', kind: AppErrorKind.validation);
        }
        deals[d.id] = d;
        items[d.id] = item;
      }

      check.confirm(now);
      final payments = <BalancePayment>[];
      for (final balance in check.balancesBySeller()) {
        final payment = BalancePayment.fromCheck(check, balance, buyerName: buyerName, now: now);
        for (final dealId in balance.dealIds) {
          final d = deals[dealId]!..markChecked(now);
          final item = items[dealId]!..markChecked(now);
          if (payment.status == PaymentStatus.nothingToPay) {
            d.complete(now);
            item.markCompleted(now);
          }
          tx
            ..saveDeal(d)
            ..saveItem(item);
        }
        tx.savePayment(payment);
        payments.add(payment);
      }
      tx.saveMoveInCheck(check);
      return payments;
    });
  }

  static void _checkOpen(MoveInCheck check, String buyerId) {
    if (check.buyerId != buyerId) {
      throw const AppException('Only the buyer can do the move-in check.', kind: AppErrorKind.permission);
    }
    if (check.isConfirmed) {
      throw const AppException('You already confirmed this move-in.', kind: AppErrorKind.validation);
    }
  }
}
