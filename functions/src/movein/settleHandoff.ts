// After the move-in check (FR-26, FR-28). Balances are written by the app;
// this tells the other person what happened, since the app can't write alerts:
// - A new balance: the seller hears about missing and mismatched items.
// - Marked paid: the seller is asked to check and confirm.
// - Confirmed: the buyer hears it's done.
// Once every seller is settled, the buyer's handoff is complete and moves to History (FR-39).

import { DocumentData, Firestore, Timestamp, getFirestore } from "firebase-admin/firestore";
import { onDocumentWritten } from "firebase-functions/v2/firestore";

import { Alert, addAlerts, firstName } from "../scheduler/notify";

/** "$30", "$12.50": like MoneyUtils.format in the app. */
export function money(cents: number): string {
  return cents % 100 === 0 ? `$${(cents / 100).toLocaleString("en-US")}` : `$${(cents / 100).toFixed(2)}`;
}

const SETTLED = ["confirmed", "nothingToPay"];

interface Line {
  itemId: string;
  itemTitle: string;
  missing: boolean;
  mismatch: boolean;
  note?: string | null;
}

/** The alerts for a balance that changed from [before] to [after]. */
export function alertsFor(paymentId: string, before: DocumentData | undefined,
  after: DocumentData): Alert[] {
  const buyer = firstName(after.buyerName, "The buyer");
  const seller = firstName(after.sellerName, "The seller");
  if (!before) {
    return ((after.lines as Line[] | undefined) ?? []).flatMap((line): Alert[] => {
      if (line.missing) {
        return [{
          userId: after.sellerId, type: "itemMissing", refType: "item", refId: line.itemId,
          title: `${line.itemTitle} was missing at move-in`,
          body: `${buyer} marked it missing, so it was taken off their balance. Sort out any advance between you.`,
        }];
      }
      if (line.mismatch) {
        return [{
          userId: after.sellerId, type: "itemMismatch", refType: "item", refId: line.itemId,
          title: `${line.itemTitle} didn't match the photos`,
          body: line.note ? `${buyer} said: "${line.note}". The balance didn't change.` : `${buyer} said it didn't match. The balance didn't change.`,
        }];
      }
      return [];
    });
  }
  if (before.status === "due" && after.status === "markedPaid") {
    const method = typeof after.method === "string" ? ` with ${after.method[0].toUpperCase()}${after.method.slice(1)}` : "";
    return [{
      userId: after.sellerId, type: "balanceMarkedPaid", refType: "balancePayment", refId: paymentId,
      title: `${buyer} paid the ${money(after.amountCents)} balance`,
      body: `${buyer} says they paid${method}. Check your payment app, then confirm.`, actionLabel: "Confirm",
    }];
  }
  if (before.status === "markedPaid" && after.status === "confirmed") {
    return [{
      userId: after.buyerId, type: "balanceConfirmed", refType: "balancePayment", refId: paymentId,
      title: `${seller} confirmed your payment`,
      body: `Your items from ${seller} are all settled.`,
    }];
  }
  return [];
}

/** Completes the buyer's handoff once the check is confirmed and every balance is settled. Returns true if it did. */
export async function completeBuyerHandoffIfSettled(db: Firestore, buyerHandoffId: string, now: Timestamp): Promise<boolean> {
  const check = (await db.doc(`moveInChecks/${buyerHandoffId}`).get()).data();
  if (!check || check.status !== "confirmed") return false;
  const payments = await db.collection("balancePayments").where("buyerHandoffId", "==", buyerHandoffId).get();
  if (payments.empty || !payments.docs.every((p) => SETTLED.includes(p.get("status")))) return false;
  return db.runTransaction(async (tx) => {
    const ref = db.doc(`handoffs/${buyerHandoffId}`);
    const handoff = (await tx.get(ref)).data();
    if (!handoff || handoff.status !== "active") return false;
    tx.update(ref, { status: "completed", closedAt: now });
    return true;
  });
}

/** Everything for one balance write. */
export async function onBalanceWritten(db: Firestore, paymentId: string,
  before: DocumentData | undefined, after: DocumentData | undefined,
  now: Timestamp): Promise<void> {
  if (!after) return;
  const alerts = alertsFor(paymentId, before, after);
  if (alerts.length > 0) {
    const batch = db.batch();
    addAlerts(db, batch, alerts, now);
    await batch.commit();
  }
  if (SETTLED.includes(after.status) && before?.status !== after.status) {
    await completeBuyerHandoffIfSettled(db, after.buyerHandoffId, now);
  }
}

export const settleHandoff = onDocumentWritten("balancePayments/{paymentId}", async (event) => {
  await onBalanceWritten(getFirestore(), event.params.paymentId, event.data?.before.data(),
    event.data?.after.data(), Timestamp.now());
});
