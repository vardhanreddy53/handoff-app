// The 24-hour confirmation window (FR-20). Every 15 minutes:
// - Deals still waiting after their deadline (`confirmBy`) time out. The item
//   reopens to everyone at the address and the requests in line become open
//   again; if the seller's move-out has passed, the item expires and they close
//   (FR-25). The buyer, the seller, and the people in line are told.
// - Buyers with under 3 hours left are reminded once.
//
// Same steps as DealService.timeOutIfOverdue in the app, which also does this
// when either person opens the deal, so the two never disagree.

import { DocumentReference, Firestore, Timestamp, getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";

import { Alert, addAlerts, bostonTime, firstName } from "./notify";

/** How long before the deadline the buyer is warned. */
export const WARN_BEFORE_MS = 3 * 60 * 60 * 1000;

/** Times out one deal if it's still waiting past its deadline. Returns true if it did. */
export async function timeOutDeal(db: Firestore, dealRef: DocumentReference, now: Timestamp): Promise<boolean> {
  return db.runTransaction(async (tx) => {
    const deal = (await tx.get(dealRef)).data();
    if (!deal || deal.status !== "awaitingConfirmation" || (deal.confirmBy as Timestamp).toMillis() > now.toMillis()) {
      return false;
    }
    const itemRef = db.doc(`items/${deal.itemId}`);
    const item = (await tx.get(itemRef)).data();
    const requestRef = db.doc(`requests/${deal.requestId}`);
    const queued = (deal.queuedRequestIds as string[] | undefined) ?? [];
    const line = await Promise.all(queued.map((id) => tx.get(db.doc(`requests/${id}`))));

    const reopen = !!item && now.toMillis() < (item.expiresAt as Timestamp).toMillis();
    const title = (deal.itemTitle as string) || "The item";
    const buyer = firstName(deal.buyerName, "The buyer");
    const seller = firstName(deal.sellerName, "the seller");

    tx.update(dealRef, { status: "timedOut", endedAt: now, queuedRequestIds: [] });
    tx.update(requestRef, { status: "timedOut", closedAt: now, updatedAt: now, queuePosition: null });
    if (item) {
      tx.update(itemRef, {
        status: reopen ? "available" : "expired",
        acceptedRequestId: null,
        acceptedBuyerId: null,
        dealId: null,
        updatedAt: now,
      });
    }
    const alerts: Alert[] = [
      {
        userId: deal.buyerId,
        type: "confirmWindowEnded",
        refType: "deal",
        refId: dealRef.id,
        title: "Time's up",
        body: `You didn't confirm ${title} in time, so it went back to ${seller}.`,
      },
      {
        userId: deal.sellerId,
        type: "confirmWindowEnded",
        refType: "item",
        refId: deal.itemId,
        title: `${buyer} didn't confirm in time`,
        body: reopen
          ? `${title} is listed again. You can accept another request.`
          : `${title} expired because your move-out time has passed.`,
        actionLabel: reopen ? "See requests" : null,
      },
    ];
    for (const snap of line) {
      const r = snap.data();
      if (!snap.exists || !r || r.status !== "queued") continue;
      tx.update(snap.ref, reopen
        ? { status: "open", queuePosition: null, dealId: null, updatedAt: now }
        : { status: "closed", queuePosition: null, closedAt: now, updatedAt: now });
      if (reopen) {
        alerts.push({
          userId: r.buyerId,
          type: "itemReopened",
          refType: "item",
          refId: deal.itemId,
          title: `${title} is available again`,
          body: "The deal ahead of you fell through. Your request is open again.",
          actionLabel: "Open item",
        });
      }
    }
    addAlerts(db, tx, alerts, now);
    return true;
  });
}

/** Warns the buyer once when under [WARN_BEFORE_MS] is left. Returns true if it did. */
export async function warnBuyer(db: Firestore, dealRef: DocumentReference, now: Timestamp): Promise<boolean> {
  return db.runTransaction(async (tx) => {
    const deal = (await tx.get(dealRef)).data();
    if (!deal || deal.status !== "awaitingConfirmation" || deal.windowWarningSentAt) return false;
    const left = (deal.confirmBy as Timestamp).toMillis() - now.toMillis();
    if (left <= 0 || left > WARN_BEFORE_MS) return false;
    const title = (deal.itemTitle as string) || "your item";
    const zero = (deal.advance?.requestedCents ?? 0) === 0;
    tx.update(dealRef, { windowWarningSentAt: now });
    addAlerts(db, tx, [{
      userId: deal.buyerId,
      type: "confirmWindowEnding",
      refType: "deal",
      refId: dealRef.id,
      title: "Your deadline is close",
      body: `${zero ? "Confirm" : "Send the advance for"} ${title} by ${bostonTime(deal.confirmBy)} Boston, or it goes back to the seller.`,
      actionLabel: zero ? "Confirm" : "Send the advance",
    }], now);
    return true;
  });
}

/** One run: warn, then time out, every waiting deal that's due. */
export async function runConfirmationJobs(db: Firestore, now: Timestamp): Promise<{ warned: number; timedOut: number }> {
  // Few deals are waiting at once (each lasts at most 24 hours), so one
  // equality query is enough and needs no composite index.
  const waiting = await db.collection("deals").where("status", "==", "awaitingConfirmation").get();
  let warned = 0;
  let timedOut = 0;
  for (const doc of waiting.docs) {
    const due = (doc.get("confirmBy") as Timestamp).toMillis() <= now.toMillis();
    if (due) {
      if (await timeOutDeal(db, doc.ref, now)) timedOut++;
    } else if (await warnBuyer(db, doc.ref, now)) {
      warned++;
    }
  }
  return { warned, timedOut };
}

export const timeOutConfirmations = onSchedule(
  { schedule: "every 15 minutes", timeZone: "America/New_York", retryCount: 1 },
  async () => {
    const { warned, timedOut } = await runConfirmationJobs(getFirestore(), Timestamp.now());
    if (warned || timedOut) logger.info(`Confirmation window: warned ${warned}, timed out ${timedOut}.`);
  },
);
