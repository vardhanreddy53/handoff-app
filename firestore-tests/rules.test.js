// Security rule tests for firestore.rules (NFR-3), run against the local
// Firestore emulator: `npm test` in this folder.
//
// Each test makes the same writes the app makes (see lib/services and
// lib/data/repositories/deal_repository.dart), as the right person and as the
// wrong one. Document shapes match the Dart models' toMap().

import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import 'firebase/compat/firestore';

const NOW = Date.now();
const HOUR = 60 * 60 * 1000;
const at = (hours) => new Date(NOW + hours * HOUR);
const { arrayRemove, serverTimestamp } = firebase.firestore.FieldValue;

// Refused writes are the point of half these tests; don't log each one.
firebase.firestore.setLogLevel('silent');

let env;

/** A verified Northeastern user, as Firebase Auth would sign them in. */
const db = (uid) =>
  env.authenticatedContext(uid, { email: `${uid}@northeastern.edu`, email_verified: true }).firestore();

// ---- Documents, shaped like the Dart models ----

const itemDoc = (over = {}) => ({
  sellerId: 'seller', sellerHandoffId: 'h-seller', addressId: 'addr', unitId: 'addr_2', unitLabel: 'Unit 2',
  title: 'Bed frame', category: 'bed', condition: 'good', description: 'Metal frame.', priceCents: 4000,
  isFree: false, photos: [], aiDraft: null, status: 'available', acceptedRequestId: null, acceptedBuyerId: null,
  dealId: null, expiresAt: at(240), createdAt: at(0), updatedAt: at(0), publishedAt: at(0), ...over,
});

const requestDoc = (over = {}) => ({
  itemId: 'item', sellerId: 'seller', buyerId: 'arjun', buyerHandoffId: 'h-arjun', buyerUnitId: 'addr_2',
  buyerName: 'Arjun R.', buyerUnitLabel: 'Unit 2', buyerMoveDate: at(260), itemTitle: 'Bed frame',
  itemPhotoUrl: null, isSameUnit: true, type: 'buy', status: 'open',
  offers: [{ from: 'buyer', amountCents: 4000, message: null, createdAt: at(0) }], queuePosition: null,
  dealId: null, createdAt: at(0), updatedAt: at(0), acceptedAt: null, confirmBy: null, closedAt: null, ...over,
});

/** Priya's request, from Unit 3. */
const priyaDoc = (over = {}) => requestDoc({
  buyerId: 'priya', buyerHandoffId: 'h-priya', buyerUnitId: 'addr_3', buyerName: 'Priya S.',
  buyerUnitLabel: 'Unit 3', isSameUnit: false, type: 'offer',
  offers: [{ from: 'buyer', amountCents: 3500, message: null, createdAt: at(0) }], ...over,
});

const dealDoc = (over = {}) => ({
  itemId: 'item', requestId: 'r-arjun', sellerId: 'seller', buyerId: 'arjun', sellerHandoffId: 'h-seller',
  buyerHandoffId: 'h-arjun', isSameUnit: true, agreedPriceCents: 4000,
  advance: {
    requestedCents: 0, status: 'notSent', sentCents: null, attempts: 0, changeRequestedCents: null,
    changeRequestNote: null, sentAt: null, confirmedAt: null, notReceivedAt: null,
  },
  status: 'awaitingConfirmation', createdAt: at(0), confirmBy: at(24), windowEndsAtMoveOut: false,
  queuedRequestIds: ['r-priya'], itemTitle: 'Bed frame', itemPhotoUrl: null, sellerName: 'Maya C.',
  buyerName: 'Arjun R.', confirmedAt: null, soldAt: null, checkedAt: null, completedAt: null, endedAt: null,
  ...over,
});

const handoffDoc = (userId, unitId, role) => ({
  userId, addressId: 'addr', unitId, role, moveDate: at(role === 'movingOut' ? 240 : 260),
  addressLabel: '242 Mission Hill Ave', unitLabel: unitId.replace('addr_', 'Unit '), status: 'active',
  createdAt: at(0), closedAt: null,
});

// ---- Seed data (written with rules off) ----

/** Maya (seller) is moving out of Unit 2; Arjun is moving into Unit 2 and Priya into Unit 3. */
async function seedAddress() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    await d.doc('addresses/addr').set({ normalizedKey: 'addr', displayAddress: '242 Mission Hill Ave' });
    for (const uid of ['seller', 'arjun', 'priya']) {
      await d.doc(`addresses/addr/members/${uid}`).set({ userId: uid, joinedAt: at(0) });
    }
    await d.doc('handoffs/h-seller').set(handoffDoc('seller', 'addr_2', 'movingOut'));
    await d.doc('handoffs/h-arjun').set(handoffDoc('arjun', 'addr_2', 'movingIn'));
    await d.doc('handoffs/h-priya').set(handoffDoc('priya', 'addr_3', 'movingIn'));
  });
}

