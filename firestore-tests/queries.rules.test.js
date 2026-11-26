// Every list query the app runs (lib/data/repositories), run as the person
// who runs it, against firestore.rules (NFR-3).
//
// Firestore allows a list query only when it can tell from the query's own
// filters that every result passes the read rule. A rule that is fine for
// reading one document by id can still refuse every list, for example
// `uid in [resource.data.buyerId, resource.data.sellerId]`, which broke
// History and the balance screens. Add a test here for each new query.
//
// Uses its own project id, so it runs alongside the other rule test files.

import { readFileSync } from 'node:fs';
import { after, before, describe, test } from 'node:test';

import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import 'firebase/compat/firestore';

firebase.firestore.setLogLevel('silent');

let env;

const db = (uid) =>
  env.authenticatedContext(uid, { email: `${uid}@northeastern.edu`, email_verified: true }).firestore();

const now = new Date();

/**
 * Maya is moving out of Unit 2 at 242 Mission Hill and sold Arjun her bed
 * frame; Arjun is moving into Unit 2. Zoe never joined the address.
 */
async function seed() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    for (const uid of ['maya', 'arjun']) await d.doc(`addresses/addr/members/${uid}`).set({ userId: uid });
    await d.doc('units/addr_2').set({ addressId: 'addr', normalizedUnit: '2', displayLabel: 'Unit 2', createdAt: now });
    await d.doc('handoffs/h-maya').set({ userId: 'maya', addressId: 'addr', unitId: 'addr_2', role: 'movingOut', status: 'active', moveDate: now });
    await d.doc('handoffs/h-arjun').set({ userId: 'arjun', addressId: 'addr', unitId: 'addr_2', role: 'movingIn', status: 'completed', moveDate: now });
    await d.doc('items/lamp').set({ sellerId: 'maya', addressId: 'addr', unitId: 'addr_2', status: 'available', expiresAt: now });
    await d.doc('items/bed').set({ sellerId: 'maya', addressId: 'addr', unitId: 'addr_2', status: 'completed', acceptedBuyerId: 'arjun', dealId: 'deal', expiresAt: now });
    await d.doc('requests/r1').set({ itemId: 'bed', sellerId: 'maya', buyerId: 'arjun', status: 'confirmed' });
    await d.doc('deals/deal').set({ itemId: 'bed', requestId: 'r1', sellerId: 'maya', buyerId: 'arjun', status: 'completed' });
    await d.doc('photoRequests/p1').set({ itemId: 'lamp', sellerId: 'maya', buyerId: 'arjun', status: 'open' });
    await d.doc('chats/bed_arjun').set({ itemId: 'bed', sellerId: 'maya', buyerId: 'arjun', deleteAt: now });
    await d.doc('balancePayments/h-arjun_maya').set({ buyerId: 'arjun', sellerId: 'maya', buyerHandoffId: 'h-arjun', status: 'confirmed' });
  });
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-handoff-queries',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
  await seed();
});

after(async () => env?.cleanup());

describe('list queries the app runs are allowed for the right person', () => {
  test('handoffs: Home, the address flow, and History', async () => {
    const handoffs = db('arjun').collection('handoffs');
    await assertSucceeds(handoffs.where('userId', '==', 'arjun').get());
    await assertSucceeds(handoffs.where('userId', '==', 'arjun').where('unitId', '==', 'addr_2').get());
    await assertSucceeds(handoffs.where('userId', '==', 'arjun').where('addressId', '==', 'addr').get());
  });

  test('units and items at an address: the address flow and Browse', async () => {
    const fs = db('arjun');
    await assertSucceeds(fs.collection('units').where('addressId', '==', 'addr').get());
    const listed = fs.collection('items').where('addressId', '==', 'addr').where('status', '==', 'available');
    await assertSucceeds(listed.get());
    await assertSucceeds(listed.where('unitId', '==', 'addr_2').get());
  });

  test("items by seller: My items (Selling) and History", async () => {
    await assertSucceeds(db('maya').collection('items').where('sellerId', '==', 'maya').get());
  });

  test('requests: the Requests page, My items, and the item page', async () => {
    const asSeller = db('maya').collection('requests');
    await assertSucceeds(asSeller.where('itemId', '==', 'bed').where('sellerId', '==', 'maya').get());
    await assertSucceeds(asSeller.where('sellerId', '==', 'maya').get());
    const asBuyer = db('arjun').collection('requests');
    await assertSucceeds(asBuyer.where('buyerId', '==', 'arjun').get());
    await assertSucceeds(asBuyer.where('buyerId', '==', 'arjun').where('itemId', '==', 'bed').get());
  });

  test('deals: My items and History, on both sides', async () => {
    await assertSucceeds(db('arjun').collection('deals').where('buyerId', '==', 'arjun').get());
    await assertSucceeds(db('maya').collection('deals').where('sellerId', '==', 'maya').get());
  });

  test('photo requests: Manage item', async () => {
    await assertSucceeds(db('maya').collection('photoRequests')
      .where('itemId', '==', 'lamp').where('sellerId', '==', 'maya').where('status', '==', 'open').get());
  });

  test('chats: the chat list and an item\'s chats', async () => {
    await assertSucceeds(db('arjun').collection('chats').where('buyerId', '==', 'arjun').get());
    await assertSucceeds(db('maya').collection('chats').where('sellerId', '==', 'maya').get());
    await assertSucceeds(db('maya').collection('chats').where('itemId', '==', 'bed').where('sellerId', '==', 'maya').get());
  });

  test('balances: Pay balance, the seller\'s confirm screen, and History (FR-28, FR-39)', async () => {
    const asBuyer = db('arjun').collection('balancePayments');
    await assertSucceeds(asBuyer.where('buyerId', '==', 'arjun').where('buyerHandoffId', '==', 'h-arjun').get());
    await assertSucceeds(asBuyer.where('buyerId', '==', 'arjun').get());
    await assertSucceeds(db('maya').collection('balancePayments').where('sellerId', '==', 'maya').get());
  });
});

describe("nobody can list someone else's records", () => {
  test('balances, deals, requests, and chats', async () => {
    const zoe = db('zoe');
    await assertFails(zoe.collection('balancePayments').where('buyerId', '==', 'arjun').get());
    await assertFails(zoe.collection('balancePayments').where('sellerId', '==', 'maya').get());
    await assertFails(zoe.collection('deals').where('buyerId', '==', 'arjun').get());
    await assertFails(zoe.collection('requests').where('sellerId', '==', 'maya').get());
    await assertFails(zoe.collection('chats').where('buyerId', '==', 'arjun').get());
  });

  test("items at an address the person hasn't joined", async () => {
    await assertFails(db('zoe').collection('items').where('addressId', '==', 'addr').where('status', '==', 'available').get());
  });
});
