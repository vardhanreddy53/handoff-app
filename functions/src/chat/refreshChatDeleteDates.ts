// A chat is deleted 10 days after the later of the seller's move-out and the
// buyer's move-in (US-8). When either person changes their move date, this
// moves deleteAt on their chats at that address, so a later move never loses
// a chat early. Only Cloud Functions change deleteAt; the app can't.

import { Firestore, Timestamp, getFirestore } from "firebase-admin/firestore";
import { onDocumentUpdated } from "firebase-functions/v2/firestore";

/** Must match Chat.minDeleteDays in lib/data/models/chat.dart. */
export const MIN_DELETE_DAYS = 10;
const DAY_MS = 24 * 60 * 60 * 1000;

export function deleteAtFor(sellerMoveOut: Timestamp, buyerMoveIn: Timestamp): Timestamp {
  const later = Math.max(sellerMoveOut.toMillis(), buyerMoveIn.toMillis());
  return Timestamp.fromMillis(later + MIN_DELETE_DAYS * DAY_MS);
}

interface HandoffData {
  userId: string;
  addressId: string;
  role: "movingOut" | "movingIn";
  moveDate: Timestamp;
}

/** The buyer's active move-in date at [addressId], if they still have one. */
async function moveInDate(db: Firestore, buyerId: string, addressId: string): Promise<Timestamp | null> {
  const found = await db.collection("handoffs")
    .where("userId", "==", buyerId)
    .where("addressId", "==", addressId)
    .get();
  const active = found.docs.map((d) => d.data()).find((h) => h.role === "movingIn" && h.status === "active");
  return (active?.moveDate as Timestamp | undefined) ?? null;
}

/** Recomputes deleteAt on the chats that [handoff] belongs to. Returns how many changed. */
export async function refreshChatsFor(db: Firestore, handoffId: string, handoff: HandoffData): Promise<number> {
  const asSeller = handoff.role === "movingOut";
  const chats = await db.collection("chats").where(asSeller ? "sellerId" : "buyerId", "==", handoff.userId).get();
  let changed = 0;
  for (const chat of chats.docs) {
    const data = chat.data();
    const item = (await db.doc(`items/${data.itemId}`).get()).data();
    if (!item) continue;

    let sellerMoveOut: Timestamp;
    let buyerMoveIn: Timestamp | null;
    if (asSeller) {
      if (item.sellerHandoffId !== handoffId) continue;
      sellerMoveOut = handoff.moveDate;
      buyerMoveIn = await moveInDate(db, data.buyerId, item.addressId);
    } else {
      if (item.addressId !== handoff.addressId) continue;
      sellerMoveOut = item.expiresAt as Timestamp;
      buyerMoveIn = handoff.moveDate;
    }
    const deleteAt = deleteAtFor(sellerMoveOut, buyerMoveIn ?? sellerMoveOut);
    if (!deleteAt.isEqual(data.deleteAt as Timestamp)) {
      await chat.ref.update({ deleteAt });
      changed++;
    }
  }
  return changed;
}

export const refreshChatDeleteDates = onDocumentUpdated("handoffs/{handoffId}", async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data() as HandoffData | undefined;
  if (!before || !after) return;
  if ((before.moveDate as Timestamp).isEqual(after.moveDate)) return;
  await refreshChatsFor(getFirestore(), event.params.handoffId, after);
});