/** A listed item with Arjun's and Priya's open requests. */
async function seedRequests() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    await d.doc('items/item').set(itemDoc());
    await d.doc('requests/r-arjun').set(requestDoc());
    await d.doc('requests/r-priya').set(priyaDoc());
  });
}

/** Maya accepted Arjun's request; Priya waits in line. */
async function seedAccepted({ deal = {}, item = {}, request = {} } = {}) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    await d.doc('items/item').set(itemDoc({
      status: 'accepted', acceptedRequestId: 'r-arjun', acceptedBuyerId: 'arjun', dealId: 'deal', ...item,
    }));
    await d.doc('requests/r-arjun').set(requestDoc({
      status: 'accepted', dealId: 'deal', acceptedAt: at(0), confirmBy: deal.confirmBy ?? at(24), ...request,
    }));
    await d.doc('requests/r-priya').set(priyaDoc({ status: 'queued', queuePosition: 1, dealId: 'deal' }));
    await d.doc('deals/deal').set(dealDoc(deal));
  });
}

// ---- The app's transactions (lib/services/request_service.dart, deal_service.dart) ----

/** RequestService.accept: deal, accepted request, queued request, and item in one go. */
function accept(fs, { advanceCents = 1000, sellerId = 'seller' } = {}) {
  return fs.runTransaction(async (t) => {
    const item = (await t.get(fs.doc('items/item'))).data();
    const arjun = (await t.get(fs.doc('requests/r-arjun'))).data();
    const priya = (await t.get(fs.doc('requests/r-priya'))).data();
    t.set(fs.doc('deals/deal'), dealDoc({
      sellerId, advance: { ...dealDoc().advance, requestedCents: advanceCents },
    }));
    t.set(fs.doc('requests/r-arjun'), { ...arjun, status: 'accepted', dealId: 'deal', acceptedAt: new Date(), confirmBy: at(24), updatedAt: new Date() });
    t.set(fs.doc('requests/r-priya'), { ...priya, status: 'queued', queuePosition: 1, dealId: 'deal', updatedAt: new Date() });
    t.set(fs.doc('items/item'), {
      ...item, status: 'accepted', acceptedRequestId: 'r-arjun', acceptedBuyerId: 'arjun', dealId: 'deal', updatedAt: new Date(),
    });
  });
}

/**
 * DealService ending a deal: the deal, the item, the accepted request, and the
 * line, all at once. [itemStatus] is 'available' (reopen) or 'expired'.
 */
function endDeal(fs, { dealStatus, requestStatus, itemStatus = 'available', cancelledBy }) {
  return fs.runTransaction(async (t) => {
    const deal = (await t.get(fs.doc('deals/deal'))).data();
    const item = (await t.get(fs.doc('items/item'))).data();
    const request = (await t.get(fs.doc('requests/r-arjun'))).data();
    const now = new Date();
    const reopened = itemStatus === 'available';
    for (const id of deal.queuedRequestIds) {
      t.update(fs.doc(`requests/${id}`), reopened
        ? { status: 'open', queuePosition: null, updatedAt: now, dealId: null }
        : { status: 'closed', queuePosition: null, updatedAt: now, closedAt: now });
    }
    if (cancelledBy) {
      t.set(fs.collection('cancellations').doc(), {
        dealId: 'deal', itemId: 'item', cancelledBy, cancelledByRole: cancelledBy === 'seller' ? 'seller' : 'buyer',
        stage: 'beforeConfirmation', reason: null, itemReopened: reopened, createdAt: now,
      });
    }
    t.set(fs.doc('deals/deal'), { ...deal, status: dealStatus, endedAt: now, queuedRequestIds: [] });
    t.set(fs.doc('items/item'), {
      ...item, status: itemStatus, acceptedRequestId: null, acceptedBuyerId: null, dealId: null, updatedAt: now,
    });
    t.set(fs.doc('requests/r-arjun'), { ...request, status: requestStatus, closedAt: now, updatedAt: now });
  });
}

