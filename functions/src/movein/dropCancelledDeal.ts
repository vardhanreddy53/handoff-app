// A deal cancelled after the move-in check (FR-42) comes off the buyer's
// balance with that seller, so they aren't asked to pay for it. The app can't
// change a balance once it's created (security rules), so this runs here.
//
// Only a balance that's still due changes. Once the buyer has marked it paid,
// money has moved, and Handoff doesn't track refunds (FR-42); the seller's
// confirmation already skips the cancelled deal.
//
// If nothing is left to pay, the balance is settled at once, the same way the
// move-in check settles a $0 balance: the remaining items are completed, and
// settleHandoff then completes the buyer's handoff if everything is settled.

import { DocumentData, Firestore, Timestamp, getFirestore } from "firebase-admin/firestore";
import { onDocumentUpdated } from "firebase-functions/v2/firestore";

interface Line {
  dealId: string;
  amountCents: number;
}

/** Takes [dealId] off its balance if it was cancelled after the check. Returns true if the balance changed. */
export async function dropCancelledDeal(db: Firestore, dealId: string,
  before: DocumentData | undefined, after: DocumentData | undefined, now: Timestamp): Promise<boolean> {
  if (before?.status !== "checked" || after?.status !== "cancelled") return false;
  const ref = db.doc(`balancePayments/${after.buyerHandoffId}_${after.sellerId}`);

  return db.runTransaction(async (tx) => {
    const payment = (await tx.get(ref)).data();
    if (!payment || payment.status !== "due") return false;
    const all = (payment.lines as Line[] | undefined) ?? [];
    const lines = all.filter((l) => l.dealId !== dealId);
    if (lines.length === all.length) return false;
    const amountCents = lines.reduce((sum, l) => sum + (l.amountCents ?? 0), 0);
    const dealIds = lines.map((l) => l.dealId);

    if (amountCents > 0) {
      tx.update(ref, { lines, dealIds, amountCents });
      return true;
    }

    // Nothing left to pay: complete what's left, like a $0 balance at the check.
    // Every read comes before the first write in a transaction.
    const deals = await Promise.all(dealIds.map((id) => tx.get(db.doc(`deals/${id}`))));
    const open = deals.filter((d) => d.get("status") === "checked");
    for (const d of open) {
      tx.update(d.ref, { status: "completed", completedAt: now });
      tx.update(db.doc(`items/${d.get("itemId")}`), { status: "completed", updatedAt: now });
    }
    tx.update(ref, { lines, dealIds, amountCents: 0, status: "nothingToPay" });
    return true;
  });
}

export const dropCancelledDealFromBalance = onDocumentUpdated("deals/{dealId}", async (event) => {
  await dropCancelledDeal(getFirestore(), event.params.dealId, event.data?.before.data(),
    event.data?.after.data(), Timestamp.now());
});
