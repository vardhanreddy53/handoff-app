// When a seller changes their move-out time, their listings and any pending
// deadline follow it (FR-20, FR-25). Items copy the move-out as `expiresAt`
// when they're created, so without this they'd keep the old time. Only Cloud
// Functions change `expiresAt` and `confirmBy`; security rules stop the app.

import { Firestore, Timestamp, getFirestore } from "firebase-admin/firestore";
import { onDocumentUpdated } from "firebase-functions/v2/firestore";

/** Must match AppConstants.confirmationWindow in lib/core/constants/app_constants.dart. */
export const CONFIRM_WINDOW_MS = 24 * 60 * 60 * 1000;

/** Items that still expire: not sold, expired, or removed. */
const LIVE = ["draft", "available", "accepted", "advancePending"];

/** Moves the seller's items and waiting deals to [moveOut]. Returns how many items changed. */
export async function syncListingsToMoveOut(db: Firestore, handoffId: string, moveOut: Timestamp): Promise<number> {
  const items = await db.collection("items").where("sellerHandoffId", "==", handoffId).get();
  let changed = 0;
  for (const doc of items.docs) {
    if (!LIVE.includes(doc.get("status"))) continue;
    const batch = db.batch();
    if (!(doc.get("expiresAt") as Timestamp).isEqual(moveOut)) {
      batch.update(doc.ref, { expiresAt: moveOut });
      changed++;
    }
    // A waiting deal's deadline is 24 hours after acceptance, or the move-out if sooner (FR-20).
    const dealId = doc.get("dealId") as string | null;
    if (dealId) {
      const deal = await db.doc(`deals/${dealId}`).get();
      if (deal.exists && deal.get("status") === "awaitingConfirmation") {
        const full = (deal.get("createdAt") as Timestamp).toMillis() + CONFIRM_WINDOW_MS;
        const confirmBy = Timestamp.fromMillis(Math.min(full, moveOut.toMillis()));
        if (!confirmBy.isEqual(deal.get("confirmBy"))) {
          batch.update(deal.ref, { confirmBy, windowEndsAtMoveOut: moveOut.toMillis() <= full });
        }
      }
    }
    await batch.commit();
  }
  return changed;
}

export const syncMoveOut = onDocumentUpdated("handoffs/{handoffId}", async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!before || !after || after.role !== "movingOut") return;
  if ((before.moveDate as Timestamp).isEqual(after.moveDate)) return;
  await syncListingsToMoveOut(getFirestore(), event.params.handoffId, after.moveDate as Timestamp);
});