/** DealService.confirmZeroAdvance: sold at once, and the line closes. */
function confirmZero(fs) {
  return fs.runTransaction(async (t) => {
    const deal = (await t.get(fs.doc('deals/deal'))).data();
    const item = (await t.get(fs.doc('items/item'))).data();
    const request = (await t.get(fs.doc('requests/r-arjun'))).data();
    const now = new Date();
    for (const id of deal.queuedRequestIds) {
      t.update(fs.doc(`requests/${id}`), { status: 'closed', queuePosition: null, updatedAt: now, closedAt: now });
    }
    t.set(fs.doc('deals/deal'), {
      ...deal, status: 'sold', soldAt: now, confirmedAt: now, queuedRequestIds: [],
      advance: { ...deal.advance, status: 'notNeeded', confirmedAt: now },
    });
    t.set(fs.doc('items/item'), { ...item, status: 'sold', updatedAt: now });
    t.set(fs.doc('requests/r-arjun'), { ...request, status: 'confirmed', updatedAt: now });
  });
}

// ---- Tests ----

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-handoff',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

after(async () => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await seedAddress();
});

describe('address flow (FR-5, FR-6)', () => {
  test('a new student creates the address, joins it, and creates their unit and handoff', async () => {
    const fs = db('newbie');
    await assertSucceeds(fs.doc('addresses/addr9').set({
      normalizedKey: 'addr9', displayAddress: '9 Main St', street: '9 Main St', city: 'Boston', state: 'MA',
      zip: '02120', latitude: 42.3, longitude: -71.1, timeZone: 'America/New_York', createdAt: at(0),
    }));
    await assertSucceeds(fs.doc('addresses/addr9/members/newbie').set({ userId: 'newbie', joinedAt: serverTimestamp() }));
    await assertSucceeds(fs.doc('units/addr9_1').get());
    await assertSucceeds(fs.doc('units/addr9_1').set({
      addressId: 'addr9', normalizedUnit: '1', displayLabel: 'Unit 1', createdAt: at(0),
    }));
    await assertSucceeds(fs.collection('handoffs').add({
      ...handoffDoc('newbie', 'addr9_1', 'movingOut'), addressId: 'addr9',
    }));
  });

  test('the address id must be its normalized key', async () => {
    await assertFails(db('newbie').doc('addresses/whatever').set({ normalizedKey: 'other', displayAddress: 'x' }));
  });

  test('someone who has not joined cannot read units or add others as members', async () => {
    await assertFails(db('stranger').doc('units/addr_2').get());
    await assertFails(db('stranger').doc('addresses/addr/members/seller').set({ userId: 'seller' }));
  });

  test('an unverified email cannot join', async () => {
    const unverified = env.authenticatedContext('newbie', { email: 'newbie@gmail.com', email_verified: true }).firestore();
    await assertFails(unverified.doc('addresses/addr/members/newbie').set({ userId: 'newbie', joinedAt: serverTimestamp() }));
  });
});

describe('listing (FR-8 to FR-11)', () => {
  test('the seller creates a draft under their own moving-out handoff', async () => {
    await assertSucceeds(db('seller').doc('items/new').set(itemDoc({ status: 'draft', publishedAt: null })));
  });

  test("nobody can list under someone else's handoff or a moving-in one", async () => {
    await assertFails(db('arjun').doc('items/new').set(itemDoc({ sellerId: 'arjun', status: 'draft' })));
    await assertFails(db('arjun').doc('items/new').set(itemDoc({
      sellerId: 'arjun', sellerHandoffId: 'h-arjun', status: 'draft',
    })));
  });

  test('people at the address see listed items; strangers and drafts stay hidden', async () => {
    await seedRequests();
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('items/draft').set(itemDoc({ status: 'draft' })));
    await assertSucceeds(db('priya').doc('items/item').get());
    await assertFails(db('stranger').doc('items/item').get());
    await assertFails(db('priya').doc('items/draft').get());
    await assertSucceeds(db('seller').doc('items/draft').get());
  });

  test('only the seller edits, and an edit cannot set a deal', async () => {
    await seedRequests();
    await assertSucceeds(db('seller').doc('items/item').set({ priceCents: 3000, updatedAt: new Date() }, { merge: true }));
    await assertFails(db('arjun').doc('items/item').set({ priceCents: 1 }, { merge: true }));
    await assertFails(db('seller').doc('items/item').set({ dealId: 'fake', acceptedBuyerId: 'arjun' }, { merge: true }));
  });

  test('an Other item says what it is, in at most 30 characters', async () => {
    await seedRequests();
    const seller = db('seller').doc('items/item');
    await assertSucceeds(seller.set({ category: 'other', otherCategory: 'Bike', updatedAt: new Date() }, { merge: true }));
    await assertFails(seller.set({ otherCategory: 'x'.repeat(31) }, { merge: true }));
    await assertFails(seller.set({ otherCategory: 42 }, { merge: true }));
  });

  test('a buyer at the address asks for more photos (FR-12)', async () => {
    await seedRequests();
    await assertSucceeds(db('priya').collection('photoRequests').add({
      itemId: 'item', sellerId: 'seller', buyerId: 'priya', note: 'The back', status: 'open', createdAt: at(0), fulfilledAt: null,
    }));
  });
});

