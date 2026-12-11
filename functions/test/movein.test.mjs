// Tests for src/movein against the local Firestore emulator: `npm test` in functions/.

import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { initializeApp } from 'firebase-admin/app';
import { Timestamp, getFirestore } from 'firebase-admin/firestore';

import { alertsFor, completeBuyerHandoffIfSettled, money, onBalanceWritten } from '../lib/movein/settleHandoff.js';
import { dropCancelledDeal } from '../lib/movein/dropCancelledDeal.js';

// Its own project, so it never clears data the other test file is using.
const PROJECT = 'demo-handoff-movein';
initializeApp({ projectId: PROJECT });
const db = getFirestore();
const NOW = Timestamp.fromDate(new Date('2026-09-01T18:00:00Z'));

async function clearFirestore() {
  const host = process.env.FIRESTORE_EMULATOR_HOST;
  const res = await fetch(`http://${host}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, { method: 'DELETE' });
  assert.ok(res.ok);
}

const line = (over = {}) => ({ dealId: 'd1', itemId: 'bed', itemTitle: 'Bed frame', missing: false, mismatch: false, note: null, ...over });

const payment = (over = {}) => ({
  buyerId: 'arjun', sellerId: 'maya', buyerHandoffId: 'h-arjun', buyerName: 'Arjun R.', sellerName: 'Maya C.',
  amountCents: 3000, status: 'due', method: null, lines: [line()], ...over,
});

const alerts = async () => (await db.collection('notifications').get()).docs.map((d) => d.data());

beforeEach(clearFirestore);

describe('alerts after the move-in check (FR-26, FR-28)', () => {
  test('a new balance tells the seller what was missing or did not match', () => {
    const sent = alertsFor('p1', undefined, payment({
      lines: [line(), line({ itemId: 'desk', itemTitle: 'Desk', missing: true }),
        line({ itemId: 'lamp', itemTitle: 'Lamp', mismatch: true, note: 'Shade is cracked' })],
    }));
    assert.deepEqual(sent.map((a) => `${a.userId}:${a.type}:${a.refId}`), ['maya:itemMissing:desk', 'maya:itemMismatch:lamp']);
    assert.match(sent[1].body, /"Shade is cracked"\. The balance didn't change\./);
  });

  test('marked paid asks the seller to confirm; confirmed tells the buyer', () => {
    const paid = alertsFor('p1', payment(), payment({ status: 'markedPaid', method: 'zelle' }));
    assert.equal(paid[0].type, 'balanceMarkedPaid');
    assert.equal(paid[0].title, 'Arjun paid the $30 balance');
    assert.match(paid[0].body, /with Zelle/);

    const done = alertsFor('p1', payment({ status: 'markedPaid' }), payment({ status: 'confirmed' }));
    assert.deepEqual([done[0].userId, done[0].type], ['arjun', 'balanceConfirmed']);
    assert.deepEqual(alertsFor('p1', payment(), payment()), [], 'no change, no alert');
  });

  test('money matches the app', () => {
    assert.equal(money(3000), '$30');
    assert.equal(money(1250), '$12.50');
    assert.equal(money(120000), '$1,200');
  });
});

describe("completing the buyer's handoff (FR-28, FR-39)", () => {
  async function seed(payments) {
    await db.doc('handoffs/h-arjun').set({ userId: 'arjun', role: 'movingIn', status: 'active' });
    await db.doc('moveInChecks/h-arjun').set({ buyerId: 'arjun', status: 'confirmed' });
    for (const [id, p] of Object.entries(payments)) await db.doc(`balancePayments/${id}`).set(p);
  }

  test('completes once every seller is confirmed or has nothing to pay', async () => {
    await seed({
      'h-arjun_maya': payment({ status: 'confirmed' }),
      'h-arjun_leo': payment({ sellerId: 'leo', status: 'nothingToPay', amountCents: 0 }),
    });
    assert.equal(await completeBuyerHandoffIfSettled(db, 'h-arjun', NOW), true);
    const handoff = (await db.doc('handoffs/h-arjun').get()).data();
    assert.equal(handoff.status, 'completed');
    assert.ok(handoff.closedAt.isEqual(NOW));
    assert.equal(await completeBuyerHandoffIfSettled(db, 'h-arjun', NOW), false, 'only once');
  });

  test('waits while any balance is still due or marked paid, or the check is not confirmed', async () => {
    await seed({ 'h-arjun_maya': payment({ status: 'markedPaid' }), 'h-arjun_leo': payment({ sellerId: 'leo', status: 'confirmed' }) });
    assert.equal(await completeBuyerHandoffIfSettled(db, 'h-arjun', NOW), false);
    await db.doc('moveInChecks/h-arjun').update({ status: 'inProgress' });
    await db.doc('balancePayments/h-arjun_maya').update({ status: 'confirmed' });
    assert.equal(await completeBuyerHandoffIfSettled(db, 'h-arjun', NOW), false);
    assert.equal((await db.doc('handoffs/h-arjun').get()).data().status, 'active');
  });

  test('one write: the seller confirms the last balance, the buyer is told, and the handoff completes', async () => {
    const after = payment({ status: 'confirmed' });
    await seed({ 'h-arjun_maya': after });
    await onBalanceWritten(db, 'h-arjun_maya', payment({ status: 'markedPaid' }), after, NOW);
    assert.deepEqual((await alerts()).map((a) => a.type), ['balanceConfirmed']);
    assert.equal((await db.doc('handoffs/h-arjun').get()).data().status, 'completed');
  });
});

describe('a deal cancelled after the move-in check (FR-42)', () => {
  const deal = (id, status, over = {}) => ({ itemId: `item-${id}`, buyerHandoffId: 'h-arjun', sellerId: 'maya', status, ...over });
  const due = (lines) => payment({
    lines, dealIds: lines.map((l) => l.dealId), amountCents: lines.reduce((s, l) => s + l.amountCents, 0),
  });

  async function seed(balance, deals) {
    await db.doc('balancePayments/h-arjun_maya').set(balance);
    for (const [id, status] of Object.entries(deals)) {
      await db.doc(`deals/${id}`).set(deal(id, status));
      await db.doc(`items/item-${id}`).set({ status, title: id });
    }
  }
  const cancel = (id) => dropCancelledDeal(db, id, deal(id, 'checked'), deal(id, 'cancelled'), NOW);
  const balance = async () => (await db.doc('balancePayments/h-arjun_maya').get()).data();

  test('comes off the balance, and the rest is still due', async () => {
    await seed(due([line({ dealId: 'bed', amountCents: 3000 }), line({ dealId: 'desk', amountCents: 2000 })]),
      { bed: 'cancelled', desk: 'checked' });
    assert.equal(await cancel('bed'), true);
    const b = await balance();
    assert.deepEqual([b.amountCents, b.status, b.dealIds], [2000, 'due', ['desk']]);
    assert.deepEqual(b.lines.map((l) => l.dealId), ['desk']);
    assert.equal((await db.doc('deals/desk').get()).data().status, 'checked', 'the rest waits for payment');
  });

  test('nothing left to pay: settled at once, and what is left completes', async () => {
    await seed(due([line({ dealId: 'bed', amountCents: 3000 }), line({ dealId: 'desk', amountCents: 0, missing: true })]),
      { bed: 'cancelled', desk: 'checked' });
    assert.equal(await cancel('bed'), true);
    const b = await balance();
    assert.deepEqual([b.amountCents, b.status, b.dealIds], [0, 'nothingToPay', ['desk']]);
    const desk = (await db.doc('deals/desk').get()).data();
    assert.equal(desk.status, 'completed');
    assert.ok(desk.completedAt.isEqual(NOW));
    assert.equal((await db.doc('items/item-desk').get()).data().status, 'completed');
  });

  test('a balance already marked paid is left alone (no refunds)', async () => {
    await seed({ ...due([line({ dealId: 'bed', amountCents: 3000 })]), status: 'markedPaid' }, { bed: 'cancelled' });
    assert.equal(await cancel('bed'), false);
    assert.equal((await balance()).amountCents, 3000);
  });

  test('only a checked deal being cancelled counts', async () => {
    await seed(due([line({ dealId: 'bed', amountCents: 3000 })]), { bed: 'sold' });
    assert.equal(await dropCancelledDeal(db, 'bed', deal('bed', 'sold'), deal('bed', 'cancelled'), NOW), false);
    assert.equal(await dropCancelledDeal(db, 'bed', deal('bed', 'checked'), deal('bed', 'completed'), NOW), false);
    assert.equal((await balance()).amountCents, 3000);
  });
});
