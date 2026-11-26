// Alerts from Cloud Functions (FR-30). Each one is a `notifications/{id}`
// document shaped like the Notification model in the class diagram, so the
// Alerts feed and the push fan-out can show it with no extra work.

import { DocumentData, DocumentReference, Firestore, Timestamp } from "firebase-admin/firestore";

/** NotificationType values from the class diagram that these functions send. */
export type AlertType =
  | "confirmWindowEnding"
  | "confirmWindowEnded"
  | "itemReopened"
  | "expiryReminder"
  | "itemsExpired"
  | "itemMissing"
  | "itemMismatch"
  | "balanceMarkedPaid"
  | "balanceConfirmed";

export interface Alert {
  userId: string;
  type: AlertType;
  refType: "deal" | "item" | "handoff" | "balancePayment";
  refId: string;
  title: string;
  body: string;
  actionLabel?: string | null;
}

/** A transaction or a batch: anything that can queue a write. */
export interface Writer {
  set(ref: DocumentReference, data: DocumentData): unknown;
}

/** Queues [alerts] in [writer], all created at [now]. */
export function addAlerts(db: Firestore, writer: Writer, alerts: Alert[], now: Timestamp): void {
  for (const a of alerts) {
    const ref = db.collection("notifications").doc();
    const data = {
      userId: a.userId,
      type: a.type,
      refType: a.refType,
      refId: a.refId,
      title: a.title,
      body: a.body,
      actionLabel: a.actionLabel ?? null,
      read: false,
      pushed: false,
      createdAt: now,
    };
    writer.set(ref, data);
  }
}

const boston = new Intl.DateTimeFormat("en-US", {
  timeZone: "America/New_York",
  month: "short",
  day: "numeric",
  hour: "numeric",
  minute: "2-digit",
});

/** "Aug 31, 6:00 PM", in Boston time like the app (NFR-8). */
export function bostonTime(t: Timestamp): string {
  return boston.format(t.toDate()).replace(" at ", ", ");
}

/** "Arjun" from "Arjun R.", or [fallback] when there is no name. */
export function firstName(name: unknown, fallback: string): string {
  const first = typeof name === "string" ? name.trim().split(/\s+/)[0] : "";
  return first ? first : fallback;
}
