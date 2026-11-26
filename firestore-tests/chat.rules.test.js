// Security rule tests for chats and messages (US-8, FR-36, NFR-3), run with
// the other rule tests against the local Firestore emulator.
//
// Each test makes the same writes the app makes (lib/data/repositories/chat_repository.dart),
// as the right person and as the wrong one. Documents match Chat.toMap() and Message.toMap().
// This file uses its own project id, so it can run alongside rules.test.js.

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

/** A verified Northeastern user. */
const db = (uid) =>
  env.authenticatedContext(uid, { email: `${uid}@northeastern.edu`, email_verified: true }).firestore();

// ---- Documents, shaped like the Dart models ----

const itemDoc = (over = {}) => ({
  sellerId: 'seller', sellerHandoffId: 'h-seller', addressId: 'addr', unitId: 'addr_2', unitLabel: 'Unit 2',
  title: 'Bed frame', description: '', priceCents: 4000, isFree: false, photos: [], status: 'available',
  acceptedRequestId: null, acceptedBuyerId: null, dealId: null, expiresAt: at(240), ...over,
});

const chatDoc = (over = {}) => ({
  itemId: 'item', sellerId: 'seller', buyerId: 'arjun', itemTitle: 'Bed frame', itemPhotoUrl: null,
  sellerName: 'Maya C.', buyerName: 'Arjun R.', requestId: null, sharedContacts: {}, lastMessagePreview: null,
  lastMessageAt: null, lastSenderId: null, readAt: {}, deleteAt: at(500), createdAt: at(0), ...over,
});

const messageDoc = (over = {}) => ({
  senderId: 'arjun', text: 'Is the bed frame still available?', kind: 'text', sentAt: new Date(), ...over,
});

/** Maya is moving out of Unit 2 at 242 Mission Hill; Arjun and Priya are moving in. Zoe never joined. */
async function seed({ item = {} } = {}) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    for (const uid of ['seller', 'arjun', 'priya']) {
      await d.doc(`addresses/addr/members/${uid}`).set({ userId: uid });
    }
    await d.doc('items/item').set(itemDoc(item));
    await d.doc('requests/r-arjun').set({ itemId: 'item', sellerId: 'seller', buyerId: 'arjun', status: 'open' });
  });
}

/** Arjun's chat with Maya already exists. */
async function seedChat(over = {}) {
  await env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc('chats/item_arjun').set(chatDoc(over)));
}

// ---- The app's writes (FirestoreChatRepository) ----

/** createIfMissing: read the chat, then create it if it isn't there. */
function startChat(fs, chat, id = `${chat.itemId}_${chat.buyerId}`) {
  return fs.runTransaction(async (t) => {
    const ref = fs.doc(`chats/${id}`);
    if (!(await t.get(ref)).exists) t.set(ref, chat);
  });
}

/** addMessage: the message and the chat's last-message fields together. */
function send(fs, uid, over = {}) {
  const message = messageDoc({ senderId: uid, ...over });
  const batch = fs.batch();
  batch.set(fs.collection('chats/item_arjun/messages').doc(), message);
  batch.update(fs.doc('chats/item_arjun'), {
    lastMessagePreview: message.text.slice(0, 80), lastMessageAt: message.sentAt, lastSenderId: uid,
    [`readAt.${uid}`]: message.sentAt,
  });
  return batch.commit();
}

/** shareContact: the contact and the "shared their number" note together. */
function share(fs, uid, { contactOf = uid, email = `${uid}@northeastern.edu`, phone = '617-555-0100' } = {}) {
  const now = new Date();
  const batch = fs.batch();
  batch.set(fs.collection('chats/item_arjun/messages').doc(),
    messageDoc({ senderId: uid, text: 'Shared their number.', kind: 'contactShared', sentAt: now }));
  batch.update(fs.doc('chats/item_arjun'), {
    [`sharedContacts.${contactOf}`]: { phone, email, sharedAt: now },
    lastMessagePreview: 'Shared their number.', lastMessageAt: now, lastSenderId: uid, [`readAt.${uid}`]: now,
  });
  return batch.commit();
}

