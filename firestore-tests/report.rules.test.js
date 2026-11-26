// Security rule tests for listing reports (US-4, FR-31, NFR-3), run with the
// other rule tests against the local Firestore emulator.
//
// Each test makes the same writes the app makes
// (lib/data/repositories/report_repository.dart), as the right person and as
// the wrong one. Documents match Report.toMap(). This file uses its own
// project id, so it can run alongside the other rule test files.

import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import 'firebase/compat/firestore';

const NOW = Date.now();
const HOUR = 60 * 60 * 1000;
const at = (hours) => new Date(NOW + hours * HOUR);

firebase.firestore.setLogLevel('silent');

let env;

const db = (uid) =>
  env.authenticatedContext(uid, { email: `${uid}@northeastern.edu`, email_verified: true }).firestore();

const itemDoc = (over = {}) => ({
  sellerId: 'seller', sellerHandoffId: 'h-seller', addressId: 'addr', unitId: 'addr_2', unitLabel: 'Unit 2',
  title: 'Bed frame', description: '', priceCents: 4000, isFree: false, photos: [], status: 'available',
  acceptedRequestId: null, acceptedBuyerId: null, dealId: null, expiresAt: at(240), updatedAt: at(0), ...over,
});

const reportDoc = (reporterId = 'arjun', over = {}) => ({
  itemId: 'item', sellerId: 'seller', addressId: 'addr', itemTitle: 'Bed frame', reporterId,
  reason: 'doesNotMatchPhotos', details: null, status: 'pending', reviewerNote: null, createdAt: new Date(),
  reviewedAt: null, ...over,
});

/** Maya lists a bed frame at 242 Mission Hill; Arjun and Priya joined the address. Zoe didn't. */
async function seed(item = {}) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    for (const uid of ['seller', 'arjun', 'priya']) {
      await d.doc(`addresses/addr/members/${uid}`).set({ userId: uid });
    }
    await d.doc('items/item').set(itemDoc(item));
  });
}

/** FirestoreReportRepository.submit: the report and the hidden item together. */
function report(fs, uid, { over = {}, id = `item_${uid}`, hide = true, itemChanges = {} } = {}) {
  return fs.runTransaction(async (t) => {
    const reportRef = fs.doc(`reports/${id}`);
    const itemRef = fs.doc('items/item');
    await t.get(reportRef);
    await t.get(itemRef);
    t.set(reportRef, reportDoc(uid, over));
    if (hide) t.update(itemRef, { status: 'hidden', updatedAt: new Date(), ...itemChanges });
  });
}

const itemStatus = async () => {
  let status;
  await env.withSecurityRulesDisabled(async (ctx) => {
    status = (await ctx.firestore().doc('items/item').get()).data().status;
  });
  return status;
};

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-handoff-report',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

after(async () => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await seed();
});

describe('reporting a listing (FR-31)', () => {
  test('a student at the address reports it, and it is hidden at once', async () => {
    await assertSucceeds(report(db('arjun'), 'arjun'));
    if ((await itemStatus()) !== 'hidden') throw new Error('The listing should be hidden');
  });

  test('"Something else" needs details; details stay short', async () => {
    await assertFails(report(db('arjun'), 'arjun', { over: { reason: 'other' } }));
    await assertFails(report(db('arjun'), 'arjun', { over: { details: 'a'.repeat(501) } }));
    await assertSucceeds(report(db('arjun'), 'arjun', { over: { reason: 'other', details: 'Listed twice.' } }));
  });

  test('a report and the hiding go together', async () => {
    await assertFails(report(db('arjun'), 'arjun', { hide: false }));
    await assertFails(db('arjun').doc('items/item').update({ status: 'hidden', updatedAt: new Date() }));
  });

  test("the seller can't report their own listing, and outsiders can't report it", async () => {
    await assertFails(report(db('seller'), 'seller'));
    await assertFails(report(db('zoe'), 'zoe'));
  });

  test('a report is filed under its own id, by its reporter, as pending', async () => {
    await assertFails(report(db('arjun'), 'arjun', { id: 'item_priya' }));
    await assertFails(report(db('arjun'), 'arjun', { over: { reporterId: 'priya' } }));
    await assertFails(report(db('arjun'), 'arjun', { over: { status: 'dismissed' } }));
    await assertFails(report(db('arjun'), 'arjun', { over: { reason: 'boring' } }));
    await assertFails(report(db('arjun'), 'arjun', { over: { sellerId: 'priya' } }));
    await assertFails(report(db('arjun'), 'arjun', { over: { extra: true } }));
  });

  test('reporting changes nothing on the item but its status', async () => {
    await assertFails(report(db('arjun'), 'arjun', { itemChanges: { priceCents: 1 } }));
    await assertFails(report(db('arjun'), 'arjun', { itemChanges: { status: 'removed' } }));
  });

  test('only listed items can be reported', async () => {
    for (const status of ['accepted', 'sold', 'hidden', 'removed']) {
      await env.clearFirestore();
      await seed({ status, acceptedBuyerId: status === 'accepted' ? 'arjun' : null });
      await assertFails(report(db('arjun'), 'arjun'));
    }
  });

  test('one report per person, even after the listing comes back', async () => {
    await assertSucceeds(report(db('arjun'), 'arjun'));
    // A reviewer dismissed it, so it is listed again.
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc('items/item').update({ status: 'available' });
      await ctx.firestore().doc('reports/item_arjun').update({ status: 'dismissed' });
    });
    await assertFails(report(db('arjun'), 'arjun'));
    await assertSucceeds(report(db('priya'), 'priya'));
  });
});

describe('who sees a report (NFR-3)', () => {
  test('only the reporter reads it; the seller never learns who reported', async () => {
    await assertSucceeds(report(db('arjun'), 'arjun'));
    await assertSucceeds(db('arjun').doc('reports/item_arjun').get());
    await assertFails(db('seller').doc('reports/item_arjun').get());
    await assertFails(db('seller').collection('reports').where('itemId', '==', 'item').get());
    await assertFails(db('arjun').collection('reports').where('reporterId', '==', 'arjun').get());
  });

  test("nobody edits or deletes a report in the app, and the seller can't list the item again", async () => {
    await assertSucceeds(report(db('arjun'), 'arjun'));
    await assertFails(db('arjun').doc('reports/item_arjun').update({ status: 'dismissed' }));
    await assertFails(db('arjun').doc('reports/item_arjun').delete());
    await assertFails(db('seller').doc('items/item').update({ status: 'available' }));
  });
});
