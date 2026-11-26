# Handoff: Class Diagram

This diagram follows the final SRS in [handoff_srs.md](handoff_srs.md). Only MVP requirements are modeled. Backlog features (FR-7 building aliases, FR-24 pickup scheduling, FR-27 move-in undo, FR-29 payment shortcuts, FR-32 user reports, FR-33 reliability record, FR-37 localization, NFR-11 offline access) are intentionally left out.

## Conventions

- Money is stored as `int` cents (`priceCents`, `amountCents`) to avoid rounding errors.
- All `DateTime` values are stored in UTC. `TimeFormatter` shows them in Boston time and the user's local time (NFR-8).
- `?` marks a nullable field. `$` marks a static member.
- Entities hold their own state changes (for example, `Request.accept()`). Services coordinate between entities, repositories, and notifications.
- The app never processes, holds, or refunds money (FR-22). `PaymentMethod` only records how the buyer paid outside the app.
- The payment the seller asks for on acceptance is always called the **advance**, never "token" (NFR-7). `deviceTokens` are push-notification (FCM) device tokens and are unrelated.
- Relationship arrows: `*--` composition (the part cannot exist without the whole), `o--` aggregation, `-->` association, `..>` dependency, `..|>` implements.

## Contents

1. [Overview](#1-overview)
2. [Accounts, addresses, and handoffs](#2-accounts-addresses-and-handoffs)
3. [Listings](#3-listings)
4. [Requests, deals, and advances](#4-requests-deals-and-advances)
5. [Move-in check, balance payment, and history](#5-move-in-check-balance-payment-and-history)
6. [Chat](#6-chat)
7. [Safety, notifications, and ads](#7-safety-notifications-and-ads)
8. [Repositories](#8-repositories)
9. [Services](#9-services)

---

## 1. Overview

How the main entities connect. Fields and methods are in the sections that follow.

```mermaid
classDiagram
    direction LR
    User "1" --> "0..*" Handoff : starts
    Address "1" *-- "1..*" Unit : contains
    Handoff "0..*" --> "1" Unit : moving in or out of
    User "1" --> "0..*" Item : sells
    Unit "1" o-- "0..*" Item : holds
    Item "1" *-- "1..5" Photo : has
    Item "1" *-- "0..1" AiDraft : drafted by
    Item "1" --> "0..*" PhotoRequest : receives
    Item "1" --> "0..*" Request : receives
    Item "1" --> "0..*" Chat : one per buyer
    Chat "1" *-- "0..*" Message : contains
    User "1" --> "0..*" Request : sends
    Request "1" *-- "1..*" Offer : price history
    Request "1" --> "0..1" Deal : becomes
    Deal "1" *-- "1" Advance : has
    Deal "1" --> "0..1" Cancellation : records
    MoveInCheck "1" *-- "1..*" MoveInEntry : contains
    MoveInEntry "0..*" --> "1" Deal : checks
    BalancePayment "0..*" --> "1..*" Deal : settles
    User "1" --> "0..*" HistoryEntry : past handoffs
    User "1" --> "0..*" Report : files
    User "1" --> "0..*" Notification : receives
```

---

## 2. Accounts, addresses, and handoffs

An **Address** is a building in a standard format. A **Unit** is one apartment in it. A **Handoff** links a user to a unit with a role and a move date, so one user can be moving out of one unit and into another at the same time.

```mermaid
classDiagram
    class User {
        +String id
        +String name
        +String email
        +bool emailVerified
        +bool profileComplete
        +String? photoUrl
        -String? phone
        +String timeZone
        +NotificationPreferences notificationPrefs
        +BrowseSort? savedBrowseSort
        +RequestSort? savedRequestSort
        +List~String~ deviceTokens
        +DateTime createdAt
        +DateTime lastActiveAt
        +isNortheasternEmail(String email) bool$
        +completeProfile(String name, String? photoUrl, String? phone, bool pushEnabled) void
        +updateProfile(String name, String? photoUrl, String? phone) void
        +rememberBrowseSort(BrowseSort sort) void
        +rememberRequestSort(RequestSort sort) void
        +addDeviceToken(String token) void
        +removeDeviceToken(String token) void
    }

    class NotificationPreferences {
        +bool pushEnabled
        +bool requestsAndOffers
        +bool dealUpdates
        +bool messages
        +bool reminders
        +setPushEnabled(bool enabled) void
        +isEnabled(NotificationType type) bool
    }

    class Address {
        +String id
        +String normalizedKey
        +String displayAddress
        +String street
        +String city
        +String state
        +String zip
        +double latitude
        +double longitude
        +String timeZone
        +DateTime createdAt
        +normalize(AddressSuggestion suggestion) String$
    }

    class Unit {
        +String id
        +String addressId
        +String normalizedUnit
        +String displayLabel
        +DateTime createdAt
        +normalize(String rawUnit) String$
    }

    class Handoff {
        +String id
        +String userId
        +String addressId
        +String unitId
        +HandoffRole role
        +DateTime moveDate
        +String addressLabel
        +String unitLabel
        +HandoffStatus status
        +DateTime createdAt
        +DateTime? closedAt
        +isMovingOut() bool
        +daysUntilMove(DateTime now) int
        +changeMoveDate(DateTime date) void
        +close() void
    }

    class AddressPrediction {
        <<value>>
        +String placeId
        +String mainText
        +String secondaryText
    }

    class AddressSuggestion {
        <<value>>
        +String placeId
        +String displayAddress
        +String street
        +String city
        +String state
        +String zip
        +double latitude
        +double longitude
    }

    class JoinResult {
        <<value>>
        +Address address
        +Unit unit
        +Handoff handoff
        +bool addressCreated
        +bool unitCreated
        +List~UnitSummary~ unitsAtAddress
        +savedAsLabel() String
    }

    class UnitSummary {
        <<value>>
        +String unitId
        +String displayLabel
        +int availableItemCount
        +bool isOwnUnit
    }

    class HandoffRole {
        <<enumeration>>
        movingOut
        movingIn
    }

    class HandoffStatus {
        <<enumeration>>
        active
        completed
        closed
    }

    User "1" *-- "1" NotificationPreferences
    User "1" --> "0..*" Handoff : starts
    Handoff "0..*" --> "1" Unit : for
    Handoff "0..*" --> "1" Address : at
    Address "1" *-- "1..*" Unit : contains
    Handoff --> HandoffRole
    Handoff --> HandoffStatus
    JoinResult --> Address
    JoinResult --> Unit
    JoinResult --> Handoff
    JoinResult "1" *-- "0..*" UnitSummary
    Address ..> AddressSuggestion : normalized from
```

**Notes**
- Implements FR-1 to FR-6, FR-38, and part of FR-4, FR-17, FR-30, and FR-40 (US-1, US-2).
- `Address.normalizedKey` is the unique key for a building, so existing addresses are reused (FR-5). `latitude` and `longitude` come from the autocomplete result and place the building on the map (FR-40).
- Autocomplete returns `AddressPrediction` rows; `AddressService.resolve()` then looks up the picked one as a full `AddressSuggestion` with its position. `PlacesGateway` (Google Places API) is in Section 8.
- `Address.id` is its `normalizedKey`, and `Unit.id` is `{addressId}_{normalizedUnit}`, so `getOrCreate()` never makes duplicates when roommates join at the same time (FR-5, FR-6). Joining also adds the user to `addresses/{id}/members`, which security rules use to show units and items only to people at the address (NFR-3).
- `Handoff.moveDate` is the exact move-out time in Boston for movers-out, which ends listings (FR-25) and caps the confirmation window (FR-20); for movers-in it is noon Boston on the move-in day. `addressLabel` and `unitLabel` are copied in so Home needs no extra reads.
- `Unit.normalize()` maps "Apt #2", "Unit 2", "#2", and "2" to `"2"`. `JoinResult.savedAsLabel()` returns "Saved as Unit 2" (FR-5).
- `User.completeProfile()` runs after the first sign-in: display name, optional photo and phone, and whether push alerts are on (FR-38). `NotificationPreferences` holds the alert settings that users change from Profile (FR-4) and that every push alert follows (FR-30).
- `savedBrowseSort` and `savedRequestSort` remember the user's sort choice (FR-17). `BrowseSort` and `RequestSort` are defined in Section 9.
- `phone` is private. It is only revealed when its owner taps "Share my number" in a chat (Section 6, FR-36, NFR-3).
- `Handoff` lets one user be moving out and moving in at the same time, all shown on Home (FR-3).

---

## 3. Listings

```mermaid
classDiagram
    class Item {
        +String id
        +String sellerId
        +String sellerHandoffId
        +String addressId
        +String unitId
        +String title
        +ItemCategory category
        +ItemCondition condition
        +String description
        +int priceCents
        +bool isFree
        +List~Photo~ photos
        +AiDraft? aiDraft
        +ItemStatus status
        +String? acceptedRequestId
        +String? dealId
        +DateTime expiresAt
        +DateTime createdAt
        +DateTime updatedAt
        +DateTime? publishedAt
        +int maxPhotos$
        +canPublish() bool
        +publish(DateTime now) void
        +updatePrice(int priceCents) void
        +setFree(bool free) void
        +updateDetails(String title, ItemCategory category, ItemCondition condition, String description) void
        +addPhoto(Photo photo) void
        +removePhoto(String photoId) void
        +reorderPhotos(List~String~ photoIds) void
        +markAccepted(String requestId) void
        +markAdvancePending() void
        +markSold(String dealId) void
        +markChecked() void
        +markCompleted() void
        +reopen() void
        +expire() void
        +hide() void
        +remove() void
        +isLocked() bool
        +isAvailable() bool
        +isExpired(DateTime now) bool
        +matchesKeyword(String keyword) bool
    }

    class Photo {
        +String id
        +String url
        +String storagePath
        +String uploadedBy
        +PhotoKind kind
        +int order
        +DateTime takenAt
    }

    class AiDraft {
        +String modelName
        +List~AiField~ fields
        +bool recognitionFailed
        +String? errorMessage
        +DateTime createdAt
        +field(String name) AiField?
        +unconfirmedCount() int
        +allConfirmed() bool
    }

    class AiField {
        +String name
        +String suggestedValue
        +String? finalValue
        +double confidence
        +bool confirmed
        +double unsureThreshold$
        +isUnsure() bool
        +confirm() void
        +edit(String value) void
        +value() String
    }

    class PhotoRequest {
        +String id
        +String itemId
        +String buyerId
        +String? note
        +PhotoRequestStatus status
        +DateTime createdAt
        +DateTime? fulfilledAt
        +fulfill(List~Photo~ photos) void
        +cancel() void
    }

    class ItemStatus {
        <<enumeration>>
        draft
        available
        accepted
        advancePending
        sold
        checked
        completed
        expired
        hidden
        removed
    }

    class ItemCategory {
        <<enumeration>>
        bed
        mattress
        desk
        chair
        sofa
        table
        dresser
        shelving
        lighting
        airConditioner
        fan
        appliance
        kitchenware
        decor
        other
    }

    class ItemCondition {
        <<enumeration>>
        likeNew
        good
        fair
    }

    class PhotoKind {
        <<enumeration>>
        listing
        requested
        moveIn
    }

    class PhotoRequestStatus {
        <<enumeration>>
        open
        fulfilled
        cancelled
    }

    Item "1" *-- "1..5" Photo : photos
    Item "1" *-- "0..1" AiDraft : aiDraft
    AiDraft "1" *-- "3..*" AiField : fields
    Item "1" --> "0..*" PhotoRequest : receives
    PhotoRequest "1" o-- "0..5" Photo : answered with
    Item --> ItemStatus
    Item --> ItemCategory
    Item --> ItemCondition
    Photo --> PhotoKind
    PhotoRequest --> PhotoRequestStatus
```

**Notes**
- Implements FR-6, FR-8 to FR-12, FR-14, FR-25, FR-31, and FR-41 (US-2, US-3, US-4).
- `Item.canPublish()` requires at least one photo, a title, a category, a condition, a set price (or `isFree`), and `aiDraft.allConfirmed()`. Publish stays disabled until then ("Confirm 2 fields to publish") (FR-9, FR-10).
- `AiField.isUnsure()` returns `confidence < unsureThreshold` and drives the "Not sure" badge. The vision model never fills `priceCents` (FR-10).
- Only `sellerId` can edit or remove an item, even when roommates share the unit (FR-6).
- `expiresAt` is copied from the seller's `Handoff.moveDate` and is the "move-out date" Browse sorts by (FR-17, FR-25). `publishedAt` is the "date listed". `isLocked()` is true from `sold` onward, so price and details can no longer be edited (FR-11).
- `matchesKeyword()` checks the keyword against `title`, the `category` label, and `description` (FR-41).
- `reopen()` returns an `accepted`, `advancePending`, or `sold` item to `available` and clears `acceptedRequestId` and `dealId` (FR-20, FR-42).
- A reported item goes to `hidden` until it is reviewed (FR-31).

---

## 4. Requests, deals, and advances

A **Request** is a buyer's "Buy" or "Offer a price". When the seller accepts one and sets the advance, a **Deal** is created to track that buyer and seller through the 24-hour confirmation window, the advance, the move-in check, and completion. The other open requests move to `queued` (next in line).

```mermaid
classDiagram
    class Request {
        +String id
        +String itemId
        +String sellerId
        +String buyerId
        +String buyerHandoffId
        +String buyerUnitId
        +bool isSameUnit
        +RequestType type
        +String? message
        +RequestStatus status
        +List~Offer~ offers
        +int? queuePosition
        +DateTime createdAt
        +DateTime updatedAt
        +DateTime? acceptedAt
        +DateTime? confirmBy
        +DateTime? closedAt
        +Duration confirmWindow$
        +currentAmountCents() int
        +latestOffer() Offer
        +reoffer(int amountCents, String? message) void
        +counter(int amountCents, String? message) void
        +acceptCounter() void
        +declineCounter() void
        +accept(DateTime now) void
        +confirm() void
        +pass() void
        +timeOut() void
        +cancel() void
        +queue(int position) void
        +requeue() void
        +withdraw() void
        +close() void
        +isConfirmWindowOpen(DateTime now) bool
        +isActive() bool
    }

    class Offer {
        +String id
        +OfferParty from
        +int amountCents
        +String? message
        +DateTime createdAt
    }

    class Deal {
        +String id
        +String itemId
        +String requestId
        +String sellerId
        +String buyerId
        +String sellerHandoffId
        +String buyerHandoffId
        +bool isSameUnit
        +int agreedPriceCents
        +Advance advance
        +DealStatus status
        +DateTime createdAt
        +DateTime confirmBy
        +DateTime? confirmedAt
        +DateTime? soldAt
        +DateTime? checkedAt
        +DateTime? completedAt
        +DateTime? endedAt
        +balanceCents() int
        +confirmByBuyer(DateTime now) void
        +markSold(DateTime now) void
        +markChecked() void
        +complete(DateTime now) void
        +pass(DateTime now) void
        +timeOut(DateTime now) void
        +canCancel() bool
        +cancel(String userId, String? reason, DateTime now) Cancellation
        +otherParty(String userId) String
    }

    class Advance {
        +int requestedCents
        +int? sentCents
        +PaymentMethod? method
        +AdvanceStatus status
        +int attempts
        +int? changeRequestedCents
        +String? changeRequestNote
        +DateTime? sentAt
        +DateTime? confirmedAt
        +DateTime? notReceivedAt
        +isZero() bool
        +requestChange(int amountCents, String? note) void
        +update(int amountCents, int maxCents) void
        +markSent(int amountCents, PaymentMethod method, DateTime now) void
        +confirmReceived(DateTime now) void
        +markNotReceived(DateTime now) void
        +amountCents() int
    }

    class Cancellation {
        +String id
        +String dealId
        +String cancelledBy
        +OfferParty cancelledByRole
        +CancellationStage stage
        +String? reason
        +bool itemReopened
        +DateTime createdAt
    }

    class RequestType {
        <<enumeration>>
        buy
        offer
    }

    class RequestStatus {
        <<enumeration>>
        open
        countered
        accepted
        confirmed
        queued
        passed
        timedOut
        cancelled
        withdrawn
        closed
    }

    class OfferParty {
        <<enumeration>>
        buyer
        seller
    }

    class DealStatus {
        <<enumeration>>
        awaitingConfirmation
        advancePending
        sold
        checked
        completed
        passed
        timedOut
        cancelled
    }

    class AdvanceStatus {
        <<enumeration>>
        notSent
        notNeeded
        sent
        received
        notReceived
    }

    class CancellationStage {
        <<enumeration>>
        beforeConfirmation
        advancePending
        afterSold
        afterMoveInCheck
    }

    Request "1" *-- "1..*" Offer : offers
    Request "1" --> "0..1" Deal : becomes
    Deal "1" *-- "1" Advance : advance
    Deal "1" --> "0..1" Cancellation : records
    Request --> RequestType
    Request --> RequestStatus
    Offer --> OfferParty
    Cancellation --> OfferParty
    Deal --> DealStatus
    Advance --> AdvanceStatus
    Cancellation --> CancellationStage
```

**Notes**
- Implements FR-15 to FR-22 and FR-42 (US-5, US-6), with the plain-language rule NFR-7.
- `Request.offers` is the full price history. The first `Offer` comes from the buyer (the listed price for `buy`), and counters alternate between parties. `currentAmountCents()` is the latest offer (FR-15, FR-16).
- **Accept (FR-18, FR-21).** The seller sets `Advance.requestedCents` when accepting. Any amount from $0 to `agreedPriceCents` is valid. The item is hidden from everyone else and the other active requests become `queued`; the seller sees who is next in line through `queuePosition` (FR-19).
- **Changing the advance (FR-21).** The buyer can call `Advance.requestChange()` to ask for a different amount. The seller answers with `Advance.update()`, which clears the change request. The advance can only change while the Deal is `awaitingConfirmation`.
- **Confirmation window (FR-20).** `confirmWindow` is 24 hours and `Deal.confirmBy` is the earlier of `acceptedAt + confirmWindow` and the seller's move-out time (`Item.expiresAt`). If the window ends at move-out, the Item expires (FR-25) instead of reopening. Within it the buyer pays the advance outside the app and calls `Advance.markSent()` with the amount and the `PaymentMethod` used (Section 5), which moves the Deal to `advancePending`. If the advance is $0, `Deal.confirmByBuyer()` sets the advance to `notNeeded` and marks the Deal and Item `sold` at once.
- **Pass or time out (FR-20).** `Deal.pass()` or `Deal.timeOut()` ends the Deal, and the Item **reopens to everyone at the address** (`available`). All `queued` requests go back to `open` through `Request.requeue()` and are notified. The seller then picks again. Nothing is accepted automatically.
- **Advance received (FR-21).** `Advance.confirmReceived()` leads to `Deal.markSold()` and `Item.markSold()`. `markNotReceived()` increments `attempts` and returns the advance to `notSent` so the buyer can check and resend.
- **Cancel (FR-42).** Either party can call `Deal.cancel()` while `canCancel()` is true, which is any status before `completed`. A `Cancellation` is recorded, the Item reopens unless it has expired, and the other person and the queued requests are notified. The app does not track or refund money already paid (FR-22).
- `PaymentMethod` only records how the buyer paid. It never opens Venmo or Zelle.

---

## 5. Move-in check, balance payment, and history

```mermaid
classDiagram
    class MoveInCheck {
        +String id
        +String buyerId
        +String buyerHandoffId
        +List~MoveInEntry~ entries
        +MoveInStatus status
        +DateTime? startedAt
        +DateTime? confirmedAt
        +entryFor(String dealId) MoveInEntry
        +updateEntry(MoveInEntry entry) void
        +isReadyToConfirm() bool
        +confirm(DateTime now) void
        +missingEntries() List~MoveInEntry~
        +mismatchedEntries() List~MoveInEntry~
        +balancesBySeller() List~SellerBalance~
        +totalDueCents() int
    }

    class MoveInEntry {
        +String dealId
        +String itemId
        +String sellerId
        +bool present
        +bool matchesPhotos
        +List~Photo~ buyerPhotos
        +String? note
        +int originalBalanceCents
        +isMissing() bool
        +isMismatch() bool
        +adjustedBalanceCents() int
    }

    class SellerBalance {
        <<value>>
        +String sellerId
        +String sellerName
        +String unitLabel
        +List~String~ dealIds
        +int amountCents
        +nothingToPay() bool
    }

    class BalancePayment {
        +String id
        +String buyerId
        +String sellerId
        +List~String~ dealIds
        +int amountCents
        +PaymentMethod? method
        +PaymentStatus status
        +DateTime? buyerMarkedPaidAt
        +DateTime? sellerConfirmedAt
        +markPaid(PaymentMethod method, DateTime now) void
        +confirmReceived(DateTime now) void
    }

    class PastHandoff {
        <<value>>
        +Handoff handoff
        +String addressLabel
        +String unitLabel
        +List~HistoryEntry~ entries
    }

    class HistoryEntry {
        <<value>>
        +String handoffId
        +String itemId
        +String itemTitle
        +String? dealId
        +HistoryOutcome outcome
        +HistoryEnding ending
        +int amountCents
        +DateTime date
    }

    class MoveInStatus {
        <<enumeration>>
        notStarted
        inProgress
        confirmed
    }

    class PaymentMethod {
        <<enumeration>>
        venmo
        zelle
        cash
    }

    class PaymentStatus {
        <<enumeration>>
        due
        markedPaid
        confirmed
        nothingToPay
    }

    class HistoryOutcome {
        <<enumeration>>
        bought
        sold
        expired
    }

    class HistoryEnding {
        <<enumeration>>
        completed
        cancelled
        expiredUnsold
    }

    MoveInCheck "1" *-- "1..*" MoveInEntry : entries
    MoveInCheck ..> SellerBalance : produces
    MoveInEntry "1" o-- "0..5" Photo : buyerPhotos
    MoveInEntry "0..*" --> "1" Deal : checks
    BalancePayment "1" --> "1" SellerBalance : created from
    BalancePayment "0..*" --> "1..*" Deal : settles
    PastHandoff "1" *-- "0..*" HistoryEntry : entries
    PastHandoff --> Handoff
    MoveInCheck --> MoveInStatus
    BalancePayment --> PaymentMethod
    BalancePayment --> PaymentStatus
    HistoryEntry --> HistoryOutcome
    HistoryEntry --> HistoryEnding
```

**Notes**
- Implements FR-23, FR-26, FR-28, and FR-39 (US-1, US-7).
- A buyer gets one `MoveInCheck` per incoming handoff, with one `MoveInEntry` for each sold Deal. My items groups these by seller and unit with the advance paid and balance due (FR-23).
- **Missing items (FR-26).** `MoveInEntry.isMissing()` is true when `present` is false. `adjustedBalanceCents()` returns 0 only for missing items, and the seller is notified. `balancesBySeller()` groups the adjusted balances by seller (for example, Maya: $55 becomes $30 when the desk is missing).
- **Mismatched items (FR-26).** `isMismatch()` is true when the item is present but `matchesPhotos` is false. The seller is notified, but `adjustedBalanceCents()` stays equal to `originalBalanceCents`. Any price change is agreed outside the app.
- **Closing (FR-28).** The buyer pays outside the app and calls `BalancePayment.markPaid()` with the `PaymentMethod` used. This only records the method. The seller then calls `confirmReceived()`, which completes every Deal in `dealIds`, and their Items become `completed`.
- **History (FR-39).** `PastHandoff` groups a user's finished handoffs. Each `HistoryEntry` is one item bought, sold, or expired, with its amount, date, and how it ended. It is a read model built from Deals and Items, not stored separately.

---

## 6. Chat

Each item has a separate temporary chat for each buyer. Buyers can open it from the item page before or after sending a request. Phone numbers and emails stay hidden until a user taps "Share my number."

```mermaid
classDiagram
    class Chat {
        +String id
        +String itemId
        +String sellerId
        +String buyerId
        +String itemTitle
        +String? itemPhotoUrl
        +String sellerName
        +String buyerName
        +String? requestId
        +Map~String, SharedContact~ sharedContacts
        +String? lastMessagePreview
        +DateTime? lastMessageAt
        +String? lastSenderId
        +Map~String, DateTime~ readAt
        +DateTime deleteAt
        +DateTime createdAt
        +int minDeleteDays$
        +int maxDeleteDays$
        +idFor(String itemId, String buyerId) String$
        +computeDeleteAt(DateTime sellerMoveOut, DateTime buyerMoveIn) DateTime$
        +shareMyNumber(String userId, String? phone, String email, DateTime now) void
        +hasShared(String userId) bool
        +isParticipant(String userId) bool
        +otherId(String userId) String
        +isUnreadFor(String userId) bool
        +recordMessage(Message message) void
        +markRead(String userId, DateTime now) void
        +isExpired(DateTime now) bool
    }

    class SharedContact {
        +String? phone
        +String email
        +DateTime sharedAt
    }

    class Message {
        +String id
        +String chatId
        +String senderId
        +String text
        +MessageKind kind
        +DateTime sentAt
        +int maxLength$
        +preview String
    }

    class MessageKind {
        <<enumeration>>
        text
        contactShared
    }

    Chat "1" *-- "0..*" Message : messages
    Chat "1" *-- "0..*" SharedContact : sharedContacts
    Message --> MessageKind
```

**Notes**
- Implements FR-36 (US-8) and the privacy rule NFR-3.
- One `Chat` exists per item and buyer, so its id is `{itemId}_{buyerId}`. `ChatService.startAsBuyer()` (item page) and `startAsSeller()` (a request) find or create it (Section 9). Security rules let the buyer start one about an item listed at their address or held for them, and the seller only with someone who requested the item.
- Item title, photo, and both names are copied into the chat when it starts, so the chat list still works after the item is sold to someone else and hidden (FR-18).
- `Chat.shareMyNumber()` copies the user's phone (if they added one) and email into `sharedContacts`, which only the two people in the chat can read. It can't be changed afterwards, and the email must be the one the user signed in with.
- Read markers are kept per person on the chat (`readAt`) rather than on each message, so opening a chat is one write.
- `Chat.computeDeleteAt()` returns `minDeleteDays` (10) after the later of the seller's move-out and the buyer's move-in. `deleteAt` is shown at the top of the chat. The `refreshChatDeleteDates` Cloud Function recalculates it when either move date changes, and `deleteExpiredChats` runs hourly and deletes chats past it with their messages, well inside the 15-day limit (`maxDeleteDays`).

---

## 7. Safety, notifications, and ads

```mermaid
classDiagram
    class Report {
        +String id
        +String reporterId
        +String itemId
        +String sellerId
        +String addressId
        +String itemTitle
        +ReportReason reason
        +String? details
        +ReportStatus status
        +String? reviewerNote
        +DateTime createdAt
        +DateTime? reviewedAt
        +int maxDetailsLength$
        +idFor(String itemId, String reporterId) String$
        +resolve(ReportStatus outcome, String? note, DateTime now) void
    }

    class Notification {
        +String id
        +String userId
        +NotificationType type
        +String refType
        +String refId
        +String title
        +String body
        +String? actionLabel
        +bool read
        +bool pushed
        +DateTime createdAt
        +markRead() void
    }

    class AdPlacement {
        <<value>>
        +AdScreen screen
        +String adUnitId
        +String position
    }

    class ReportReason {
        <<enumeration>>
        doesNotMatchPhotos
        unsafeOrProhibited
        spamOrDuplicate
        other
    }

    class ReportStatus {
        <<enumeration>>
        pending
        dismissed
        actionTaken
    }

    class NotificationType {
        <<enumeration>>
        newRequest
        newOffer
        counterReceived
        counterAnswered
        requestAccepted
        advanceChangeRequested
        advanceUpdated
        confirmWindowEnding
        confirmWindowEnded
        buyerConfirmed
        buyerPassed
        itemReopened
        advanceSent
        advanceReceived
        advanceNotReceived
        morePhotosRequested
        photosAdded
        newMessage
        itemSoldToOther
        expiryReminder
        itemsExpired
        moveInSoon
        itemMissing
        itemMismatch
        balanceMarkedPaid
        balanceConfirmed
        dealCancelled
    }

    class AdScreen {
        <<enumeration>>
        browse
        myItemsBuying
        myItemsSelling
    }

    Report --> ReportReason
    Report --> ReportStatus
    Notification --> NotificationType
    AdPlacement --> AdScreen
```

**Notes**
- Implements FR-30, FR-31, and FR-35, and follows the alert settings from FR-4 and FR-38.
- Reports target listings only (FR-31). One report per person per listing, so its id is `{itemId}_{reporterId}`. Filing it and hiding the Item happen in one transaction, and only the reporter can read it, so the seller never learns who reported.
- Reviews happen in the Firebase console: setting `status` to `dismissed` or `actionTaken` is `Report.resolve()`. The `applyReportReview` Cloud Function then lists the Item again (unless another report on it is pending, or it has expired) or removes it, and stamps `reviewedAt`.
- Every `Notification` carries an `actionLabel` so each alert has an action (FR-30). A push is sent only if `NotificationPreferences.isEnabled(type)` is true.
- `itemReopened` goes to the queued requesters when the buyer passes, the window ends, or a deal is cancelled (FR-20, FR-42). `dealCancelled` goes to the other party.
- `AdScreen` lists the only screens allowed to show ads (Browse and My items, FR-35). Sign-in, listing, advance, chat, move-in check, and payment screens are excluded because they are not in the enum.

---

## 8. Repositories

Repositories are the only classes that touch storage. Services depend on these interfaces, so the backend can be swapped and services can be unit-tested with Mockito mocks (NFR-15). `Stream` methods let both phones see requests, counters, advances, and messages within seconds (NFR-1).

```mermaid
classDiagram
    class Repository~T~ {
        <<interface>>
        +getById(String id) Future~T?~
        +watchById(String id) Stream~T?~
        +create(T entity) Future~String~
        +update(T entity) Future~void~
        +delete(String id) Future~void~
    }

    class UserRepository {
        <<interface>>
        +getByEmail(String email) Future~User?~
    }

    class AddressRepository {
        <<interface>>
        +findByKey(String normalizedKey) Future~Address?~
        +getOrCreate(Address address) Future~(Address, bool created)~
        +addMember(String addressId, String userId) Future~void~
    }

    class UnitRepository {
        <<interface>>
        +find(String addressId, String normalizedUnit) Future~Unit?~
        +listForAddress(String addressId) Future~List~Unit~~
        +getOrCreate(Unit unit) Future~(Unit, bool created)~
        +availableItemCounts(String addressId) Future~Map~String,int~~
    }

    class HandoffRepository {
        <<interface>>
        +listForUser(String userId) Stream~List~Handoff~~
        +listForAddress(String addressId) Future~List~Handoff~~
        +findActive(String userId, String unitId, HandoffRole role) Future~Handoff?~
        +findMovingOutBefore(DateTime date) Future~List~Handoff~~
    }

    class ItemRepository {
        <<interface>>
        +watchAvailable(String addressId, String? unitId) Stream~List~Item~~
        +watchForSeller(String sellerId) Stream~List~Item~~
        +findExpiringBefore(DateTime date) Future~List~Item~~
    }

    class RequestRepository {
        <<interface>>
        +watchForItem(String itemId) Stream~List~Request~~
        +watchForBuyer(String buyerId) Stream~List~Request~~
        +findActiveForItem(String itemId) Future~List~Request~~
        +findQueuedForItem(String itemId) Future~List~Request~~
    }

    class PhotoRequestRepository {
        <<interface>>
        +watchForItem(String itemId) Stream~List~PhotoRequest~~
    }

    class DealRepository {
        <<interface>>
        +watchForBuyer(String buyerId) Stream~List~Deal~~
        +watchForSeller(String sellerId) Stream~List~Deal~~
        +findConfirmWindowExpired(DateTime now) Future~List~Deal~~
        +runTransaction(String dealId, Function update) Future~void~
    }

    class MoveInCheckRepository {
        <<interface>>
        +getForHandoff(String buyerHandoffId) Future~MoveInCheck?~
    }

    class BalancePaymentRepository {
        <<interface>>
        +watchForBuyer(String buyerId) Stream~List~BalancePayment~~
        +watchForSeller(String sellerId) Stream~List~BalancePayment~~
    }

    class ChatRepository {
        <<interface>>
        +createIfMissing(Chat chat) Future~Chat~
        +watchForBuyer(String buyerId) Stream~List~Chat~~
        +watchForSeller(String sellerId) Stream~List~Chat~~
        +watchForItem(String itemId, String sellerId) Stream~List~Chat~~
        +watchMessages(String chatId) Stream~List~Message~~
        +addMessage(Chat chat, Message message) Future~void~
        +shareContact(Chat chat, String userId, Message notice) Future~void~
        +saveReadAt(Chat chat, String userId) Future~void~
    }

    class HistoryRepository {
        <<interface>>
        +listPastHandoffs(String userId) Future~List~PastHandoff~~
    }

    class ReportRepository {
        <<interface>>
        +submit(Report report) Future~void~
    }

    class NotificationRepository {
        <<interface>>
        +watchForUser(String userId) Stream~List~Notification~~
        +markAllRead(String userId) Future~void~
    }

    class PlacesGateway {
        <<interface>>
        +autocomplete(String query, String sessionToken) Future~List~AddressPrediction~~
        +details(String placeId, String sessionToken) Future~AddressSuggestion~
    }

    class PhotoStorage {
        <<interface>>
        +upload(String localPath, String folder) Future~Photo~
        +delete(String storagePath) Future~void~
    }

    UserRepository ..|> Repository
    AddressRepository ..|> Repository
    UnitRepository ..|> Repository
    HandoffRepository ..|> Repository
    ItemRepository ..|> Repository
    RequestRepository ..|> Repository
    PhotoRequestRepository ..|> Repository
    DealRepository ..|> Repository
    MoveInCheckRepository ..|> Repository
    BalancePaymentRepository ..|> Repository
    ChatRepository ..|> Repository
    ReportRepository ..|> Repository
    NotificationRepository ..|> Repository
```

**Notes**
- `ChatRepository` stores chats and their messages (FR-36). `HistoryRepository` is read-only: it builds `PastHandoff` and `HistoryEntry` values from closed Handoffs, Deals, and expired Items, so it does not implement `Repository<T>` (FR-39).
- `DealRepository.findConfirmWindowExpired()` finds Deals still `awaitingConfirmation` after `confirmBy` (FR-20).

---

## 9. Services

Services hold the workflow logic. Each one depends only on the repositories and helper services it needs. `SchedulerService` runs on the backend on a timer, not on the phone.

```mermaid
classDiagram
    class AuthService {
        -UserRepository users
        +sendSignInLink(String email) Future~void~
        +completeWithLink(String link) Future~User~
        +completeWithCode(String email, String code) Future~User~
        +currentUser() User?
        +authChanges() Stream~User?~
        +signOut() Future~void~
        +deleteAccount(String userId) Future~void~
        +Duration linkLifetime$
    }

    class ProfileService {
        -UserRepository users
        -PhotoStorage storage
        -NotificationService notifier
        +completeProfile(String userId, String name, String? localPhotoPath, String? phone, bool pushEnabled) Future~User~
        +updateProfile(String userId, String name, String? localPhotoPath, String? phone) Future~void~
        +updateAlertSettings(String userId, NotificationPreferences prefs) Future~void~
        +saveBrowseSort(String userId, BrowseSort sort) Future~void~
        +saveRequestSort(String userId, RequestSort sort) Future~void~
    }

    class AddressService {
        -PlacesGateway places
        -AddressRepository addresses
        -UnitRepository units
        -HandoffRepository handoffs
        +autocomplete(String query) Future~List~AddressPrediction~~
        +resolve(AddressPrediction prediction) Future~AddressSuggestion~
        +join(String userId, AddressSuggestion address, String rawUnit, HandoffRole role, DateTime moveDate) Future~JoinResult~
        +unitsAtAddress(String addressId, String ownUnitId) Future~List~UnitSummary~~
        +watchHandoffs(String userId) Stream~List~Handoff~~
        +leave(String handoffId) Future~void~
    }

    class MapsService {
        -AddressService addressService
        +double campusLatitude$
        +double campusLongitude$
        +distanceToCampusMiles(Address address) double
        +itemsPerUnit(String addressId, String userId) Future~List~UnitSummary~~
        +openDirections(Address address) Future~void~
    }

    class ListingService {
        -ItemRepository items
        -PhotoRequestRepository photoRequests
        -PhotoStorage storage
        -VisionService vision
        -NotificationService notifier
        +createDraft(String sellerHandoffId, List~String~ localPhotoPaths) Future~Item~
        +runRecognition(String itemId) Future~AiDraft~
        +confirmField(String itemId, String field, String value) Future~void~
        +publish(String itemId) Future~Item~
        +updatePrice(String itemId, int priceCents) Future~void~
        +updateDetails(String itemId, Item changes) Future~void~
        +removeItem(String itemId) Future~void~
        +requestMorePhotos(String itemId, String buyerId, String? note) Future~PhotoRequest~
        +fulfillPhotoRequest(String photoRequestId, List~String~ localPhotoPaths) Future~void~
    }

    class VisionService {
        <<interface>>
        +recognizeItem(List~Photo~ photos) Future~AiDraft~
    }

    class BrowseService {
        -ItemRepository items
        -VisibilityPolicy visibility
        +watchItems(String userId, BrowseQuery query) Stream~List~Item~~
        +getItem(String userId, String itemId) Future~Item~
        +defaultQuery(User user, String addressId) BrowseQuery
    }

    class BrowseQuery {
        <<value>>
        +String addressId
        +String? unitId
        +ItemCategory? category
        +String? keyword
        +BrowseSort sort
    }

    class BrowseSort {
        <<value>>
        +BrowseSortField field
        +SortOrder order
    }

    class BrowseSortField {
        <<enumeration>>
        price
        dateListed
        moveOutDate
        unit
    }

    class SortOrder {
        <<enumeration>>
        ascending
        descending
    }

    class RequestService {
        -RequestRepository requests
        -ItemRepository items
        -DealRepository deals
        -NotificationService notifier
        +sendRequest(String itemId, String buyerHandoffId, RequestType type, int amountCents, String? message) Future~Request~
        +withdraw(String requestId) Future~void~
        +counter(String requestId, int amountCents, String? message) Future~void~
        +respondToCounter(String requestId, bool accept) Future~void~
        +accept(String requestId, int advanceCents) Future~Deal~
        +nextInLine(String itemId) Future~Request?~
        +reopenItem(String itemId) Future~void~
        +watchRequests(String itemId, RequestSort sort) Stream~List~Request~~
    }

    class RequestSort {
        <<value>>
        +RequestSortField field
        +SortOrder order
    }

    class RequestSortField {
        <<enumeration>>
        amount
        newest
        unit
    }

    class DealService {
        -DealRepository deals
        -ItemRepository items
        -RequestService requestService
        -NotificationService notifier
        +requestAdvanceChange(String dealId, int amountCents, String? note) Future~void~
        +updateAdvance(String dealId, int amountCents) Future~void~
        +markAdvanceSent(String dealId, int amountCents, PaymentMethod method) Future~void~
        +confirmZeroAdvance(String dealId) Future~void~
        +confirmAdvance(String dealId) Future~void~
        +markAdvanceNotReceived(String dealId) Future~void~
        +pass(String dealId) Future~void~
        +cancel(String dealId, String userId, String? reason) Future~void~
        +watchBuying(String userId) Stream~List~Deal~~
        +watchSelling(String userId) Stream~List~Deal~~
    }

    class MoveInService {
        -MoveInCheckRepository checks
        -DealRepository deals
        -NotificationService notifier
        +start(String buyerHandoffId) Future~MoveInCheck~
        +updateEntry(String checkId, MoveInEntry entry) Future~void~
        +confirm(String checkId) Future~List~SellerBalance~~
    }

    class PaymentService {
        -BalancePaymentRepository payments
        -DealRepository deals
        -NotificationService notifier
        +createPayments(String buyerId, List~SellerBalance~ balances) Future~List~BalancePayment~~
        +markPaid(String paymentId, PaymentMethod method) Future~void~
        +confirmReceived(String paymentId) Future~void~
    }

    class ChatService {
        -ChatRepository chats
        -HandoffRepository handoffs
        -NotificationService notifier
        +startAsBuyer(Item item, String buyerId, String buyerName, String sellerName) Future~String~
        +startAsSeller(Request request, DateTime sellerMoveOut, String sellerId, String sellerName) Future~String~
        +watchChat(String chatId) Stream~Chat?~
        +watchMessages(String chatId) Stream~List~Message~~
        +watchMine(String userId) Stream~List~Chat~~
        +watchForItem(String itemId, String sellerId) Stream~List~Chat~~
        +send(Chat chat, String senderId, String text) Future~void~
        +shareMyNumber(Chat chat, User user) Future~void~
        +markRead(Chat chat, String userId) Future~void~
    }

    class HistoryService {
        -HistoryRepository history
        +listPastHandoffs(String userId) Future~List~PastHandoff~~
    }

    class NotificationService {
        -NotificationRepository notifications
        -UserRepository users
        +notify(String userId, NotificationType type, String refType, String refId) Future~void~
        +notifyMany(List~String~ userIds, NotificationType type, String refType, String refId) Future~void~
        +watch(String userId) Stream~List~Notification~~
        +markRead(String notificationId) Future~void~
        +registerDevice(String userId, String token) Future~void~
    }

    class ReportService {
        -ReportRepository reports
        +reportListing(Item item, String reporterId, ReportReason reason, String? details) Future~Report~
    }

    class SchedulerService {
        -ItemRepository items
        -DealRepository deals
        -HandoffRepository handoffs
        -DealService dealService
        -ChatService chatService
        -NotificationService notifier
        +sendExpiryReminders(DateTime now) Future~void~
        +expireListings(DateTime now) Future~void~
        +timeOutConfirmations(DateTime now) Future~void~
        +sendConfirmWindowWarnings(DateTime now) Future~void~
        +sendMoveInReminders(DateTime now) Future~void~
        +deleteExpiredChats(DateTime now) Future~void~
    }

    class VisibilityPolicy {
        -HandoffRepository handoffs
        +isAtAddress(String userId, String addressId) Future~bool~
        +canSeeItem(String userId, Item item) Future~bool~
        +canSeeUnitNumber(String userId, String addressId) Future~bool~
        +canSeeContact(String viewerId, String ownerId, Chat chat) bool
        +canSeeOffer(String viewerId, Request request) bool
    }

    class AdService {
        +bannerFor(AdScreen screen) AdPlacement
        +isAllowed(String screenName) bool
    }

    class TimeFormatter {
        +String bostonZone$
        +formatDual(DateTime utc, String localZone) String
        +formatCountdown(DateTime deadline, DateTime now) String
        +toBoston(DateTime utc) DateTime
    }

    ListingService ..> VisionService
    BrowseService ..> VisibilityPolicy
    BrowseService ..> BrowseQuery
    BrowseQuery --> BrowseSort
    BrowseSort --> BrowseSortField
    BrowseSort --> SortOrder
    RequestService ..> RequestSort
    RequestSort --> RequestSortField
    RequestSort --> SortOrder
    ProfileService ..> BrowseSort
    ProfileService ..> RequestSort
    MapsService ..> AddressService
    DealService ..> RequestService : reopens items through
    SchedulerService ..> DealService
    SchedulerService ..> ChatService
    MoveInService ..> PaymentService : hands balances to
    ChatService ..> VisibilityPolicy
    ProfileService ..> NotificationService
    ListingService ..> NotificationService
    RequestService ..> NotificationService
    DealService ..> NotificationService
    MoveInService ..> NotificationService
    PaymentService ..> NotificationService
    ChatService ..> NotificationService
    SchedulerService ..> NotificationService
    NotificationService ..> TimeFormatter
```

**Notes**
- `AuthService`: FR-1, FR-2, sign-out and delete from FR-4 (US-1).
- `ProfileService`: FR-4, FR-38, and the remembered sort choice from FR-17.
- `AddressService`: FR-3, FR-5, FR-6 (US-2). `MapsService`: FR-40 (US-4). It shows the building, its distance to Northeastern's Boston campus, and the number of items in each unit, and opens directions in the phone's maps app.
- `ListingService`: FR-8 to FR-12 (US-3). `VisionService`: FR-9, NFR-2.
- `BrowseService`: FR-13, FR-14, FR-17, FR-41 (US-4). `BrowseQuery.keyword` is matched with `Item.matchesKeyword()`. `defaultQuery()` starts from `User.savedBrowseSort`.
- `RequestService`: FR-15 to FR-19 (US-5, US-6). `RequestSort` sorts the seller's request list by amount, newest, or unit, in either order (FR-17). `reopenItem()` is the single place that sets the Item back to `available`, returns queued requests to `open`, and sends `itemReopened`. It never accepts a request automatically (FR-20).
- `DealService`: FR-20, FR-21, FR-22, FR-23, FR-42 (US-5, US-6).
- `MoveInService` and `PaymentService`: FR-26, FR-28 (US-7). `HistoryService`: FR-39.
- `ChatService`: FR-36 (US-8). `NotificationService`: FR-30. `ReportService`: FR-31. `AdService`: FR-35. `SchedulerService`: FR-20, FR-25, FR-36. `TimeFormatter`: NFR-8. `VisibilityPolicy`: FR-13, FR-18, NFR-3.

**Key workflows across services**

| Step | Call | What changes |
| --- | --- | --- |
| Sign in | `AuthService.sendSignInLink()` → `completeWithLink()` or `completeWithCode()` | User verified (FR-1, FR-2) |
| Profile setup | `ProfileService.completeProfile()` | Name, optional photo and phone, push alerts on or off (FR-38) |
| Join an address | `AddressService.join()` | Finds or creates the Address and Unit, then creates the Handoff (FR-5) |
| List an item | `ListingService.createDraft()` → `runRecognition()` → `confirmField()` → `publish()` | Item goes from `draft` to `available` (FR-8 to FR-10) |
| Browse and search | `BrowseService.watchItems(userId, query)` | Items filtered by unit and keyword, sorted by the chosen field and order (FR-13, FR-17, FR-41) |
| Map | `MapsService.itemsPerUnit()`, `distanceToCampusMiles()`, `openDirections()` | Read only (FR-40) |
| Chat | `ChatService.startAsBuyer()` or `startAsSeller()` → `send()` → `shareMyNumber()` | Chat created per item and buyer; contact revealed only after sharing (FR-36) |
| Request | `RequestService.sendRequest()` | New Request (`open`), seller notified (FR-15) |
| Counter | `counter()` → `respondToCounter()` | Offer added; buyer notified (FR-16) |
| Accept | `RequestService.accept(requestId, advanceCents)` | Request `accepted`, others `queued`, Deal `awaitingConfirmation` with `confirmBy` 24 hours ahead or at the seller's move-out, whichever is first, Item `accepted` (FR-18, FR-21) |
| Change advance | `DealService.requestAdvanceChange()` → `updateAdvance()` | `Advance.requestedCents` changed by the seller (FR-21) |
| Confirm | `DealService.markAdvanceSent(dealId, amountCents, method)` or `confirmZeroAdvance()` | Deal and Item `advancePending`, or `sold` right away for a $0 advance (FR-20, FR-21) |
| Advance received | `DealService.confirmAdvance()` | Deal and Item `sold` (FR-21) |
| Pass or time out | `DealService.pass()` or `SchedulerService.timeOutConfirmations()` | Deal `passed` or `timedOut`; `RequestService.reopenItem()` reopens the Item to everyone and notifies the queue; the seller picks again (FR-20) |
| Cancel | `DealService.cancel()` | Deal `cancelled`, Cancellation recorded, Item reopened unless expired, other person and queue notified, no money tracked (FR-42) |
| Expiry | `SchedulerService.expireListings()` | Unsold Items `expired`, seller and requesters notified (FR-25) |
| Move-in | `MoveInService.confirm()` | Deals `checked`; balance recalculated for missing items; mismatches reported to the seller with no balance change (FR-26) |
| Pay | `PaymentService.markPaid(paymentId, method)` → `confirmReceived()` | Method recorded only; Deals and Items `completed` (FR-28) |
| History | `HistoryService.listPastHandoffs()` | Read only (FR-39) |