// ---- Tests ----

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-handoff-chat',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

after(async () => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await seed();
});

describe('starting a chat (FR-36)', () => {
  test('a buyer at the address starts one about a listed item', async () => {
    await assertSucceeds(startChat(db('arjun'), chatDoc()));
  });

  test('starting it again leaves the first one as it is', async () => {
    await seedChat({ lastMessagePreview: 'Hi', lastMessageAt: at(0), lastSenderId: 'arjun' });
    await assertSucceeds(startChat(db('arjun'), chatDoc()));
    let stored;
    await env.withSecurityRulesDisabled(async (ctx) => {
      stored = (await ctx.firestore().doc('chats/item_arjun').get()).data();
    });
    if (stored.lastMessagePreview !== 'Hi') throw new Error('The existing chat was overwritten');
  });

  test("someone who hasn't joined the address can't", async () => {
    await assertFails(startChat(db('zoe'), chatDoc({ buyerId: 'zoe', buyerName: 'Zoe' })));
  });

  test("a buyer can't start one for someone else, or under another id", async () => {
    await assertFails(startChat(db('arjun'), chatDoc({ buyerId: 'priya' })));
    await assertFails(startChat(db('arjun'), chatDoc(), 'item_someone'));
  });

  test('it starts empty, with nothing shared and a future deletion time', async () => {
    await assertFails(startChat(db('arjun'), chatDoc({ sharedContacts: { arjun: { email: 'x' } } })));
    await assertFails(startChat(db('arjun'), chatDoc({ lastMessageAt: at(0) })));
    await assertFails(startChat(db('arjun'), chatDoc({ deleteAt: at(-1) })));
    await assertFails(startChat(db('arjun'), chatDoc({ extra: true })));
  });

  test('the seller starts one with a buyer who sent a request, and nobody else', async () => {
    await assertSucceeds(startChat(db('seller'), chatDoc({ requestId: 'r-arjun' })));
    await assertFails(startChat(db('seller'), chatDoc({ buyerId: 'priya', requestId: 'r-arjun' })));
    await assertFails(startChat(db('seller'), chatDoc({ buyerId: 'priya' })));
  });

  test("a seller can't message about another seller's item", async () => {
    await assertFails(startChat(db('priya'), chatDoc({ sellerId: 'priya', requestId: 'r-arjun' })));
  });

  test('once accepted, only the buyer it is held for can start one (FR-18)', async () => {
    await env.clearFirestore();
    await seed({ item: { status: 'accepted', acceptedBuyerId: 'arjun', acceptedRequestId: 'r-arjun', dealId: 'd' } });
    await assertSucceeds(startChat(db('arjun'), chatDoc()));
    await assertFails(startChat(db('priya'), chatDoc({ buyerId: 'priya' })));
  });
});

describe('reading a chat (NFR-3)', () => {
  test('only the two people read the chat and its messages', async () => {
    await seedChat();
    await env.withSecurityRulesDisabled((ctx) => ctx.firestore().collection('chats/item_arjun/messages').add(messageDoc()));
    await assertSucceeds(db('arjun').doc('chats/item_arjun').get());
    await assertSucceeds(db('seller').collection('chats/item_arjun/messages').orderBy('sentAt').get());
    await assertFails(db('priya').doc('chats/item_arjun').get());
    await assertFails(db('priya').collection('chats/item_arjun/messages').get());
  });

  test("each person lists their own chats, and can't list anyone else's", async () => {
    await seedChat();
    await assertSucceeds(db('arjun').collection('chats').where('buyerId', '==', 'arjun').get());
    await assertSucceeds(db('seller').collection('chats').where('sellerId', '==', 'seller').get());
    await assertSucceeds(db('seller').collection('chats')
      .where('itemId', '==', 'item').where('sellerId', '==', 'seller').get());
    await assertFails(db('priya').collection('chats').where('buyerId', '==', 'arjun').get());
    await assertFails(db('priya').collection('chats').where('itemId', '==', 'item').get());
  });
});

