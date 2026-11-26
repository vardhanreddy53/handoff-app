// In-memory fakes for tests that need real behavior instead of stubs.

import 'dart:async';

import 'package:handoff/data/models/balance_payment.dart';
import 'package:handoff/data/models/cancellation.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/move_in_check.dart';
import 'package:handoff/data/models/request.dart';
import 'package:handoff/data/repositories/deal_repository.dart';

/// Items, requests, deals, and cancellations kept in memory. Every read
/// returns a copy, so a change counts only once it is saved.
class FakeStore {
  final Map<String, Item> items = {};
  final Map<String, Request> requests = {};
  final Map<String, Deal> deals = {};
  final List<Cancellation> cancellations = [];
  final Map<String, MoveInCheck> checks = {};
  final Map<String, BalancePayment> payments = {};

  void put({Item? item, Iterable<Request> requests = const [], Deal? deal}) {
    if (item != null) items[item.id] = _copyItem(item);
    for (final r in requests) {
      this.requests[r.id] = _copyRequest(r);
    }
    if (deal != null) deals[deal.id] = _copyDeal(deal);
  }

  Item item(String id) => _copyItem(items[id]!);
  Request request(String id) => _copyRequest(requests[id]!);
  Deal deal(String id) => _copyDeal(deals[id]!);
  MoveInCheck check(String id) => _copyCheck(checks[id]!);
  BalancePayment payment(String id) => _copyPayment(payments[id]!);
}

MoveInCheck _copyCheck(MoveInCheck c) => MoveInCheck.fromMap(c.id, c.toMap());
BalancePayment _copyPayment(BalancePayment p) => BalancePayment.fromMap(p.toMap());

Item _copyItem(Item i) => Item.fromMap(i.id, i.toMap());
Request _copyRequest(Request r) => Request.fromMap(r.id, r.toMap());
Deal _copyDeal(Deal d) => Deal.fromMap(d.id, d.toMap());

/// A [DealRepository] whose transactions apply all their writes at the end,
/// or none if the action throws, like Firestore.
class FakeDealRepository implements DealRepository {
  FakeDealRepository([FakeStore? store]) : store = store ?? FakeStore();

  final FakeStore store;
  int _ids = 0;
  int transactions = 0;

  @override
  String newId() => 'deal${++_ids}';

  @override
  Future<T> runTransaction<T>(Future<T> Function(DealTransaction tx) action) async {
    transactions++;
    final tx = _FakeTransaction(store);
    final result = await action(tx);
    for (final write in tx.writes) {
      write();
    }
    return result;
  }

  @override
  Future<Deal?> getById(String id) async => store.deals[id] == null ? null : store.deal(id);

  @override
  Stream<Deal?> watchById(String id) => Stream.value(store.deals[id] == null ? null : store.deal(id));

  @override
  Future<String> create(Deal entity) async {
    store.put(deal: entity);
    return entity.id;
  }

  @override
  Future<void> update(Deal entity) async => store.put(deal: entity);

  @override
  Future<void> delete(String id) async => store.deals.remove(id);

  @override
  Stream<List<Deal>> watchForBuyer(String buyerId) =>
      Stream.value(store.deals.values.where((d) => d.buyerId == buyerId).map(_copyDeal).toList());

  @override
  Future<List<Deal>> findForBuyer(String buyerId) async =>
      store.deals.values.where((d) => d.buyerId == buyerId).map(_copyDeal).toList();

  @override
  Stream<List<Deal>> watchForSeller(String sellerId) =>
      Stream.value(store.deals.values.where((d) => d.sellerId == sellerId).map(_copyDeal).toList());
}

class _FakeTransaction implements DealTransaction {
  _FakeTransaction(this.store);

  final FakeStore store;
  final List<void Function()> writes = [];

  @override
  Future<Item?> item(String id) async => store.items[id] == null ? null : store.item(id);

  @override
  Future<Request?> request(String id) async => store.requests[id] == null ? null : store.request(id);

  @override
  Future<Deal?> deal(String id) async => store.deals[id] == null ? null : store.deal(id);

  @override
  void saveItem(Item item) {
    final copy = _copyItem(item);
    writes.add(() => store.items[copy.id] = copy);
  }

  @override
  void saveRequest(Request request) {
    final copy = _copyRequest(request);
    writes.add(() => store.requests[copy.id] = copy);
  }

  @override
  void saveDeal(Deal deal) {
    final copy = _copyDeal(deal);
    writes.add(() => store.deals[copy.id] = copy);
  }

  @override
  void addCancellation(Cancellation cancellation) => writes.add(() => store.cancellations.add(cancellation));

  @override
  void setQueuedStatus(String requestId, RequestStatus status, DateTime now) {
    writes.add(() {
      final r = store.requests[requestId]!;
      if (status == RequestStatus.open) {
        r.requeue(now);
      } else {
        r.close(now);
      }
    });
  }

  @override
  Future<MoveInCheck?> moveInCheck(String id) async => store.checks[id] == null ? null : store.check(id);

  @override
  Future<BalancePayment?> payment(String id) async => store.payments[id] == null ? null : store.payment(id);

  @override
  void saveMoveInCheck(MoveInCheck check) {
    final copy = _copyCheck(check);
    writes.add(() => store.checks[copy.id] = copy);
  }

  @override
  void savePayment(BalancePayment payment) {
    final copy = _copyPayment(payment);
    writes.add(() => store.payments[copy.id] = copy);
  }

  @override
  void removeFromQueue(String dealId, String requestId) =>
      writes.add(() => store.deals[dealId]!.queuedRequestIds.remove(requestId));
}
