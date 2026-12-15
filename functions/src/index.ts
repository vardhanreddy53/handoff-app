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

// SchedulerService (FR-20, FR-25): confirmation timeouts, listing expiry, the 3-day reminder,
// and keeping listings in step with the seller's move-out time.
export { timeOutConfirmations } from "./scheduler/timeOutConfirmations";
export { expireListings } from "./scheduler/expireListings";
export { remindBeforeExpiry } from "./scheduler/remindBeforeExpiry";
export { syncMoveOut } from "./scheduler/syncMoveOut";

// After the move-in check (FR-26, FR-28): alerts for missing, mismatched, and paid items,
// completing the buyer's handoff once every seller is settled, and taking a deal
// cancelled after the check off the buyer's balance (FR-42).
export { settleHandoff } from "./movein/settleHandoff";
export { dropCancelledDealFromBalance } from "./movein/dropCancelledDeal";
