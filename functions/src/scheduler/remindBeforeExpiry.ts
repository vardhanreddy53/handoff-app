// The 3-day reminder (FR-25). Every hour, sellers moving out within 3 days
// who still have unsold items are reminded once, while there's still time to
// accept a request. `expiryReminderFor` on the handoff records which move-out
// time the reminder was for, so moving the date sends a fresh one.

import { Firestore, Timestamp, getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";

import { addAlerts, bostonTime } from "./notify";

/** Must match AppConstants.expiryReminderLead in lib/core/constants/app_constants.dart. */
export const REMIND_BEFORE_MS = 3 * 24 * 60 * 60 * 1000;

/** Listed and not sold: what would expire. */
const UNSOLD = ["available", "accepted"];

/** One run: reminds every seller due a reminder. Returns how many were reminded. */
export async function sendExpiryReminders(db: Firestore, now: Timestamp): Promise<number> {
  // Two equality filters need no composite index; the date is checked here.
  const moves = await db.collection("handoffs").where("role", "==", "movingOut").where("status", "==", "active").get();
  let reminded = 0;
  for (const doc of moves.docs) {
    const moveDate = doc.get("moveDate") as Timestamp;
    const left = moveDate.toMillis() - now.toMillis();
    if (left <= 0 || left > REMIND_BEFORE_MS) continue;
    const already = doc.get("expiryReminderFor") as Timestamp | undefined;
    if (already && already.isEqual(moveDate)) continue;

    const items = await db.collection("items").where("sellerHandoffId", "==", doc.id).get();
    const unsold = items.docs.filter((i) => UNSOLD.includes(i.get("status"))).length;

    const batch = db.batch();
    batch.update(doc.ref, { expiryReminderFor: moveDate });
    if (unsold > 0) {
      addAlerts(db, batch, [{
        userId: doc.get("userId"),
        type: "expiryReminder",
        refType: "handoff",
        refId: doc.id,
        title: unsold === 1 ? "1 unsold item expires soon" : `${unsold} unsold items expire soon`,
        body: `They expire at your move-out, ${bostonTime(moveDate)} Boston. You can still accept a request.`,
        actionLabel: "My items",
      }], now);
      reminded++;
    }
    await batch.commit();
  }
  return reminded;
}

export const remindBeforeExpiry = onSchedule(
  { schedule: "every 60 minutes", timeZone: "America/New_York", retryCount: 1 },
  async () => {
    const reminded = await sendExpiryReminders(getFirestore(), Timestamp.now());
    if (reminded > 0) logger.info(`Sent ${reminded} expiry reminders.`);
  },
);
