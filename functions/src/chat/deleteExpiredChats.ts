// Chats are temporary (US-8, FR-36). Each chat stores deleteAt, 10 days after
// the later of the seller's move-out and the buyer's move-in. This job runs
// every hour and deletes every chat past that time, with all its messages, so
// a chat is gone within an hour of the date shown at the top of it.

import { Firestore, Timestamp, getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";

/** Chats deleted per query. The loop keeps going until none are left. */
const PAGE = 100;

/** Deletes every chat whose deleteAt is at or before [now]. Returns how many. */
export async function deleteChatsDue(db: Firestore, now: Timestamp): Promise<number> {
  let deleted = 0;
  for (;;) {
    const due = await db.collection("chats").where("deleteAt", "<=", now).limit(PAGE).get();
    for (const doc of due.docs) {
      // Removes the chat and its messages subcollection.
      await db.recursiveDelete(doc.ref);
      deleted++;
    }
    if (due.size < PAGE) return deleted;
  }
}

export const deleteExpiredChats = onSchedule(
  { schedule: "every 60 minutes", timeZone: "America/New_York", retryCount: 1 },
  async () => {
    const deleted = await deleteChatsDue(getFirestore(), Timestamp.now());
    if (deleted > 0) logger.info(`Deleted ${deleted} expired chats.`);
  },
);