describe('requests (FR-15, FR-16)', () => {
  beforeEach(seedRequests);

  test('a buyer moving into the address sends a request', async () => {
    await assertSucceeds(db('arjun').collection('requests').add(requestDoc()));
    await assertSucceeds(db('priya').collection('requests').add(priyaDoc()));
  });

  test("a request is refused on your own item, with someone else's handoff, or with a wrong unit flag", async () => {
    await assertFails(db('seller').collection('requests').add(requestDoc({ buyerId: 'seller', buyerHandoffId: 'h-seller' })));
    await assertFails(db('priya').collection('requests').add(priyaDoc({ buyerHandoffId: 'h-arjun' })));
    await assertFails(db('priya').collection('requests').add(priyaDoc({ isSameUnit: true })));
    await assertFails(db('arjun').collection('requests').add(requestDoc({ status: 'accepted' })));
  });

  test('a request on an item that is not listed is refused', async () => {
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('items/item').update({ status: 'sold' }));
    await assertFails(db('arjun').collection('requests').add(requestDoc()));
  });

  test("offer amounts stay private: only that buyer and the seller read a request", async () => {
    await assertSucceeds(db('arjun').doc('requests/r-arjun').get());
    await assertSucceeds(db('seller').doc('requests/r-arjun').get());
    await assertFails(db('priya').doc('requests/r-arjun').get());
    await assertSucceeds(db('seller').collection('requests').where('itemId', '==', 'item').where('sellerId', '==', 'seller').get());
    await assertFails(db('priya').collection('requests').where('itemId', '==', 'item').get());
  });

  test('the seller counters, then the buyer takes the counter price', async () => {
    const counter = { from: 'seller', amountCents: 3800, message: null, createdAt: at(1) };
    await assertSucceeds(db('seller').doc('requests/r-priya').set(
      priyaDoc({ status: 'countered', offers: [...priyaDoc().offers, counter], updatedAt: at(1) }),
    ));
    await assertSucceeds(db('priya').doc('requests/r-priya').set(priyaDoc({
      status: 'open', updatedAt: at(2),
      offers: [...priyaDoc().offers, counter, { from: 'buyer', amountCents: 3800, message: null, createdAt: at(2) }],
    })));
  });

  test('a buyer cannot accept their own request or change who sent it', async () => {
    await assertFails(db('arjun').doc('requests/r-arjun').set(requestDoc({ status: 'accepted' })));
    await assertFails(db('seller').doc('requests/r-arjun').set(requestDoc({ buyerId: 'priya' })));
  });

  test('the buyer withdraws', async () => {
    await assertSucceeds(db('arjun').doc('requests/r-arjun').set(requestDoc({ status: 'withdrawn', closedAt: at(1) })));
  });
});

describe('accept (FR-18, FR-19, FR-21)', () => {
  beforeEach(seedRequests);

  test('the seller accepts in one transaction and the others wait in line', async () => {
    await assertSucceeds(accept(db('seller')));
  });

  test('a buyer cannot accept, and the advance cannot be above the price', async () => {
    await assertFails(accept(db('priya'), { sellerId: 'priya' }));
    await assertFails(accept(db('seller'), { advanceCents: 4001 }));
  });

  test('after accepting, only the seller and that buyer see the item and the deal', async () => {
    await accept(db('seller'));
    await assertSucceeds(db('arjun').doc('items/item').get());
    await assertSucceeds(db('seller').doc('items/item').get());
    await assertFails(db('priya').doc('items/item').get());
    await assertSucceeds(db('arjun').doc('deals/deal').get());
    await assertFails(db('priya').doc('deals/deal').get());
    await assertSucceeds(db('priya').doc('requests/r-priya').get());
  });
});

