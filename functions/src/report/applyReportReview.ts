// A reported listing is hidden until it is reviewed (US-4, FR-31). Reviewers
// work in the Firebase console: they open the report and set its status to
// "dismissed" (nothing wrong) or "actionTaken" (take it down). This applies
// that decision to the listing and stamps reviewedAt.
//
// Dismissed: listed again, unless another report on it is still waiting, or
// the seller's move-out has passed (then it expires, as unsold items do).
// Action taken: removed, as if the seller had removed it.

import { Firestore, Timestamp, getFirestore } from "firebase-admin/firestore";
import { onDocumentUpdated } from "firebase-functions/v2/firestore";

type Outcome = "available" | "expired" | "removed" | null;

/** Applies the review of [reportId]. Returns the item's new status, or null if it didn't change. */
export async function applyReview(db: Firestore, reportId: string, now: Timestamp): Promise<Outcome> {
  const reportRef = db.doc(`reports/${reportId}`);
  return db.runTransaction(async (t) => {
    const report = (await t.get(reportRef)).data();
    if (!report || report.status === "pending") return null;
    const itemRef = db.doc(`items/${report.itemId}`);
    const item = (await t.get(itemRef)).data();
    const waiting = await t.get(
      db.collection("reports").where("itemId", "==", report.itemId).where("status", "==", "pending"),
    );

    if (!report.reviewedAt) t.update(reportRef, { reviewedAt: now });
    if (!item || item.status !== "hidden") return null;

    let status: Outcome;
    if (report.status === "actionTaken") {
      status = "removed";
    } else if (!waiting.empty) {
      return null;
    } else {
      status = (item.expiresAt as Timestamp).toMillis() > now.toMillis() ? "available" : "expired";
    }
    t.update(itemRef, { status, updatedAt: now });
    return status;
  });
}

export const applyReportReview = onDocumentUpdated("reports/{reportId}", async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  // Only the first decision counts; stamping reviewedAt fires this again and stops here.
  if (!before || !after || before.status !== "pending" || after.status === "pending") return;
  await applyReview(getFirestore(), event.params.reportId, Timestamp.now());
});
