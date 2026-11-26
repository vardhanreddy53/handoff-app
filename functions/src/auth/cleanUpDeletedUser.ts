// When a user deletes their account from Profile (FR-4), the app deletes the
// sign-in account and this function removes their Firestore documents.
// Add other per-user cleanup here (handoffs, listings) as those features land.

import { getFirestore } from "firebase-admin/firestore";
import * as functionsV1 from "firebase-functions/v1";

export const cleanUpDeletedUser = functionsV1.region("us-central1").auth.user().onDelete(async (user) => {
  const db = getFirestore();
  const batch = db.batch();
  batch.delete(db.collection("users").doc(user.uid));
  batch.delete(db.collection("publicProfiles").doc(user.uid));
  await batch.commit();
});