describe('messages (FR-36)', () => {
  test('both people send messages', async () => {
    await seedChat();
    await assertSucceeds(send(db('arjun'), 'arjun'));
    await assertSucceeds(send(db('seller'), 'seller', { text: 'Yes, still here.' }));
  });

  test("nobody else can post, and nobody can post as someone else", async () => {
    await seedChat();
    await assertFails(send(db('priya'), 'priya'));
    await assertFails(db('arjun').collection('chats/item_arjun/messages').add(messageDoc({ senderId: 'seller' })));
  });

  test('empty and very long messages are refused', async () => {
    await seedChat();
    await assertFails(send(db('arjun'), 'arjun', { text: '' }));
    await assertFails(send(db('arjun'), 'arjun', { text: 'a'.repeat(1001) }));
    await assertSucceeds(send(db('arjun'), 'arjun', { text: 'a'.repeat(1000) }));
  });

  test("messages can't be edited or deleted", async () => {
    await seedChat();
    let ref;
    await env.withSecurityRulesDisabled(async (ctx) => {
      ref = await ctx.firestore().collection('chats/item_arjun/messages').add(messageDoc());
    });
    await assertFails(db('arjun').doc(`chats/item_arjun/messages/${ref.id}`).update({ text: 'Edited' }));
    await assertFails(db('arjun').doc(`chats/item_arjun/messages/${ref.id}`).delete());
  });

  test('nothing can be sent once the chat is past its deletion time', async () => {
    await seedChat({ deleteAt: at(-1) });
    await assertFails(send(db('arjun'), 'arjun'));
  });

  test("the last-message fields can't claim someone else sent it", async () => {
    await seedChat();
    await assertFails(db('arjun').doc('chats/item_arjun').update({
      lastMessagePreview: 'Hi', lastMessageAt: new Date(), lastSenderId: 'seller',
    }));
  });
});

describe('Share my number (FR-36)', () => {
  test('a person shares their own contact, with their own email', async () => {
    await seedChat();
    await assertSucceeds(share(db('arjun'), 'arjun'));
    await assertSucceeds(share(db('seller'), 'seller', { phone: null }));
  });

  test("nobody shares someone else's contact or a different email", async () => {
    await seedChat();
    await assertFails(share(db('arjun'), 'arjun', { contactOf: 'seller', email: 'seller@northeastern.edu' }));
    await assertFails(share(db('arjun'), 'arjun', { email: 'someone@gmail.com' }));
  });

  test("a shared contact can't be changed afterwards", async () => {
    await seedChat({ sharedContacts: { arjun: { phone: '617-555-0100', email: 'arjun@northeastern.edu', sharedAt: at(0) } } });
    await assertFails(share(db('arjun'), 'arjun', { phone: '617-555-0199' }));
  });

  test("the 'shared their number' note needs the contact to be shared with it", async () => {
    await seedChat();
    await assertFails(db('arjun').collection('chats/item_arjun/messages')
      .add(messageDoc({ kind: 'contactShared', text: 'Shared their number.' })));
  });
});

describe('reading markers and the rest of the chat', () => {
  test('each person marks only their own read time', async () => {
    await seedChat();
    await assertSucceeds(db('seller').doc('chats/item_arjun').update({ 'readAt.seller': new Date() }));
    await assertFails(db('seller').doc('chats/item_arjun').update({ 'readAt.arjun': new Date() }));
  });

  test("the people, item, and deletion time can't change, and the app can't delete a chat", async () => {
    await seedChat();
    await assertFails(db('arjun').doc('chats/item_arjun').update({ deleteAt: at(10000) }));
    await assertFails(db('arjun').doc('chats/item_arjun').update({ sellerId: 'priya' }));
    await assertFails(db('seller').doc('chats/item_arjun').update({ buyerName: 'Someone' }));
    await assertFails(db('arjun').doc('chats/item_arjun').delete());
  });
});