describe('confirmation window (FR-20, FR-21)', () => {
  test('the buyer confirms a $0 advance: sold, and the line closes', async () => {
    await seedAccepted();
    await assertSucceeds(confirmZero(db('arjun')));
  });

  test('a non-zero advance cannot be confirmed this way, and the seller cannot confirm for the buyer', async () => {
    await seedAccepted({ deal: { advance: { ...dealDoc().advance, requestedCents: 1000 } } });
    await assertFails(confirmZero(db('arjun')));
    await seedAccepted();
    await assertFails(confirmZero(db('seller')));
  });

  test('the buyer passes: the item reopens and the line opens again', async () => {
    await seedAccepted();
    await assertSucceeds(endDeal(db('arjun'), { dealStatus: 'passed', requestStatus: 'passed' }));
  });

  test('the seller cannot pass for the buyer', async () => {
    await seedAccepted();
    await assertFails(endDeal(db('seller'), { dealStatus: 'passed', requestStatus: 'passed' }));
  });

  test('a deal times out only after the deadline', async () => {
    await seedAccepted();
    await assertFails(endDeal(db('seller'), { dealStatus: 'timedOut', requestStatus: 'timedOut' }));
    await seedAccepted({ deal: { confirmBy: at(-1) } });
    await assertSucceeds(endDeal(db('seller'), { dealStatus: 'timedOut', requestStatus: 'timedOut' }));
  });

  test("after the seller's move-out the item expires instead of reopening (FR-25)", async () => {
    await seedAccepted({ item: { expiresAt: at(-1) }, deal: { confirmBy: at(-1) } });
    await assertFails(endDeal(db('arjun'), { dealStatus: 'passed', requestStatus: 'passed', itemStatus: 'available' }));
    await assertSucceeds(endDeal(db('arjun'), { dealStatus: 'passed', requestStatus: 'passed', itemStatus: 'expired' }));
  });
});

describe('cancel (FR-42)', () => {
  test('either side cancels and a record is kept', async () => {
    await seedAccepted();
    await assertSucceeds(endDeal(db('seller'), { dealStatus: 'cancelled', requestStatus: 'cancelled', cancelledBy: 'seller' }));
    await seedAccepted();
    await assertSucceeds(endDeal(db('arjun'), { dealStatus: 'cancelled', requestStatus: 'cancelled', cancelledBy: 'arjun' }));
  });

  test('someone outside the deal cannot cancel it', async () => {
    await seedAccepted();
    await assertFails(endDeal(db('priya'), { dealStatus: 'cancelled', requestStatus: 'cancelled', cancelledBy: 'priya' }));
  });

  test('a sold deal can still be cancelled; the item reopens', async () => {
    await seedAccepted({ deal: { status: 'sold', queuedRequestIds: [] }, item: { status: 'sold' } });
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('requests/r-arjun').update({ status: 'confirmed' }));
    await assertSucceeds(endDeal(db('arjun'), { dealStatus: 'cancelled', requestStatus: 'cancelled', cancelledBy: 'arjun' }));
  });
});

describe('the line (FR-19)', () => {
  test('a buyer in line withdraws and leaves the line', async () => {
    await seedAccepted();
    const fs = db('priya');
    await assertSucceeds(fs.runTransaction(async (t) => {
      const mine = (await t.get(fs.doc('requests/r-priya'))).data();
      t.set(fs.doc('requests/r-priya'), { ...mine, status: 'withdrawn', queuePosition: null, closedAt: new Date(), updatedAt: new Date() });
      t.update(fs.doc('deals/deal'), { queuedRequestIds: arrayRemove('r-priya') });
    }));
  });

  test("a buyer cannot take someone else out of the line", async () => {
    await seedAccepted({ deal: { queuedRequestIds: ['r-priya', 'r-other'] } });
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('requests/r-other').set(requestDoc({
      buyerId: 'other', status: 'queued', dealId: 'deal',
    })));
    await assertFails(db('priya').doc('deals/deal').update({ queuedRequestIds: arrayRemove('r-other') }));
  });

  test("other buyers can't reopen the line, and nobody can edit someone else's place beyond its status", async () => {
    await seedAccepted();
    await assertFails(db('priya').doc('requests/r-priya').update({ status: 'open', queuePosition: null }));
    await assertFails(db('arjun').doc('requests/r-priya').update({ status: 'open', offers: [] }));
  });
});

// ---- Advance (FR-21): lib/services/deal_service.dart ----

const advanceOf = (over = {}) => ({ ...dealDoc().advance, requestedCents: 1000, ...over });

/** Maya asked for a $10 advance. */
const seedTenDollars = (deal = {}) => seedAccepted({ deal: { advance: advanceOf(), ...deal } });

