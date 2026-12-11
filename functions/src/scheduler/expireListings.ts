// Listing expiry (FR-25). Every 15 minutes, listed items still unsold at the
// seller's move-out (`expiresAt`) expire: they leave Browse, their open
// requests close, and the seller and the requesters are told.
//
// Only `available` items expire here. An accepted item's deadline already
// ends at the move-out (FR-20), so the timeout job expires it. Items whose
// advance is sent, or that are sold, are never expired.
//
// The same run completes a seller's move-out once its time has passed and
// every item is finished, so it leaves Home and shows in History (FR-39). It
// also completes a buyer's move-in that has nothing left to do a day after
// move-in day, such as one where nothing was bought; one with purchases
// completes through settleHandoff once every balance is settled.

import { Firestore, Timestamp, getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";

import { Alert, addAlerts } from "./notify";

/** Requests the seller could still have answered. */
const PENDING = ["open", "countered"];

/** Expires one item if it's still listed past its expiry. Returns whose move-out it was, if it did. */
export async function expireItem(
  db: Firestore,
  itemId: string,
  now: Timestamp,
): Promise<{ sellerId: string; handoffId: string } | null> {
  return db.runTransaction(async (tx) => {
    const itemRef = db.doc(`items/${itemId}`);
    const item = (await tx.get(itemRef)).data();
    if (!item || item.status !== "available" || (item.expiresAt as Timestamp).toMillis() > now.toMillis()) {
      return null;
    }
    const requests = await tx.get(db.collection("requests").where("itemId", "==", itemId));
    const title = (item.title as string) || "An item";

    tx.update(itemRef, { status: "expired", updatedAt: now });
    const alerts: Alert[] = [];
    for (const snap of requests.docs) {
      const r = snap.data();
      if (!PENDING.includes(r.status)) continue;
      tx.update(snap.ref, { status: "closed", closedAt: now, updatedAt: now, queuePosition: null });
      alerts.push({
        userId: r.buyerId,
        type: "itemsExpired",
        refType: "item",
        refId: itemId,
        title: `${title} is no longer listed`,
        body: "The seller has moved out, so the listing expired and your request closed.",
      });
    }
    addAlerts(db, tx, alerts, now);
    return { sellerId: item.sellerId as string, handoffId: item.sellerHandoffId as string };
  });
}

/** One run: expires every listed item past its expiry and tells each seller once. Returns how many expired. */
export async function expireDueItems(db: Firestore, now: Timestamp): Promise<number> {
  // Uses the (status, expiresAt) index in firestore.indexes.json.
  const due = await db.collection("items").where("status", "==", "available").where("expiresAt", "<=", now).get();
  // One alert per move-out, however many items expired.
  const perMove = new Map<string, { sellerId: string; count: number }>();
  for (const doc of due.docs) {
    const expired = await expireItem(db, doc.id, now);
    if (!expired) continue;
    const entry = perMove.get(expired.handoffId) ?? { sellerId: expired.sellerId, count: 0 };
    entry.count++;
    perMove.set(expired.handoffId, entry);
  }
  if (perMove.size > 0) {
    const batch = db.batch();
    addAlerts(db, batch, [...perMove].map(([handoffId, { sellerId, count }]) => ({
      userId: sellerId,
      type: "itemsExpired" as const,
      refType: "handoff" as const,
      refId: handoffId,
      title: count === 1 ? "1 unsold item expired" : `${count} unsold items expired`,
      body: "Your move-out time passed, so they are no longer listed. What happens to them is up to you.",
      actionLabel: "My items",
    })), now);
    await batch.commit();
  }
  return [...perMove.values()].reduce((sum, m) => sum + m.count, 0);
}

/** Item states with nothing left to happen. Hidden items can't be relisted after move-out. */
const FINISHED = ["completed", "expired", "removed", "draft", "hidden"];

/** Completes moves-out whose time has passed and whose items are all finished. Returns how many. */
export async function completeFinishedMoveOuts(db: Firestore, now: Timestamp): Promise<number> {
  const moves = await db.collection("handoffs").where("role", "==", "movingOut").where("status", "==", "active").get();
  let completed = 0;
  for (const doc of moves.docs) {
    if ((doc.get("moveDate") as Timestamp).toMillis() > now.toMillis()) continue;
    const items = await db.collection("items").where("sellerHandoffId", "==", doc.id).get();
    if (!items.docs.every((i) => FINISHED.includes(i.get("status")))) continue;
    await doc.ref.update({ status: "completed", closedAt: now });
    completed++;
  }
  return completed;
}

/** Deal states where something is still to happen for the buyer. */
const OPEN_DEALS = ["awaitingConfirmation", "advancePending", "sold", "checked"];

/** Balance states that are done. */
const SETTLED_BALANCES = ["confirmed", "nothingToPay"];

/** How long after move-in day (noon Boston) a move-in with nothing left to do is completed. */
const MOVE_IN_GRACE_MS = 24 * 60 * 60 * 1000;

/** Completes moves-in a day past their date with no open deals and every balance settled. Returns how many. */
export async function completeFinishedMoveIns(db: Firestore, now: Timestamp): Promise<number> {
  const moves = await db.collection("handoffs").where("role", "==", "movingIn").where("status", "==", "active").get();
  let completed = 0;
  for (const doc of moves.docs) {
    if ((doc.get("moveDate") as Timestamp).toMillis() + MOVE_IN_GRACE_MS > now.toMillis()) continue;
    const deals = await db.collection("deals").where("buyerHandoffId", "==", doc.id).get();
    if (deals.docs.some((d) => OPEN_DEALS.includes(d.get("status")))) continue;
    const balances = await db.collection("balancePayments").where("buyerHandoffId", "==", doc.id).get();
    if (!balances.docs.every((b) => SETTLED_BALANCES.includes(b.get("status")))) continue;
    await doc.ref.update({ status: "completed", closedAt: now });
    completed++;
  }
  return completed;
}

export const expireListings = onSchedule(
  { schedule: "every 15 minutes", timeZone: "America/New_York", retryCount: 1 },
  async () => {
    const db = getFirestore();
    const now = Timestamp.now();
    const expired = await expireDueItems(db, now);
    const done = await completeFinishedMoveOuts(db, now);
    const movedIn = await completeFinishedMoveIns(db, now);
    if (expired > 0 || done > 0 || movedIn > 0) {
      logger.info(`Expired ${expired} listings; completed ${done} moves-out and ${movedIn} moves-in.`);
    }
  },
);
