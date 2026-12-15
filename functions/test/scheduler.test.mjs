// Tests for the scheduled jobs in src/scheduler, against the local Firestore
// emulator: `npm test` in functions/ (builds first). Uses a demo project, so
// nothing touches the real database.

import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { initializeApp } from 'firebase-admin/app';
import { Timestamp, getFirestore } from 'firebase-admin/firestore';

import { completeFinishedMoveIns, completeFinishedMoveOuts, expireDueItems } from '../lib/scheduler/expireListings.js';
import { sendExpiryReminders } from '../lib/scheduler/remindBeforeExpiry.js';
import { syncListingsToMoveOut } from '../lib/scheduler/syncMoveOut.js';
import { runConfirmationJobs } from '../lib/scheduler/timeOutConfirmations.js';

const PROJECT = 'demo-handoff-functions';
initializeApp({ projectId: PROJECT });
const db = getFirestore();

const HOUR = 60 * 60 * 1000;
const NOW = Timestamp.fromDate(new Date('2026-08-30T14:00:00Z'));
const at = (hours) => Timestamp.fromMillis(NOW.toMillis() + hours * HOUR);

async function clearFirestore() {
  const host = process.env.FIRESTORE_EMULATOR_HOST;
  const res = await fetch(`http://${host}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, { method: 'DELETE' });
  assert.ok(res.ok, 'emulator cleared');
}

const get = async (path) => (await db.doc(path).get()).data();
const alerts = async () => (await db.collection('notifications').get()).docs.map((d) => d.data());

const item = (over = {}) => ({
  sellerId: 'maya', sellerHandoffId: 'h-maya', addressId: 'addr', unitId: 'addr_2', unitLabel: 'Unit 2',
  title: 'Bed frame', status: 'available', acceptedRequestId: null, acceptedBuyerId: null, dealId: null,
  expiresAt: at(30), createdAt: at(-48), ...over,
});

const request = (buyerId, over = {}) => ({
  itemId: 'bed', sellerId: 'maya', buyerId, buyerName: buyerId, status: 'open', queuePosition: null,
  dealId: null, createdAt: at(-10), updatedAt: at(-10), closedAt: null, ...over,
});

const deal = (over = {}) => ({
  itemId: 'bed', requestId: 'r-arjun', sellerId: 'maya', buyerId: 'arjun', status: 'awaitingConfirmation',
  advance: { requestedCents: 1000 }, createdAt: at(-23), confirmBy: at(1), queuedRequestIds: ['r-priya'],
  itemTitle: 'Bed frame', sellerName: 'Maya C.', buyerName: 'Arjun R.', ...over,
});

/** Maya accepted Arjun's request on her bed frame; Priya waits in line. */
async function seedDeal({ dealOver = {}, itemOver = {} } = {}) {
  await db.doc('items/bed').set(item({
    status: 'accepted', acceptedRequestId: 'r-arjun', acceptedBuyerId: 'arjun', dealId: 'deal', ...itemOver,
  }));
  await db.doc('requests/r-arjun').set(request('arjun', { status: 'accepted', dealId: 'deal' }));
  await db.doc('requests/r-priya').set(request('priya', { status: 'queued', queuePosition: 1, dealId: 'deal' }));
  await db.doc('deals/deal').set(deal(dealOver));
}

beforeEach(clearFirestore);

describe('confirmation window (FR-20)', () => {
  test('an overdue deal times out: item and line reopen, and all three people are told', async () => {
    await seedDeal({ dealOver: { confirmBy: at(-1) } });

    assert.deepEqual(await runConfirmationJobs(db, NOW), { warned: 0, timedOut: 1 });

    assert.equal((await get('deals/deal')).status, 'timedOut');
    assert.deepEqual((await get('deals/deal')).queuedRequestIds, []);
    assert.equal((await get('requests/r-arjun')).status, 'timedOut');
    const bed = await get('items/bed');
    assert.deepEqual([bed.status, bed.acceptedBuyerId, bed.dealId], ['available', null, null]);
    const priya = await get('requests/r-priya');
    assert.deepEqual([priya.status, priya.queuePosition, priya.dealId], ['open', null, null]);

    const sent = await alerts();
    assert.deepEqual(sent.map((a) => `${a.userId}:${a.type}`).sort(),
      ['arjun:confirmWindowEnded', 'maya:confirmWindowEnded', 'priya:itemReopened']);
    assert.ok(sent.every((a) => a.read === false && a.pushed === false && a.createdAt.isEqual(NOW)));
  });

  test("at the seller's move-out the item expires and the line closes (FR-25)", async () => {
    await seedDeal({ dealOver: { confirmBy: at(-1) }, itemOver: { expiresAt: at(-1) } });
    await runConfirmationJobs(db, NOW);

    assert.equal((await get('items/bed')).status, 'expired');
    assert.equal((await get('requests/r-priya')).status, 'closed');
    assert.ok(!(await alerts()).some((a) => a.type === 'itemReopened'));
  });

  test('a deal with under 3 hours left warns the buyer once', async () => {
    await seedDeal({ dealOver: { confirmBy: at(2) } });

    assert.deepEqual(await runConfirmationJobs(db, NOW), { warned: 1, timedOut: 0 });
    assert.deepEqual(await runConfirmationJobs(db, NOW), { warned: 0, timedOut: 0 });

    const sent = await alerts();
    assert.equal(sent.length, 1);
    assert.equal(sent[0].type, 'confirmWindowEnding');
    assert.match(sent[0].body, /^Send the advance for Bed frame by Aug 30, 12:00 PM Boston/);
    assert.equal((await get('deals/deal')).status, 'awaitingConfirmation');
  });

  test('deals with time left, or already ended, are left alone', async () => {
    await seedDeal({ dealOver: { confirmBy: at(10) } });
    await db.doc('deals/other').set(deal({ status: 'passed', confirmBy: at(-5) }));

    assert.deepEqual(await runConfirmationJobs(db, NOW), { warned: 0, timedOut: 0 });
    assert.equal((await get('items/bed')).status, 'accepted');
    assert.equal((await alerts()).length, 0);
  });
});

describe('listing expiry (FR-25)', () => {
  test('unsold items expire at move-out; open requests close; seller told once per move-out', async () => {
    await db.doc('items/bed').set(item({ expiresAt: at(-1) }));
    await db.doc('items/desk').set(item({ title: 'Desk', expiresAt: at(-1) }));
    await db.doc('requests/r-arjun').set(request('arjun'));
    await db.doc('requests/r-priya').set(request('priya', { status: 'countered' }));
    await db.doc('requests/r-old').set(request('leo', { status: 'withdrawn' }));

    assert.equal(await expireDueItems(db, NOW), 2);

    assert.equal((await get('items/bed')).status, 'expired');
    assert.equal((await get('items/desk')).status, 'expired');
    assert.equal((await get('requests/r-arjun')).status, 'closed');
    assert.equal((await get('requests/r-priya')).status, 'closed');
    assert.equal((await get('requests/r-old')).status, 'withdrawn');

    const sent = await alerts();
    const seller = sent.filter((a) => a.userId === 'maya');
    assert.equal(seller.length, 1);
    assert.equal(seller[0].title, '2 unsold items expired');
    assert.deepEqual([seller[0].refType, seller[0].refId], ['handoff', 'h-maya']);
    assert.deepEqual(sent.filter((a) => a.userId !== 'maya').map((a) => a.userId).sort(), ['arjun', 'priya']);
  });

  test('items with time left, sold items, and accepted items are not expired here', async () => {
    await db.doc('items/later').set(item({ expiresAt: at(5) }));
    await db.doc('items/sold').set(item({ status: 'sold', expiresAt: at(-1) }));
    await db.doc('items/held').set(item({ status: 'accepted', expiresAt: at(-1) }));

    assert.equal(await expireDueItems(db, NOW), 0);
    assert.equal((await get('items/later')).status, 'available');
    assert.equal((await get('items/sold')).status, 'sold');
    assert.equal((await get('items/held')).status, 'accepted');
    assert.equal((await alerts()).length, 0);
  });
});

describe('3-day reminder (FR-25)', () => {
  const move = (over = {}) => ({ userId: 'maya', role: 'movingOut', status: 'active', moveDate: at(48), ...over });

  test('a seller with unsold items is reminded once per move-out time', async () => {
    await db.doc('handoffs/h-maya').set(move());
    await db.doc('items/bed').set(item());
    await db.doc('items/lamp').set(item({ status: 'accepted' }));
    await db.doc('items/desk').set(item({ status: 'sold' }));

    assert.equal(await sendExpiryReminders(db, NOW), 1);
    assert.equal(await sendExpiryReminders(db, NOW), 0, 'not twice');
    const [reminder] = await alerts();
    assert.equal(reminder.type, 'expiryReminder');
    assert.equal(reminder.title, '2 unsold items expire soon');
    assert.match(reminder.body, /Sep 1, 10:00 AM Boston/);

    await db.doc('handoffs/h-maya').update({ moveDate: at(60) });
    assert.equal(await sendExpiryReminders(db, NOW), 1, 'a new move-out time gets a new reminder');
  });

  test('no reminder too early, when nothing is unsold, or for moving in', async () => {
    await db.doc('handoffs/h-early').set(move({ moveDate: at(5 * 24) }));
    await db.doc('handoffs/h-maya').set(move());
    await db.doc('items/sold').set(item({ status: 'sold' }));
    await db.doc('handoffs/h-in').set(move({ userId: 'arjun', role: 'movingIn' }));

    assert.equal(await sendExpiryReminders(db, NOW), 0);
    assert.equal((await alerts()).length, 0);
    assert.ok((await get('handoffs/h-maya')).expiryReminderFor.isEqual(at(48)), 'checked, so not checked again');
  });
});

describe('move-out changes (FR-20, FR-25)', () => {
  test("listings and a waiting deal's deadline follow the new move-out", async () => {
    await seedDeal({ dealOver: { createdAt: at(-2), confirmBy: at(22) } });
    await db.doc('items/desk').set(item({ title: 'Desk' }));
    await db.doc('items/sold').set(item({ status: 'sold' }));

    // Maya moves out earlier: in 5 hours, before the 24-hour deadline.
    assert.equal(await syncListingsToMoveOut(db, 'h-maya', at(5)), 2);

    assert.ok((await get('items/bed')).expiresAt.isEqual(at(5)));
    assert.ok((await get('items/desk')).expiresAt.isEqual(at(5)));
    assert.ok((await get('items/sold')).expiresAt.isEqual(at(30)), 'sold items keep their date');
    const d = await get('deals/deal');
    assert.ok(d.confirmBy.isEqual(at(5)));
    assert.equal(d.windowEndsAtMoveOut, true);

    // Then later again: the deadline goes back to 24 hours after acceptance.
    await syncListingsToMoveOut(db, 'h-maya', at(100));
    const again = await get('deals/deal');
    assert.ok(again.confirmBy.isEqual(at(22)));
    assert.equal(again.windowEndsAtMoveOut, false);
  });
});

describe('finished moves-out (FR-39)', () => {
  const move = (over = {}) => ({ userId: 'maya', role: 'movingOut', status: 'active', moveDate: at(-2), ...over });

  test('a move-out whose time has passed and whose items are all finished is completed', async () => {
    await db.doc('handoffs/h-maya').set(move());
    await db.doc('items/bed').set(item({ status: 'completed' }));
    await db.doc('items/lamp').set(item({ status: 'expired' }));
    await db.doc('items/old').set(item({ status: 'removed' }));

    assert.equal(await completeFinishedMoveOuts(db, NOW), 1);
    const h = await get('handoffs/h-maya');
    assert.equal(h.status, 'completed');
    assert.ok(h.closedAt.isEqual(NOW));
  });

  test('waits while an item is still being paid for, or before the move-out', async () => {
    await db.doc('handoffs/h-maya').set(move());
    await db.doc('items/bed').set(item({ status: 'checked' }));
    await db.doc('handoffs/h-later').set(move({ moveDate: at(5) }));

    assert.equal(await completeFinishedMoveOuts(db, NOW), 0);
    assert.equal((await get('handoffs/h-maya')).status, 'active');
    assert.equal((await get('handoffs/h-later')).status, 'active');
  });
});

describe('finished moves-in (FR-39)', () => {
  const move = (over = {}) => ({ userId: 'arjun', role: 'movingIn', status: 'active', moveDate: at(-25), ...over });
  const deal = (status) => ({ buyerHandoffId: 'h-arjun', sellerId: 'maya', itemId: 'bed', status });

  test('a day after move-in day, a move-in with nothing bought is completed', async () => {
    await db.doc('handoffs/h-arjun').set(move());
    await db.doc('deals/passed').set(deal('passed'));
    await db.doc('deals/cancelled').set(deal('cancelled'));

    assert.equal(await completeFinishedMoveIns(db, NOW), 1);
    const h = await get('handoffs/h-arjun');
    assert.equal(h.status, 'completed');
    assert.ok(h.closedAt.isEqual(NOW));
  });

  test('waits on move-in day, while a deal is open, or while a balance is unpaid', async () => {
    await db.doc('handoffs/h-today').set(move({ moveDate: at(-2) }));
    await db.doc('handoffs/h-arjun').set(move());
    await db.doc('deals/d1').set(deal('sold'));
    await db.doc('handoffs/h-owes').set(move());
    await db.doc('balancePayments/h-owes_maya').set({ buyerHandoffId: 'h-owes', status: 'markedPaid' });

    assert.equal(await completeFinishedMoveIns(db, NOW), 0);
    for (const id of ['h-today', 'h-arjun', 'h-owes']) assert.equal((await get(`handoffs/${id}`)).status, 'active', id);
  });

  test('a move-out is never completed this way', async () => {
    await db.doc('handoffs/h-maya').set(move({ userId: 'maya', role: 'movingOut' }));
    await db.doc('items/bed').set(item({ status: 'available' }));
    assert.equal(await completeFinishedMoveIns(db, NOW), 0);
  });
});