/** Arjun says the $10 advance is sent with Venmo; Maya checks next. */
const seedSent = (advance = {}) => seedAccepted({
  deal: { status: 'advancePending', confirmedAt: at(1), advance: advanceOf({ status: 'sent', method: 'venmo', sentCents: 1000, sentAt: at(1), ...advance }) },
  item: { status: 'advancePending' },
  request: { status: 'confirmed' },
});

/** Changes only the deal's advance, like DealService._changeDeal. */
function changeAdvance(fs, change) {
  return fs.runTransaction(async (t) => {
    const deal = (await t.get(fs.doc('deals/deal'))).data();
    t.set(fs.doc('deals/deal'), { ...deal, advance: { ...deal.advance, ...change(deal.advance) } });
  });
}

/** DealService.markAdvanceSent: "I've sent $10". */
function markSent(fs, method = 'venmo') {
  return fs.runTransaction(async (t) => {
    const deal = (await t.get(fs.doc('deals/deal'))).data();
    const item = (await t.get(fs.doc('items/item'))).data();
    const request = (await t.get(fs.doc('requests/r-arjun'))).data();
    const now = new Date();
    t.set(fs.doc('deals/deal'), {
      ...deal, status: 'advancePending', confirmedAt: now,
      advance: { ...deal.advance, status: 'sent', method, sentCents: deal.advance.requestedCents, sentAt: now },
    });
    t.set(fs.doc('items/item'), { ...item, status: 'advancePending', updatedAt: now });
    t.set(fs.doc('requests/r-arjun'), { ...request, status: 'confirmed', updatedAt: now });
  });
}

/** DealService.confirmAdvance: sold, and the line closes. */
function confirmAdvance(fs) {
  return fs.runTransaction(async (t) => {
    const deal = (await t.get(fs.doc('deals/deal'))).data();
    const item = (await t.get(fs.doc('items/item'))).data();
    const now = new Date();
    for (const id of deal.queuedRequestIds) {
      t.update(fs.doc(`requests/${id}`), { status: 'closed', queuePosition: null, updatedAt: now, closedAt: now });
    }
    t.set(fs.doc('deals/deal'), {
      ...deal, status: 'sold', soldAt: now, queuedRequestIds: [],
      advance: { ...deal.advance, status: 'received', confirmedAt: now },
    });
    t.set(fs.doc('items/item'), { ...item, status: 'sold', updatedAt: now });
  });
}

describe('advance (FR-21)', () => {
  test('the buyer marks the advance sent before the deadline, with how they paid', async () => {
    await seedTenDollars();
    await assertSucceeds(markSent(db('arjun')));
  });

  test('not after the deadline, not by the seller, not with another method, and not for a $0 advance', async () => {
    await seedTenDollars({ confirmBy: at(-1) });
    await assertFails(markSent(db('arjun')));
    await seedTenDollars();
    await assertFails(markSent(db('seller')));
    await assertFails(markSent(db('arjun'), 'paypal'));
    await seedAccepted();
    await assertFails(markSent(db('arjun')));
  });

  test('the buyer asks for a different advance; only the seller changes the amount', async () => {
    await seedTenDollars();
    await assertSucceeds(changeAdvance(db('arjun'), () => ({ changeRequestedCents: 500, changeRequestNote: 'Can we do $5?' })));
    await assertFails(changeAdvance(db('arjun'), () => ({ requestedCents: 500 })));
    await assertSucceeds(changeAdvance(db('seller'), () => ({ requestedCents: 500, changeRequestedCents: null, changeRequestNote: null })));
  });

  test('the seller keeps the amount, but cannot ask for more than the price or change it after the deadline', async () => {
    await seedTenDollars({ advance: advanceOf({ changeRequestedCents: 500, changeRequestNote: null }) });
    await assertSucceeds(changeAdvance(db('seller'), () => ({ changeRequestedCents: null, changeRequestNote: null })));
    await assertFails(changeAdvance(db('seller'), () => ({ requestedCents: 4001 })));
    await seedTenDollars({ confirmBy: at(-1) });
    await assertFails(changeAdvance(db('seller'), () => ({ requestedCents: 0 })));
  });

  test('the advance cannot change once it is sent', async () => {
    await seedSent();
    await assertFails(changeAdvance(db('seller'), () => ({ requestedCents: 0 })));
  });

  test('the seller confirms they got it: sold, and the line closes', async () => {
    await seedSent();
    await assertSucceeds(confirmAdvance(db('seller')));
  });

  test('the buyer cannot confirm for the seller, and nothing is confirmed before it is sent', async () => {
    await seedSent();
    await assertFails(confirmAdvance(db('arjun')));
    await seedTenDollars();
    await assertFails(confirmAdvance(db('seller')));
  });

  test('"Not received": the seller says so, then the buyer sends again', async () => {
    await seedSent();
    await assertFails(changeAdvance(db('arjun'), (a) => ({ status: 'notReceived', attempts: a.attempts + 1, notReceivedAt: new Date() })));
    await assertSucceeds(changeAdvance(db('seller'), (a) => ({ status: 'notReceived', attempts: a.attempts + 1, notReceivedAt: new Date() })));
    await assertSucceeds(changeAdvance(db('arjun'), () => ({ status: 'sent', method: 'zelle', sentAt: new Date(), sentCents: 1000 })));
  });

  test('either side can still cancel while the seller checks', async () => {
    await seedSent();
    await assertSucceeds(endDeal(db('arjun'), { dealStatus: 'cancelled', requestStatus: 'cancelled', cancelledBy: 'arjun' }));
  });
});

