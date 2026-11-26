// Sign-in email with a link and a 6-digit code (FR-1, FR-2).
//
// Firebase can't send a code by itself, so this function sends one email with
// both: the standard email sign-in link, and a code the user can type on their
// phone if they opened the email somewhere else. The email is delivered by the
// Trigger Email extension, which watches the `mail` collection.

import { getAuth, UserRecord } from "firebase-admin/auth";
import { FieldValue, getFirestore, Timestamp } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { createHash, randomInt, timingSafeEqual } from "node:crypto";

const ALLOWED_DOMAIN = "northeastern.edu";
const APP_ID = "edu.northeastern.handoff";
const CODE_LIFETIME_MS = 15 * 60 * 1000; // US-1: 15 minutes
const RESEND_COOLDOWN_MS = 45 * 1000; // Wireframe 10: "Resend code in 0:45"
const MAX_ATTEMPTS = 5;
// Resending adds a new code but keeps the last few valid, so whichever email
// the user opens works (until each one's 15 minutes are up).
const MAX_ACTIVE_CODES = 3;

type StoredCode = { hash: string; expiresAt: Timestamp };

/** The codes in a signInCodes document that haven't expired yet. */
const activeCodes = (codes: unknown, now: number): StoredCode[] =>
  (Array.isArray(codes) ? (codes as StoredCode[]) : []).filter((c) => c.expiresAt.toMillis() > now);

/** Lower-cases the email and rejects anything that isn't @northeastern.edu. */
function normalizeEmail(raw: unknown): string {
  if (typeof raw !== "string") {
    throw new HttpsError("invalid-argument", "Enter your Northeastern email.");
  }
  const email = raw.trim().toLowerCase();
  const at = email.lastIndexOf("@");
  if (at <= 0 || email.slice(at + 1) !== ALLOWED_DOMAIN || /\s/.test(email)) {
    throw new HttpsError("invalid-argument", `Use your @${ALLOWED_DOMAIN} email.`);
  }
  return email;
}

/** Codes are stored only as a hash, keyed by a hash of the email. */
const sha256 = (value: string) => createHash("sha256").update(value).digest("hex");
const codeDoc = (email: string) => getFirestore().collection("signInCodes").doc(sha256(email));

export const sendSignInEmail = onCall(async (request) => {
  const email = normalizeEmail(request.data?.email);
  const ref = codeDoc(email);
  const now = Date.now();

  const existing = await ref.get();
  const lastSent = existing.get("sentAt") as Timestamp | undefined;
  if (lastSent && now - lastSent.toMillis() < RESEND_COOLDOWN_MS) {
    throw new HttpsError("resource-exhausted", "Please wait a moment before asking for another email.");
  }

  const code = randomInt(0, 1_000_000).toString().padStart(6, "0");
  const projectId = process.env.GCLOUD_PROJECT;
  const link = await getAuth().generateSignInWithEmailLink(email, {
    url: `https://${projectId}.firebaseapp.com/finish-sign-in`,
    handleCodeInApp: true,
    iOS: { bundleId: APP_ID },
    android: { packageName: APP_ID, installApp: true },
  });

  // Earlier codes that are still valid keep working, and so does the attempt
  // count, so resending can't be used to get more guesses.
  const previous = activeCodes(existing.get("codes"), now);
  const codes: StoredCode[] = [
    ...previous,
    { hash: sha256(`${email}:${code}`), expiresAt: Timestamp.fromMillis(now + CODE_LIFETIME_MS) },
  ].slice(-MAX_ACTIVE_CODES);
  await ref.set({
    codes,
    sentAt: Timestamp.fromMillis(now),
    attempts: previous.length > 0 ? ((existing.get("attempts") as number | undefined) ?? 0) : 0,
  });

  await getFirestore().collection("mail").add({
    to: email,
    message: {
      subject: `Your Handoff sign-in code: ${code}`,
      text:
        `Tap this link on your phone to sign in to Handoff:\n${link}\n\n` +
        `Opened this email on another device? Type this code in the app instead: ${code}\n\n` +
        "The code expires in 15 minutes. If you didn't ask to sign in, you can ignore this email.",
      html:
        `<p><a href="${link}">Sign in to Handoff</a></p>` +
        `<p>Opened this email on another device? Type this code in the app instead:</p>` +
        `<p style="font-size:28px;font-weight:700;letter-spacing:6px">${code}</p>` +
        "<p>The code expires in 15 minutes. If you didn't ask to sign in, you can ignore this email.</p>",
    },
  });

  return { sentAt: now, expiresAt: now + CODE_LIFETIME_MS };
});

type CheckResult = "ok" | "missing" | "expired" | "locked" | "wrong";

export const verifySignInCode = onCall(async (request) => {
  const email = normalizeEmail(request.data?.email);
  const code = String(request.data?.code ?? "").trim();
  if (!/^\d{6}$/.test(code)) {
    throw new HttpsError("invalid-argument", "Enter the 6-digit code from the email.");
  }

  const ref = codeDoc(email);
  const result = await getFirestore().runTransaction<CheckResult>(async (tx) => {
    const snapshot = await tx.get(ref);
    if (!snapshot.exists) return "missing";
    const codes = activeCodes(snapshot.get("codes"), Date.now());
    const attempts = (snapshot.get("attempts") as number | undefined) ?? 0;
    if (codes.length === 0) {
      tx.delete(ref);
      return "expired";
    }
    if (attempts >= MAX_ATTEMPTS) {
      tx.delete(ref);
      return "locked";
    }
    const actual = Buffer.from(sha256(`${email}:${code}`), "hex");
    const matches = codes.some((c) => timingSafeEqual(Buffer.from(c.hash, "hex"), actual));
    if (!matches) {
      tx.update(ref, { attempts: FieldValue.increment(1) });
      return "wrong";
    }
    tx.delete(ref); // A code works once.
    return "ok";
  });

  switch (result) {
    case "missing":
    case "expired":
      throw new HttpsError("not-found", "This code has expired. Ask for a new email.");
    case "locked":
      throw new HttpsError("resource-exhausted", "Too many tries. Ask for a new email.");
    case "wrong":
      throw new HttpsError("invalid-argument", "That code doesn't match. Check the email and try again.");
    case "ok":
      break;
  }

  // The code proves the user owns the email, so the account is verified.
  const auth = getAuth();
  let user: UserRecord;
  try {
    user = await auth.getUserByEmail(email);
    if (!user.emailVerified) user = await auth.updateUser(user.uid, { emailVerified: true });
  } catch (error) {
    if ((error as { code?: string }).code !== "auth/user-not-found") throw error;
    user = await auth.createUser({ email, emailVerified: true });
  }

  return { token: await auth.createCustomToken(user.uid) };
});
