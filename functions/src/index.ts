// Cloud Functions entry point. Each function lives in its own file so we can
// work on different functions without editing the same file.
//
// Sai Vardhan: auth/ (sign-in code, account cleanup), chat/ (deletion), report/ (reviews), push fan-out.
// Sai Dheekshit: SchedulerService jobs (expiry, reminders, confirmation timeouts).

import { initializeApp } from "firebase-admin/app";
import { setGlobalOptions } from "firebase-functions/v2";

initializeApp();

// Close to the Firestore database (nam5). The app calls functions in this region (lib/app/firebase_setup.dart).
setGlobalOptions({ region: "us-central1" });

export { sendSignInEmail, verifySignInCode } from "./auth/signInCode";
export { cleanUpDeletedUser } from "./auth/cleanUpDeletedUser";
export { deleteExpiredChats } from "./chat/deleteExpiredChats";
export { refreshChatDeleteDates } from "./chat/refreshChatDeleteDates";
export { applyReportReview } from "./report/applyReportReview";