// ---- Move-in check and closing (FR-26, FR-28): lib/services/move_in_service.dart, payment_service.dart ----

/** Arjun bought Maya's bed frame: $40 with a $10 advance, $30 due at move-in. */
const seedBought = () => seedAccepted({
  deal: { status: 'sold', soldAt: at(1), queuedRequestIds: [], advance: advanceOf({ status: 'received', method: 'venmo', sentCents: 1000 }) },
  item: { status: 'sold' },
  request: { status: 'confirmed' },
});

const entryDoc = (over = {}) => ({
  dealId: 'deal', itemId: 'item', sellerId: 'seller', sellerName: 'Maya C.', sellerUnitLabel: 'Unit 2',
  isSameUnit: true, itemTitle: 'Bed frame', sellerPhotoUrl: null, present: true, matchesPhotos: true, note: null,
  buyerPhotos: [], originalBalanceCents: 3000, ...over,
});

const checkDoc = (over = {}) => ({
  buyerId: 'arjun', buyerHandoffId: 'h-arjun', addressId: 'addr', entries: [entryDoc()], dealIds: ['deal'],
  status: 'inProgress', startedAt: at(0), confirmedAt: null, ...over,
});

const paymentDoc = (over = {}) => ({
  buyerId: 'arjun', sellerId: 'seller', buyerHandoffId: 'h-arjun', buyerName: 'Arjun R.', sellerName: 'Maya C.',
  sellerUnitLabel: 'Unit 2', isSameUnit: true, dealIds: ['deal'],
  lines: [{ dealId: 'deal', itemId: 'item', itemTitle: 'Bed frame', originalCents: 3000, amountCents: 3000, missing: false, mismatch: false, note: null }],
  amountCents: 3000, status: 'due', method: null, createdAt: at(0), buyerMarkedPaidAt: null, sellerConfirmedAt: null,
  ...over,
});

async function seedCheck(over = {}) {
  await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('moveInChecks/h-arjun').set(checkDoc(over)));
}

/** MoveInService.confirm: the check, the deal and item, and the seller's balance together. */
function confirmCheck(fs, { missing = false } = {}) {
  return fs.runTransaction(async (t) => {
    const deal = (await t.get(fs.doc('deals/deal'))).data();
    const item = (await t.get(fs.doc('items/item'))).data();
    const now = new Date();
    const settled = missing;
    t.set(fs.doc('moveInChecks/h-arjun'), checkDoc({
      status: 'confirmed', confirmedAt: now, entries: [entryDoc(missing ? { present: false, matchesPhotos: null } : {})],
    }));
    t.set(fs.doc('balancePayments/h-arjun_seller'), paymentDoc(missing ? { amountCents: 0, status: 'nothingToPay' } : {}));
    t.set(fs.doc('deals/deal'), { ...deal, status: settled ? 'completed' : 'checked', checkedAt: now, ...(settled ? { completedAt: now } : {}) });
    t.set(fs.doc('items/item'), { ...item, status: settled ? 'completed' : 'checked', updatedAt: now });
  });
}

/** PaymentService.confirmReceived: the balance, the deal, and the item together. */
function confirmBalance(fs) {
  return fs.runTransaction(async (t) => {
    const payment = (await t.get(fs.doc('balancePayments/h-arjun_seller'))).data();
    const deal = (await t.get(fs.doc('deals/deal'))).data();
    const item = (await t.get(fs.doc('items/item'))).data();
    const now = new Date();
    t.set(fs.doc('balancePayments/h-arjun_seller'), { ...payment, status: 'confirmed', sellerConfirmedAt: now });
    t.set(fs.doc('deals/deal'), { ...deal, status: 'completed', completedAt: now });
    t.set(fs.doc('items/item'), { ...item, status: 'completed', updatedAt: now });
  });
}

/** Arjun confirmed the check; $30 is due to Maya. */
async function seedChecked(payment = {}) {
  await seedBought();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    await d.doc('moveInChecks/h-arjun').set(checkDoc({ status: 'confirmed', confirmedAt: at(2) }));
    await d.doc('balancePayments/h-arjun_seller').set(paymentDoc(payment));
    await d.doc('deals/deal').update({ status: 'checked', checkedAt: at(2) });
    await d.doc('items/item').update({ status: 'checked' });
  });
}

describe('move-in check (FR-26)', () => {
  test('the buyer starts a check for their own move-in only', async () => {
    await seedBought();
    await assertSucceeds(db('arjun').doc('moveInChecks/h-arjun').set(checkDoc()));
    await assertFails(db('priya').doc('moveInChecks/h-arjun').set(checkDoc({ buyerId: 'priya' })));
    await assertFails(db('arjun').doc('moveInChecks/h-priya').set(checkDoc({ buyerHandoffId: 'h-priya' })));
  });

  test('only the buyer reads and saves their check', async () => {
    await seedBought();
    await seedCheck();
    await assertSucceeds(db('arjun').doc('moveInChecks/h-arjun').set(checkDoc({ entries: [entryDoc({ present: null })] })));
    await assertFails(db('seller').doc('moveInChecks/h-arjun').get());
    await assertFails(db('priya').doc('moveInChecks/h-arjun').set(checkDoc()));
  });

  test('confirming checks the item and creates the balance in one transaction', async () => {
    await seedBought();
    await seedCheck();
    await assertSucceeds(confirmCheck(db('arjun')));
  });

  test('a missing item leaves nothing to pay, so that deal completes at once', async () => {
    await seedBought();
    await seedCheck();
    await assertSucceeds(confirmCheck(db('arjun'), { missing: true }));
  });

  test('a confirmed check cannot change, and nobody else can confirm it', async () => {
    await seedBought();
    await seedCheck();
    await assertFails(confirmCheck(db('priya')));
    await seedChecked();
    await assertFails(db('arjun').doc('moveInChecks/h-arjun').set(checkDoc({ status: 'inProgress' })));
  });

  test('a deal cannot be marked checked without the confirmed check', async () => {
    await seedBought();
    await seedCheck();
    await assertFails(db('arjun').doc('deals/deal').update({ status: 'checked', checkedAt: new Date() }));
  });
});

describe('closing (FR-28)', () => {
  test('the buyer marks the balance paid with how they paid', async () => {
    await seedChecked();
    await assertSucceeds(db('arjun').doc('balancePayments/h-arjun_seller').update({
      status: 'markedPaid', method: 'zelle', buyerMarkedPaidAt: new Date(),
    }));
  });

  test('not by the seller, not with another method, and the amount never changes', async () => {
    await seedChecked();
    await assertFails(db('seller').doc('balancePayments/h-arjun_seller').update({ status: 'markedPaid', method: 'cash' }));
    await assertFails(db('arjun').doc('balancePayments/h-arjun_seller').update({ status: 'markedPaid', method: 'paypal' }));
    await assertFails(db('arjun').doc('balancePayments/h-arjun_seller').update({ amountCents: 0 }));
  });

  test('the seller confirms: the balance, deal, and item complete together', async () => {
    await seedChecked({ status: 'markedPaid', method: 'cash', buyerMarkedPaidAt: at(3) });
    await assertSucceeds(confirmBalance(db('seller')));
  });

  test('the buyer cannot confirm for the seller, and nothing is confirmed before it is marked paid', async () => {
    await seedChecked({ status: 'markedPaid', method: 'cash' });
    await assertFails(confirmBalance(db('arjun')));
    await seedChecked();
    await assertFails(confirmBalance(db('seller')));
  });

  test('only the two people read a balance', async () => {
    await seedChecked();
    await assertSucceeds(db('arjun').doc('balancePayments/h-arjun_seller').get());
    await assertSucceeds(db('seller').doc('balancePayments/h-arjun_seller').get());
    await assertFails(db('priya').doc('balancePayments/h-arjun_seller').get());
  });

  test('a checked deal can still be cancelled before the handoff is complete (FR-42)', async () => {
    await seedChecked();
    await assertSucceeds(endDeal(db('seller'), { dealStatus: 'cancelled', requestStatus: 'cancelled', cancelledBy: 'seller' }));
  });
});
