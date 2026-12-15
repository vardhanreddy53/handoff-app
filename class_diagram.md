# Handoff: Class Diagram

This diagram follows the final SRS in [handoff_srs.md](handoff_srs.md) and the code in `lib/`. Only MVP requirements are modeled. Backlog features (FR-7 building aliases, FR-24 pickup scheduling, FR-27 move-in undo, FR-29 payment shortcuts, FR-30 alerts and push notifications, FR-32 user reports, FR-33 reliability record, FR-35 banner ads, FR-37 localization, FR-43 profile photo, NFR-11 offline access) are intentionally left out.

Repositories and gateways are shown as interfaces. Their Firebase, Google, and on-device implementations are listed in the Section 8 notes. Screens, controllers, and widgets are not shown.

## Conventions

- Money is stored as `int` cents (`priceCents`, `amountCents`) to avoid rounding errors.
- All `DateTime` values are stored in UTC. `TimeFormatter` shows them in Boston time and the user's local time (NFR-8).
- `?` marks a nullable field. `$` marks a static member.
- Entities hold their own state changes (for example, `Request.accept()`). Services coordinate between entities and repositories.
- The app never processes, holds, or refunds money (FR-22). `PaymentMethod` only records how the buyer paid outside the app.
- The payment the seller asks for on acceptance is always called the **advance**, never "token" (NFR-7).
- Work that must happen on time or that the app isn't allowed to do (expiring listings, timing out deals, deleting chats) runs in Cloud Functions, shown as `CloudFunctions` in Section 9.
- Relationship arrows: `*--` composition (the part cannot exist without the whole), `o--` aggregation, `-->` association, `..>` dependency, `..|>` implements.

## Contents

1. [Overview](#1-overview)
2. [Accounts, addresses, and handoffs](#2-accounts-addresses-and-handoffs)
3. [Listings](#3-listings)
4. [Requests, deals, and advances](#4-requests-deals-and-advances)
5. [Move-in check, balance payment, and history](#5-move-in-check-balance-payment-and-history)
6. [Chat](#6-chat)
7. [Safety and notifications](#7-safety-and-notifications)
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
        +BrowseSort? savedBrowseSort
        +RequestSort? savedRequestSort
        +DateTime createdAt
        +DateTime lastActiveAt
        +String firstName
        +isNortheasternEmail(String email) bool$
        +completeProfile(String name, String? photoUrl, String? phone) void
        +updateProfile(String name, String? photoUrl, String? phone) void
        +toPublicProfile() PublicProfile
    }

    class PublicProfile {
        <<value>>
        +String id
        +String name
        +String? photoUrl
        +bool verified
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
        +int maxLength$
        +normalize(String rawUnit) String$
        +idFor(String addressId, String normalizedUnit) String$
        +labelFor(String normalizedUnit) String$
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
        +bool isMovingOut
        +bool isActive
        +daysUntilMove(DateTime now) int
        +changeMoveDate(DateTime date) void
        +close(DateTime now) void
    }

    class AddressPrediction {
        <<value>>
        +String placeId
        +String mainText
        +String secondaryText
        +String fullText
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
        +int totalAvailableItems
        +int unitsWithItems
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

    User ..> PublicProfile : shown to others as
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
- Implements FR-1 to FR-6, FR-38, and part of FR-4, FR-17, and FR-40 (US-1, US-2).
- `Address.normalizedKey` is the unique key for a building, so existing addresses are reused (FR-5). `latitude` and `longitude` come from the autocomplete result and place the building on the map (FR-40).
- Autocomplete returns `AddressPrediction` rows; `AddressService.resolve()` then looks up the picked one as a full `AddressSuggestion` with its position. `PlacesGateway` (Google Places API) is in Section 8.
- `Address.id` is its `normalizedKey`, and `Unit.id` is `{addressId}_{normalizedUnit}`, so `getOrCreate()` never makes duplicates when roommates join at the same time (FR-5, FR-6). Joining also adds the user to `addresses/{id}/members`, which security rules use to show units and items only to people at the address (NFR-3).
- `Handoff.moveDate` is the exact move-out time in Boston for movers-out, which ends listings (FR-25) and caps the confirmation window (FR-20); for movers-in it is noon Boston on the move-in day. `addressLabel` and `unitLabel` are copied in so Home needs no extra reads.
- `Unit.normalize()` maps "Apt #2", "Unit 2", "#2", and "2" to `"2"`. `JoinResult.savedAsLabel()` returns "Saved as Unit 2" (FR-5).
- `User.completeProfile()` runs after the first sign-in: a display name and an optional phone number (FR-38). Profile photos (FR-43) are Backlog, so `photoUrl` stays empty.
- Push alerts (FR-30) are Backlog. The stored user document still has `notificationPrefs` and `deviceTokens` fields for them, but nothing in the MVP reads them, so they are not shown.
- `savedBrowseSort` and `savedRequestSort` remember the user's sort choice (FR-17). `ProfileService.saveBrowseSort()` and `saveRequestSort()` store them. `BrowseSort` and `RequestSort` are defined in Section 9.
- `phone` is private. It is only revealed when its owner taps "Share my number" in a chat (Section 6, FR-36, NFR-3).
- Other students only ever see a `PublicProfile`: name, photo, and the verified Northeastern badge. It is kept in its own `publicProfiles` collection, so `email` and `phone` never leave the user's own document (NFR-3).
- `Handoff` lets one user be moving out and moving in at the same time, all shown on Home (FR-3). A user has at most one active move-out and one active move-in. `AddressService.join()` refuses a second one, and `HandoffService.delete()` closes one so the user can add a different one (Section 9).
- `Handoff.close()` sets `status` to `closed`, so a deleted move is kept, not erased.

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
        +String unitLabel
        +String title
        +ItemCategory? category
        +String otherCategory
        +ItemCondition? condition
        +String description
        +int? priceCents
        +bool isFree
        +List~Photo~ photos
        +AiDraft? aiDraft
        +ItemStatus status
        +String? acceptedRequestId
        +String? acceptedBuyerId
        +String? dealId
        +DateTime expiresAt
        +DateTime createdAt
        +DateTime updatedAt
        +DateTime? publishedAt
        +int maxPhotos$
        +int maxTitleLength$
        +int maxDescriptionLength$
        +int maxOtherCategoryLength$
        +String? coverUrl
        +String priceLabel
        +String categoryLabel
        +publishBlocker() PublishBlocker?
        +canPublish() bool
        +publish(DateTime now) void
        +applyDraft(AiDraft draft) void
        +confirmField(String name) void
        +setTitle(String value) void
        +setCategory(ItemCategory value) void
        +setOtherCategory(String value) void
        +setDescription(String value) void
        +setCondition(ItemCondition value) void
        +updatePrice(int? cents) void
        +setFree(bool free) void
        +updateDetails(String title, ItemCategory category, ItemCondition condition, String description) void
        +addPhoto(Photo photo) void
        +removePhoto(String photoId) void
        +reorderPhotos(List~String~ photoIds) void
        +markAccepted(String requestId, String buyerId, String dealId, DateTime now) void
        +markAdvancePending(DateTime now) void
        +markSold(DateTime now) void
        +markChecked(DateTime now) void
        +markCompleted(DateTime now) void
        +reopen(DateTime now) void
        +expire(DateTime now) void
        +remove(DateTime now) void
        +isLocked() bool
        +isAvailable() bool
        +bool isEditable
        +bool hasPendingDeal
        +isExpired(DateTime now) bool
        +matchesKeyword(String keyword) bool
    }

    class LocalPhoto {
        <<value>>
        +String path
        +Uint8List bytes
        +String mimeType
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
        +String titleField$
        +String categoryField$
        +String descriptionField$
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
        +String sellerId
        +String buyerId
        +String? note
        +PhotoRequestStatus status
        +DateTime createdAt
        +DateTime? fulfilledAt
        +int maxNoteLength$
        +bool isOpen
        +fulfill(DateTime now) void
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

    class PublishBlocker {
        <<enumeration>>
        noPhotos
        unconfirmedFields
        noTitle
        noCategory
        noOtherCategory
        noCondition
        noPrice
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
    Item --> ItemStatus
    Item --> ItemCategory
    Item --> ItemCondition
    Item ..> PublishBlocker : publishBlocker()
    LocalPhoto ..> Photo : uploaded as
    Photo --> PhotoKind
    PhotoRequest --> PhotoRequestStatus
```

**Notes**
- Implements FR-6, FR-8 to FR-12, FR-14, FR-25, FR-31, and FR-41 (US-2, US-3, US-4).
- `Item.publishBlocker()` returns the first thing still missing: a photo, the AI fields to confirm, a title, a category, what the item is when the category is `other`, a condition, or a price (or `isFree`). `canPublish()` is true when there is none, and the Publish button says what's missing until then (FR-9, FR-10).
- **Other category (FR-9).** If no category fits, the seller picks `other` and types what the item is in `otherCategory` (up to `maxOtherCategoryLength`). `categoryLabel` shows that text, and search matches it (FR-41).
- The AI draft runs on the phone (Section 9). `applyDraft()` fills the title, category, and description from it, and `confirmField()` marks one as checked. `AiField.isUnsure()` returns `confidence < unsureThreshold` and drives the "Not sure" badge. The draft never fills `priceCents` (FR-10).
- New photos are a `LocalPhoto` (the bytes from the camera or gallery) until `PhotoStorage.upload()` turns them into a `Photo` (FR-8).
- **Photo requests.** A buyer's `PhotoRequest` shows on the seller's item page. Photos the seller adds after it are saved on the Item with kind `requested`, and the open requests are marked fulfilled.
- Only `sellerId` can edit or remove an item, even when roommates share the unit (FR-6).
- `expiresAt` is copied from the seller's `Handoff.moveDate` and is the "move-out date" Browse sorts by (FR-17, FR-25). `publishedAt` is the "date listed". `isLocked()` is true from `sold` onward, so price and details can no longer be edited (FR-11). `isEditable` is true for drafts and listed items the seller can still change or remove.
- `matchesKeyword()` checks the keyword against `title`, the `category` label, `otherCategory`, and `description` (FR-41).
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
        +String buyerName
        +String buyerUnitLabel
        +DateTime? buyerMoveDate
        +String itemTitle
        +String? itemPhotoUrl
        +bool isSameUnit
        +RequestType type
        +String? message
        +RequestStatus status
        +List~Offer~ offers
        +int? queuePosition
        +String? dealId
        +DateTime createdAt
        +DateTime updatedAt
        +DateTime? acceptedAt
        +DateTime? confirmBy
        +DateTime? closedAt
        +Duration confirmWindow$
        +int maxMessageLength$
        +currentAmountCents() int
        +latestOffer() Offer
        +reoffer(int amountCents, String? message, DateTime now) void
        +counter(int amountCents, String? message, DateTime now) void
        +acceptCounter(DateTime now) void
        +accept(String dealId, DateTime confirmBy, DateTime now) void
        +confirm(DateTime now) void
        +pass(DateTime now) void
        +timeOut(DateTime now) void
        +cancel(DateTime now) void
        +queue(int position, String dealId, DateTime now) void
        +requeue(DateTime now) void
        +withdraw(DateTime now) void
        +close(DateTime now) void
        +isConfirmWindowOpen(DateTime now) bool
        +isActive() bool
        +bool isPending
        +bool canWithdraw
    }

    class Offer {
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
        +bool windowEndsAtMoveOut
        +List~String~ queuedRequestIds
        +String itemTitle
        +String? itemPhotoUrl
        +String sellerName
        +String buyerName
        +String sellerUnitLabel
        +DateTime? confirmedAt
        +DateTime? soldAt
        +DateTime? checkedAt
        +DateTime? completedAt
        +DateTime? endedAt
        +DateTime? windowWarningSentAt
        +confirmDeadline(DateTime acceptedAt, DateTime sellerMoveOut) DateTime$
        +balanceCents() int
        +bool isAwaitingConfirmation
        +bool isLive
        +bool awaitingSellerCheck
        +bool needsResend
        +isWindowOpen(DateTime now) bool
        +isOverdue(DateTime now) bool
        +confirmByBuyer(DateTime now) void
        +markAdvanceSent(PaymentMethod method, DateTime now) void
        +resendAdvance(PaymentMethod method, DateTime now) void
        +confirmAdvance(DateTime now) void
        +advanceNotReceived(DateTime now) void
        +markSold(DateTime now) void
        +markChecked(DateTime now) void
        +complete(DateTime now) void
        +pass(DateTime now) void
        +timeOut(DateTime now) void
        +canCancel() bool
        +cancel(String userId, String? reason, bool itemReopened, DateTime now) Cancellation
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
        +amountCents() int
        +bool hasChangeRequest
        +requestChange(int amountCents, String? note) void
        +update(int amountCents, int maxCents) void
        +declineChange() void
        +markNotNeeded(DateTime now) void
        +markSent(PaymentMethod method, DateTime now) void
        +confirmReceived(DateTime now) void
        +markNotReceived(DateTime now) void
    }

    class Cancellation {
        +String id
        +String dealId
        +String itemId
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
- **Accept (FR-18, FR-21).** The seller sets `Advance.requestedCents` when accepting. Any amount from $0 to `agreedPriceCents` is valid. The item is hidden from everyone else and the other active requests become `queued`. Their ids are kept in `Deal.queuedRequestIds`, and the seller sees who is next in line through `queuePosition` (FR-19).
- **Copied details.** A Request copies the buyer's name, unit, and move date and the item's title and photo. A Deal copies both names, the seller's unit, and the item. So request lists and My items need no extra reads, and nobody can read another student's user document (NFR-3).
- **Changing the advance (FR-21).** The buyer can call `Advance.requestChange()` to ask for a different amount. The seller answers with `Advance.update()` or `declineChange()`, which both clear the change request. The advance can only change while the Deal is `awaitingConfirmation`.
- **Confirmation window (FR-20).** `confirmWindow` is 24 hours. `Deal.confirmDeadline()` sets `confirmBy` to the earlier of `acceptedAt + confirmWindow` and the seller's move-out time, and `windowEndsAtMoveOut` records which one it was. If the window ends at move-out, the Item expires (FR-25) instead of reopening. Within it the buyer pays the advance outside the app and calls `Deal.markAdvanceSent()` with the `PaymentMethod` used (Section 5), which moves the Deal to `advancePending`. If the advance is $0, `Deal.confirmByBuyer()` sets the advance to `notNeeded` and marks the Deal and Item `sold` at once.
- **Pass or time out (FR-20).** `Deal.pass()` or `Deal.timeOut()` ends the Deal, and the Item **reopens to everyone at the address** (`available`), or expires if the seller has moved out. In the same transaction every request in `queuedRequestIds` goes back to `open` (or `closed` if the Item expired). The seller then picks again. Nothing is accepted automatically. The `timeOutConfirmations` Cloud Function times out overdue deals, and `DealService.timeOutIfOverdue()` does the same as soon as either person opens one.
- **Advance received (FR-21).** `Deal.confirmAdvance()` marks the advance received and the Deal and Item `sold`. `Deal.advanceNotReceived()` increments `attempts` and sets `needsResend`, so the buyer can check and call `resendAdvance()`.
- **Cancel (FR-42).** Either party can call `Deal.cancel()` while `canCancel()` is true, which is any status before `completed`. A `Cancellation` is recorded, and the Item reopens unless it has expired. A deal cancelled after the move-in check comes off the buyer's balance through the `dropCancelledDealFromBalance` Cloud Function. The app does not track or refund money already paid (FR-22).
- `PaymentMethod` only records how the buyer paid. It never opens Venmo or Zelle.

---

## 5. Move-in check, balance payment, and history

```mermaid
classDiagram
    class MoveInCheck {
        +String id
        +String buyerId
        +String addressId
        +String buyerHandoffId
        +List~MoveInEntry~ entries
        +MoveInStatus status
        +DateTime? startedAt
        +DateTime? confirmedAt
        +List~String~ dealIds
        +bool isConfirmed
        +int answeredCount
        +entryFor(String dealId) MoveInEntry?
        +addDeals(Iterable~Deal~ deals) void
        +syncDeals(Iterable~Deal~ sold) void
        +start(DateTime now) void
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
        +String sellerName
        +String sellerUnitLabel
        +bool isSameUnit
        +String itemTitle
        +String? sellerPhotoUrl
        +bool? present
        +bool? matchesPhotos
        +List~Photo~ buyerPhotos
        +String? note
        +int originalBalanceCents
        +int maxPhotos$
        +int maxNoteLength$
        +forDeal(Deal deal) MoveInEntry$
        +bool isAnswered
        +isMissing() bool
        +isMismatch() bool
        +adjustedBalanceCents() int
    }

    class SellerBalance {
        <<value>>
        +String sellerId
        +String sellerName
        +String unitLabel
        +bool isSameUnit
        +List~String~ dealIds
        +int amountCents
        +int originalCents
        +nothingToPay() bool
    }

    class BalancePayment {
        +String id
        +String buyerId
        +String sellerId
        +String buyerHandoffId
        +String buyerName
        +String sellerName
        +String sellerUnitLabel
        +bool isSameUnit
        +List~BalanceLine~ lines
        +List~String~ dealIds
        +int amountCents
        +PaymentMethod? method
        +PaymentStatus status
        +DateTime createdAt
        +DateTime? buyerMarkedPaidAt
        +DateTime? sellerConfirmedAt
        +bool isSettled
        +idFor(String buyerHandoffId, String sellerId) String$
        +fromCheck(MoveInCheck check, SellerBalance balance, String buyerName, DateTime now) BalancePayment$
        +markPaid(PaymentMethod method, DateTime now) void
        +confirmReceived(DateTime now) void
    }

    class BalanceLine {
        <<value>>
        +String dealId
        +String itemId
        +String itemTitle
        +int originalCents
        +int amountCents
        +bool missing
        +bool mismatch
        +String? note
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
        +String otherPerson
        +String unitLabel
        +bool isSameUnit
        +bool settled
    }

    class HistorySummary {
        <<value>>
        +int bought
        +int paidCents
        +int sold
        +int receivedCents
        +int expired
        +of(Iterable~PastHandoff~ past) HistorySummary$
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
        missing
    }

    MoveInCheck "1" *-- "1..*" MoveInEntry : entries
    MoveInCheck ..> SellerBalance : produces
    MoveInEntry "1" o-- "0..5" Photo : buyerPhotos
    MoveInEntry "0..*" --> "1" Deal : checks
    BalancePayment "1" --> "1" SellerBalance : created from
    BalancePayment "1" *-- "1..*" BalanceLine : lines
    BalanceLine "0..*" --> "1" Deal : settles
    PastHandoff "1" *-- "0..*" HistoryEntry : entries
    PastHandoff --> Handoff
    HistorySummary ..> PastHandoff : totals
    MoveInCheck --> MoveInStatus
    BalancePayment --> PaymentMethod
    BalancePayment --> PaymentStatus
    HistoryEntry --> HistoryOutcome
    HistoryEntry --> HistoryEnding
```

**Notes**
- Implements FR-23, FR-26, FR-28, and FR-39 (US-1, US-7).
- A buyer gets one `MoveInCheck` per incoming handoff, so its id is the `buyerHandoffId`. It has one `MoveInEntry` for each sold Deal, created by `MoveInEntry.forDeal()` with the seller's name, unit, and the item copied in. My items groups these by seller and unit with the advance paid and balance due (FR-23).
- `syncDeals()` keeps the check in step with what the buyer owns: it adds deals sold after the check started and drops deals cancelled since (FR-42), keeping the answers already given. `isReadyToConfirm()` is true once every entry `isAnswered`.
- **Missing items (FR-26).** `MoveInEntry.isMissing()` is true when `present` is false. `adjustedBalanceCents()` returns 0 only for missing items. `balancesBySeller()` groups the adjusted balances by seller (for example, Maya: $55 becomes $30 when the desk is missing).
- **Mismatched items (FR-26).** `isMismatch()` is true when the item is present but `matchesPhotos` is false. The buyer's note goes on the balance, but `adjustedBalanceCents()` stays equal to `originalBalanceCents`. Any price change is agreed outside the app.
- **Balances.** Confirming the check creates one `BalancePayment` per seller with `BalancePayment.fromCheck()`, in the same transaction that marks the Deals and Items `checked`. Its id is `{buyerHandoffId}_{sellerId}`. Each `BalanceLine` copies one item from the check, so the seller sees what was missing or didn't match. A balance of $0 is `nothingToPay`.
- **Closing (FR-28).** The buyer pays outside the app and calls `BalancePayment.markPaid()` with the `PaymentMethod` used. This only records the method. The seller then calls `confirmReceived()`, which completes every Deal in `dealIds`, and their Items become `completed`. When every balance on the buyer's handoff `isSettled`, the `settleHandoff` Cloud Function marks that Handoff `completed`.
- **History (FR-39).** `PastHandoff` groups a user's finished handoffs. Each `HistoryEntry` is one item bought, sold, or expired, with its amount, date, the other person, and how it ended (`missing` if it wasn't there on move-in day). `HistorySummary` is the totals at the top of History. They are a read model built from Deals, Items, and balances, not stored separately.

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
        +bool hasMessages
        +idFor(String itemId, String buyerId) String$
        +computeDeleteAt(DateTime sellerMoveOut, DateTime buyerMoveIn) DateTime$
        +shareMyNumber(String userId, String? phone, String email, DateTime now) void
        +hasShared(String userId) bool
        +contactOf(String userId) SharedContact?
        +isParticipant(String userId) bool
        +isSeller(String userId) bool
        +otherId(String userId) String
        +otherName(String userId) String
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
        +int previewLength$
        +bool isContactShared
        +String preview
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

## 7. Safety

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
        +bool isPending
        +idFor(String itemId, String reporterId) String$
        +resolve(ReportStatus outcome, String? note, DateTime now) void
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

    Item "1" --> "0..*" Report : reported in
    Report --> ReportReason
    Report --> ReportStatus
```

**Notes**
- Implements FR-31 (US-4). Alerts and push notifications (FR-30) and banner ads (FR-35) are Backlog, so there are no notification or ad classes. Each person sees what changed on Home, in My items, and in the chat list instead.
- Reports target listings only (FR-31). One report per person per listing, so its id is `{itemId}_{reporterId}`. Filing it and hiding the Item happen in one transaction, and only the reporter can read it, so the seller never learns who reported.
- Reviews happen in the Firebase console: setting `status` to `dismissed` or `actionTaken` is `Report.resolve()`. The `applyReportReview` Cloud Function then lists the Item again (unless another report on it is pending, or it has expired) or removes it, and stamps `reviewedAt`.

---

## 8. Repositories

Repositories are the only classes that touch storage. Services depend on these interfaces, so the backend can be swapped and services can be unit-tested with Mockito mocks (NFR-15). `Stream` methods let both phones see requests, counters, advances, and messages within seconds (NFR-1). Gateways wrap sign-in, Google Places, the camera and gallery, and the on-device AI models in the same way.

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
        +getPublicProfile(String userId) Future~PublicProfile?~
    }

    class AddressRepository {
        <<interface>>
        +findByKey(String normalizedKey) Future~Address?~
        +getOrCreate(Address address) Future~(Address address, bool created)~
        +addMember(String addressId, String userId) Future~void~
    }

    class UnitRepository {
        <<interface>>
        +find(String addressId, String normalizedUnit) Future~Unit?~
        +listForAddress(String addressId) Future~List~Unit~~
        +getOrCreate(Unit unit) Future~(Unit unit, bool created)~
        +availableItemCounts(String addressId) Future~Map~String,int~~
    }

    class HandoffRepository {
        <<interface>>
        +listForUser(String userId) Stream~List~Handoff~~
        +findActive(String userId, String unitId, HandoffRole role) Future~Handoff?~
        +findActiveForRole(String userId, HandoffRole role) Future~Handoff?~
        +findActiveAtAddress(String userId, String addressId, HandoffRole role) Future~Handoff?~
    }

    class ItemRepository {
        <<interface>>
        +newId() String
        +watchAvailable(String addressId, String? unitId) Stream~List~Item~~
        +watchForSeller(String sellerId) Stream~List~Item~~
    }

    class RequestRepository {
        <<interface>>
        +watchForItem(String itemId, String sellerId) Stream~List~Request~~
        +findForItem(String itemId, String sellerId) Future~List~Request~~
        +watchForSeller(String sellerId) Stream~List~Request~~
        +watchForBuyer(String buyerId) Stream~List~Request~~
        +findActiveForBuyer(String itemId, String buyerId) Future~Request?~
    }

    class PhotoRequestRepository {
        <<interface>>
        +watchOpenForItem(String itemId, String sellerId) Stream~List~PhotoRequest~~
        +findOpenForItem(String itemId, String sellerId) Future~List~PhotoRequest~~
    }

    class DealRepository {
        <<interface>>
        +newId() String
        +watchForBuyer(String buyerId) Stream~List~Deal~~
        +watchForSeller(String sellerId) Stream~List~Deal~~
        +findForBuyer(String buyerId) Future~List~Deal~~
        +runTransaction(Function action) Future~T~
    }

    class DealTransaction {
        <<interface>>
        +item(String id) Future~Item?~
        +request(String id) Future~Request?~
        +deal(String id) Future~Deal?~
        +moveInCheck(String id) Future~MoveInCheck?~
        +payment(String id) Future~BalancePayment?~
        +saveItem(Item item) void
        +saveRequest(Request request) void
        +saveDeal(Deal deal) void
        +saveMoveInCheck(MoveInCheck check) void
        +savePayment(BalancePayment payment) void
        +addCancellation(Cancellation cancellation) void
        +setQueuedStatus(String requestId, RequestStatus status, DateTime now) void
        +removeFromQueue(String dealId, String requestId) void
    }

    class MoveInCheckRepository {
        <<interface>>
    }

    class BalancePaymentRepository {
        <<interface>>
        +watchForBuyerHandoff(String buyerId, String buyerHandoffId) Stream~List~BalancePayment~~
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
        +load(String userId) Future~HistorySource~
    }

    class HistorySource {
        <<value>>
        +List~Handoff~ handoffs
        +List~Deal~ boughtDeals
        +List~Deal~ soldDeals
        +List~Item~ listedItems
        +List~BalancePayment~ payments
    }

    class ReportRepository {
        <<interface>>
        +submit(Report report) Future~void~
    }

    class AuthGateway {
        <<interface>>
        +AuthAccount? currentAccount
        +accountChanges() Stream~AuthAccount?~
        +requestSignInEmail(String email) Future~void~
        +isSignInLink(String link) bool
        +signInWithLink(String email, String link) Future~AuthAccount~
        +signInWithCode(String email, String code) Future~AuthAccount~
        +signOut() Future~void~
        +deleteAccount() Future~void~
        +savePendingEmail(String email) Future~void~
        +readPendingEmail() Future~String?~
        +clearPendingEmail() Future~void~
    }

    class AuthAccount {
        <<value>>
        +String uid
        +String email
    }

    class PlacesGateway {
        <<interface>>
        +autocomplete(String query, String sessionToken) Future~List~AddressPrediction~~
        +details(String placeId, String sessionToken) Future~AddressSuggestion~
    }

    class PhotoStorage {
        <<interface>>
        +upload(LocalPhoto photo, String folder, String uploadedBy, PhotoKind kind, int order) Future~Photo~
        +download(String storagePath) Future~Uint8List~
        +delete(String storagePath) Future~void~
    }

    class PhotoPicker {
        <<interface>>
        +pick(PhotoSource source, int limit) Future~List~LocalPhoto~~
    }

    class PhotoSource {
        <<enumeration>>
        camera
        gallery
    }

    class ItemDetector {
        <<interface>>
        +look(Uint8List jpeg) Future~Sighting~
    }

    class Sighting {
        <<value>>
        +bool objectFound
        +List~SeenLabel~ labels
    }

    class SeenLabel {
        <<value>>
        +String text
        +double confidence
    }

    class DraftWriter {
        <<interface>>
        +String modelName
        +int? downloadPercent
        +Stream~int?~ downloadProgress
        +isReady() Future~bool~
        +prepare() Future~void~
        +write(String prompt, Map~String,Object?~ schema) Future~String~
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
    DealRepository ..> DealTransaction : runs
    HistoryRepository ..> HistorySource : loads
    AuthGateway ..> AuthAccount
    PhotoPicker ..> PhotoSource
    ItemDetector ..> Sighting
    Sighting "1" *-- "0..*" SeenLabel : labels
```

**Notes**
- `ChatRepository` stores chats and their messages (FR-36). `HistoryRepository` is read-only: `load()` gathers a user's finished Handoffs, their Deals, listed Items, and balances into a `HistorySource`, and `HistoryService` builds History from it (FR-39). It does not implement `Repository<T>`.
- `DealRepository.runTransaction()` reads and writes a Deal, its Item and Request, the requests in line, and the move-in check or balance together through `DealTransaction`, so none of them can end up half done (FR-18, FR-20, FR-42).
- `UserRepository` writes each user's private document and their `PublicProfile` together. Other students can only read the `PublicProfile` (NFR-3).
- `MoveInCheckRepository` needs nothing beyond `Repository<T>`, because a check's id is its `buyerHandoffId`.
- **On the phone (FR-8, FR-9).** `PhotoPicker` takes or picks photos and shrinks them before upload. `ItemDetector` uses Google ML Kit to find the main object in a photo and name it (`Sighting`, `SeenLabel`). `DraftWriter` runs a small language model (Gemma 3 1B) on the phone to write the draft. The model downloads once, and `downloadProgress` shows how far along it is.
- **Implementations.** `Firestore…Repository` for each repository (all extending `FirestoreRepository<T>`). `FirebaseAuthGateway` (Firebase Auth email links, plus the `sendSignInEmail` and `verifySignInCode` Cloud Functions for the 6-digit code). `GooglePlacesGateway`, or `DemoPlacesGateway` with sample Boston addresses when no Maps key is set. `FirebasePhotoStorage`, `DevicePhotoPicker`, `MlKitItemDetector`, and `GemmaDraftWriter`.

---

## 9. Services

Services hold the workflow logic. Each one depends only on the repositories and helper services it needs. Services run on the phone. `CloudFunctions` runs on the backend, on a timer or when a document changes.

```mermaid
classDiagram
    class AuthService {
        -AuthGateway gateway
        -UserRepository users
        +Duration linkLifetime$
        +String? currentUserId
        +sendSignInLink(String email) Future~void~
        +isSignInLink(String link) bool
        +pendingEmail() Future~String?~
        +completeWithLink(String link) Future~User~
        +completeWithCode(String email, String code) Future~User~
        +authChanges() Stream~User?~
        +signOut() Future~void~
        +deleteAccount() Future~void~
    }

    class ProfileService {
        -UserRepository users
        +completeProfile(String userId, String name, String? phone) Future~User~
        +updateProfile(String userId, String name, String? phone) Future~User~
        +saveBrowseSort(String userId, BrowseSort? sort) Future~User~
        +saveRequestSort(String userId, RequestSort? sort) Future~User~
    }

    class AddressService {
        -PlacesGateway places
        -AddressRepository addresses
        -UnitRepository units
        -HandoffRepository handoffs
        +int minQueryLength$
        +autocomplete(String query) Future~List~AddressPrediction~~
        +resolve(AddressPrediction prediction) Future~AddressSuggestion~
        +savedAsPreview(String rawUnit) String?$
        +join(String userId, AddressSuggestion suggestion, String rawUnit, HandoffRole role, DateTime moveDate) Future~JoinResult~
        +unitsAtAddress(String addressId, String ownUnitId) Future~List~UnitSummary~~
        +watchHandoffs(String userId) Stream~List~Handoff~~
        +leave(String handoffId) Future~void~
    }

    class HandoffService {
        -HandoffRepository handoffs
        -ItemRepository items
        -RequestRepository requests
        -DealRepository deals
        -ListingService listings
        -RequestService requestService
        +delete(Handoff handoff, String userId) Future~void~
    }

    class MapsService {
        -AddressRepository addresses
        +double campusLatitude$
        +double campusLongitude$
        +address(String addressId) Future~Address?~
        +distanceToCampusMiles(double latitude, double longitude) double$
        +distanceLabel(double miles) String$
        +directionsUri(Address address) Uri
        +openDirections(Address address) Future~void~
    }

    class ListingService {
        -ItemRepository items
        -PhotoRequestRepository photoRequests
        -HandoffRepository handoffs
        -PhotoStorage storage
        -VisionService vision
        +int? draftingPercent
        +Stream~int?~ draftingProgress
        +prepareDrafting() void
        +sellerHandoff(String userId, String handoffId) Future~Handoff~
        +createDraft(String userId, String handoffId, List~LocalPhoto~ photos) Future~Item~
        +retryRecognition(Item item, String userId) Future~Item~
        +saveDraft(Item item, String userId) Future~void~
        +publish(Item item, String userId) Future~Item~
        +saveChanges(Item item, String userId) Future~void~
        +addPhotos(Item item, List~LocalPhoto~ photos, String userId) Future~Item~
        +removePhoto(Item item, String photoId, String userId) Future~void~
        +removeItem(Item item, String userId) Future~void~
        +discardDraft(Item item, String userId) Future~void~
        +getItem(String itemId, String userId) Future~Item~
        +watchItem(String itemId) Stream~Item?~
        +watchSelling(String userId) Stream~List~Item~~
        +watchPhotoRequests(Item item) Stream~List~PhotoRequest~~
        +requestMorePhotos(Item item, String buyerId, String? note) Future~PhotoRequest~
    }

    class VisionService {
        <<interface>>
        +String modelName
        +int? preparePercent
        +Stream~int?~ prepareProgress
        +prepare() Future~void~
        +recognizeItem(List~Uint8List~ jpegPhotos) Future~AiDraft~
    }

    class OnDeviceVisionService {
        -ItemDetector detector
        -DraftWriter writer
        +Duration writeTimeout
        +recognizeItem(List~Uint8List~ jpegPhotos) Future~AiDraft~
        +usefulLabels(List~Sighting~ sightings) List~SeenLabel~$
        +guessCategory(List~SeenLabel~ labels) ItemCategory?$
        +labelDraft(List~SeenLabel~ labels, ItemCategory? guess, DateTime now) AiDraft$
        +prompt(List~SeenLabel~ labels) String$
        +parseReply(String? reply, List~SeenLabel~ labels) AiDraft?$
    }

    class BrowseService {
        -ItemRepository items
        -HandoffRepository handoffs
        -UserRepository users
        +watchMovingIn(String userId) Stream~List~Handoff~~
        +watchAvailable(String addressId) Stream~List~Item~~
        +watchItem(String itemId) Stream~Item?~
        +getItem(String itemId) Future~Item~
        +seller(String sellerId) Future~PublicProfile?~
        +apply(List~Item~ items, BrowseQuery query, String userId, DateTime now) List~Item~$
        +compare(Item a, Item b, BrowseSort sort) int$
        +unitsFor(List~Item~ items, Handoff handoff, String userId, DateTime now) List~BrowseUnit~$
    }

    class BrowseQuery {
        <<value>>
        +String addressId
        +String? unitId
        +String keyword
        +BrowseSort sort
    }

    class BrowseUnit {
        <<value>>
        +String unitId
        +String label
        +bool isOwnUnit
    }

    class BrowseSort {
        <<value>>
        +BrowseSortField field
        +SortOrder order
        +String label
        +BrowseSort standard$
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
        -DealRepository deals
        -HandoffRepository handoffs
        +sendRequest(Item item, String buyerId, String buyerName, RequestType type, int? offerCents, String? message) Future~Request~
        +withdraw(Request request, String buyerId) Future~void~
        +counter(Request request, String sellerId, int amountCents, String? message) Future~void~
        +acceptCounter(Request request, String buyerId) Future~void~
        +reoffer(Request request, String buyerId, int amountCents, String? message) Future~void~
        +accept(Request request, String sellerId, String sellerName, int advanceCents) Future~Deal~
        +watchForItem(String itemId, String sellerId) Stream~List~Request~~
        +watchForSeller(String sellerId) Stream~List~Request~~
        +watchActiveForBuyer(String buyerId) Stream~List~Request~~
        +watchMine(String itemId, String buyerId) Stream~Request?~
        +nextInLine(Iterable~Request~ requests) List~Request~$
    }

    class RequestSort {
        <<value>>
        +RequestSortField field
        +SortOrder order
        +String label
        +RequestSort standard$
        +apply(Iterable~Request~ requests) List~Request~
    }

    class RequestSortField {
        <<enumeration>>
        amount
        newest
        unit
    }

    class DealService {
        -DealRepository deals
        +watchDeal(String dealId) Stream~Deal?~
        +watchBuying(String buyerId) Stream~List~Deal~~
        +watchSelling(String sellerId) Stream~List~Deal~~
        +confirmZeroAdvance(Deal deal, String buyerId) Future~void~
        +requestAdvanceChange(Deal deal, String buyerId, int amountCents, String? note) Future~void~
        +updateAdvance(Deal deal, String sellerId, int amountCents) Future~void~
        +declineAdvanceChange(Deal deal, String sellerId) Future~void~
        +markAdvanceSent(Deal deal, String buyerId, PaymentMethod method) Future~void~
        +confirmAdvance(Deal deal, String sellerId) Future~void~
        +markAdvanceNotReceived(Deal deal, String sellerId) Future~void~
        +pass(Deal deal, String buyerId) Future~void~
        +timeOutIfOverdue(Deal deal, String userId) Future~bool~
        +cancel(Deal deal, String userId, String? reason) Future~Cancellation~
    }

    class MoveInService {
        -DealRepository deals
        -MoveInCheckRepository checks
        -HandoffRepository handoffs
        -PhotoStorage storage
        +watchCheck(String buyerHandoffId) Stream~MoveInCheck?~
        +start(String buyerId, String buyerHandoffId) Future~MoveInCheck~
        +saveProgress(MoveInCheck check, String buyerId) Future~void~
        +addPhoto(MoveInCheck check, String dealId, LocalPhoto photo, String buyerId) Future~MoveInCheck~
        +confirm(MoveInCheck check, String buyerId, String buyerName) Future~List~BalancePayment~~
    }

    class PaymentService {
        -DealRepository deals
        -BalancePaymentRepository payments
        +watchForBuyerHandoff(String buyerId, String buyerHandoffId) Stream~List~BalancePayment~~
        +watchForSeller(String sellerId) Stream~List~BalancePayment~~
        +watchPayment(String id) Stream~BalancePayment?~
        +markPaid(BalancePayment payment, String buyerId, PaymentMethod method) Future~void~
        +confirmReceived(BalancePayment payment, String sellerId) Future~void~
    }

    class ChatService {
        -ChatRepository chats
        -HandoffRepository handoffs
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
        +build(HistorySource source) List~PastHandoff~$
    }

    class ReportService {
        -ReportRepository reports
        +reportListing(Item item, String reporterId, ReportReason reason, String? details) Future~Report~
    }

    class CloudFunctions {
        <<backend>>
        +sendSignInEmail(String email) callable
        +verifySignInCode(String email, String code) callable
        +cleanUpDeletedUser() on account delete
        +syncMoveOut() on handoff update
        +refreshChatDeleteDates() on handoff update
        +timeOutConfirmations() every 15 minutes
        +expireListings() every 15 minutes
        +remindBeforeExpiry() every hour
        +deleteExpiredChats() every hour
        +applyReportReview() on report update
        +settleHandoff() on balance write
        +dropCancelledDealFromBalance() on deal update
    }

    class TimeFormatter {
        +String bostonZone$
        +toBoston(DateTime utc) DateTime$
        +bostonToUtc(int year, int month, int day, int hour, int minute) DateTime$
        +formatDual(DateTime utc, String localZone) String$
        +formatBostonDate(DateTime utc, bool withTime) String$
        +formatCountdown(DateTime deadline, DateTime now) String$
        +bostonDaysBetween(DateTime now, DateTime date) int$
    }

    ListingService ..> VisionService
    OnDeviceVisionService ..|> VisionService
    OnDeviceVisionService ..> ItemDetector
    OnDeviceVisionService ..> DraftWriter
    HandoffService ..> ListingService : removes unsold items through
    HandoffService ..> RequestService : withdraws requests through
    BrowseService ..> BrowseQuery
    BrowseService ..> BrowseUnit
    BrowseQuery --> BrowseSort
    BrowseSort --> BrowseSortField
    BrowseSort --> SortOrder
    RequestService ..> RequestSort
    RequestSort --> RequestSortField
    RequestSort --> SortOrder
    ProfileService ..> BrowseSort
    ProfileService ..> RequestSort
    MapsService ..> AddressRepository
    AuthService ..> AuthGateway
    MoveInService ..> BalancePayment : creates
    PaymentService ..> BalancePayment : settles
    CloudFunctions ..> Deal : times out
    CloudFunctions ..> Item : expires
    CloudFunctions ..> Chat : deletes
```

**Notes**
- `AuthService`: FR-1, FR-2, sign-out and delete from FR-4 (US-1). The 6-digit code is checked by the `verifySignInCode` Cloud Function. `pendingEmail()` remembers the address the link was sent to, so tapping the link signs straight in.
- `ProfileService`: FR-4, FR-38, and the remembered sort choice from FR-17.
- `AddressService`: FR-3, FR-5, FR-6 (US-2). `join()` refuses a second active move-out or move-in ("You're already moving out of 242 Mission Hill Ave, Unit 2. Delete that move on Home to add a different one."). Joining the same unit again reuses the existing Handoff.
- `HandoffService`: FR-3. `delete()` removes a move from Home, for example after adding the wrong address. It is refused while a deal on that move is still going. Otherwise a move-out's unsold listings come off Browse (like "Remove item"), a move-in's open and queued requests are withdrawn, and then the Handoff is closed.
- `MapsService`: FR-40 (US-4). It loads the building's coordinates, works out its distance to Northeastern's Boston campus, and opens directions in the phone's maps app (Apple Maps on iPhone, Google Maps elsewhere). The number of items in each unit comes from Browse's live list (`BrowseController.unitCounts`), so the map reads nothing extra.
- `ListingService`: FR-8 to FR-12 (US-3). `createDraft()` uploads the photos and runs the AI draft on them at the same time, then saves a `draft` Item with the draft applied. `prepareDrafting()` starts the model download early, and `draftingProgress` shows it. If drafting fails, the seller can `retryRecognition()` or fill in the fields by hand (FR-9).
- `VisionService`: FR-9, NFR-2. `OnDeviceVisionService` runs on the phone, so photos aren't sent anywhere for recognition and there is no cost per item. `ItemDetector` finds and names the item, `guessCategory()` maps those names to an `ItemCategory`, and `DraftWriter` writes the title and description from them. If the model isn't ready, fails, or takes longer than `writeTimeout`, `labelDraft()` builds a simpler draft from the names alone.
- `BrowseService`: FR-13, FR-14, FR-17, FR-41 (US-4). `watchAvailable()` streams every listed item at the address. `apply()` then filters by unit and keyword (`Item.matchesKeyword()`) and sorts by the chosen `BrowseSort`, on the phone. `unitsFor()` builds the unit filter chips, and `seller()` loads the seller's `PublicProfile`.
- `RequestService`: FR-15 to FR-19 (US-5, US-6). `RequestSort` sorts the seller's request list by amount, newest, or unit, in either order (FR-17). `accept()` creates the Deal, queues the other active requests, and hides the Item in one transaction. `nextInLine()` orders the queued requests. A request is never accepted automatically (FR-20).
- `DealService`: FR-20, FR-21, FR-22, FR-23, FR-42 (US-5, US-6). Every change goes through `DealRepository.runTransaction()`. When a deal ends (pass, time out, or cancel), the same transaction reopens or expires the Item and returns the queued requests to `open`.
- `MoveInService` and `PaymentService`: FR-26, FR-28 (US-7). `MoveInService.confirm()` creates the balances. `HistoryService`: FR-39.
- `ChatService`: FR-36 (US-8). `ReportService`: FR-31. `TimeFormatter`: NFR-8.
- `CloudFunctions` does what the app can't do on its own: work on a timer, and changes the security rules don't allow the app to make. Sign-in email and code: FR-1, FR-2. Account cleanup: FR-4. `syncMoveOut`: moves listing end times and deal deadlines when a seller changes their move-out (FR-20, FR-25). `timeOutConfirmations`: FR-20. `expireListings` and `remindBeforeExpiry`: FR-25. `deleteExpiredChats` and `refreshChatDeleteDates`: FR-36. `applyReportReview`: FR-31. `settleHandoff`: FR-28, FR-39. `dropCancelledDealFromBalance`: FR-42.
- Some of these functions also write alert documents to a `notifications` collection: `timeOutConfirmations`, `expireListings`, `remindBeforeExpiry`, and `settleHandoff`. Alerts (FR-30) are Backlog, so nothing in the app reads them.

**Key workflows across services**

| Step | Call | What changes |
| --- | --- | --- |
| Sign in | `AuthService.sendSignInLink()` → `completeWithLink()` or `completeWithCode()` | User verified (FR-1, FR-2) |
| Profile setup | `ProfileService.completeProfile()` | Name and optional phone saved (FR-38) |
| Join an address | `AddressService.join()` | Finds or creates the Address and Unit, then creates the Handoff. Refused if the user already has an active move in that role (FR-3, FR-5) |
| Delete a move | `HandoffService.delete()` | Unsold listings removed or open requests withdrawn, then the Handoff `closed` (FR-3) |
| List an item | `ListingService.createDraft()` → `Item.confirmField()` and the `set…()` methods → `ListingService.publish()` | Item goes from `draft` to `available` (FR-8 to FR-10) |
| Browse and search | `BrowseService.watchAvailable()` → `apply(items, query)` | Items filtered by unit and keyword, sorted by the chosen field and order (FR-13, FR-17, FR-41) |
| Map | `BrowseController.unitCounts`, `MapsService.distanceToCampusMiles()`, `openDirections()` | Read only (FR-40) |
| Chat | `ChatService.startAsBuyer()` or `startAsSeller()` → `send()` → `shareMyNumber()` | Chat created per item and buyer; contact revealed only after sharing (FR-36) |
| Request | `RequestService.sendRequest()` | New Request (`open`) on the seller's list (FR-15) |
| Counter | `counter()` → `acceptCounter()` or `reoffer()` | Offer added to the price history (FR-16) |
| Accept | `RequestService.accept(request, sellerId, sellerName, advanceCents)` | Request `accepted`, others `queued`, Deal `awaitingConfirmation` with `confirmBy` 24 hours ahead or at the seller's move-out, whichever is first, Item `accepted` (FR-18, FR-21) |
| Change advance | `DealService.requestAdvanceChange()` → `updateAdvance()` or `declineAdvanceChange()` | `Advance.requestedCents` changed by the seller, or kept (FR-21) |
| Confirm | `DealService.markAdvanceSent(deal, buyerId, method)` or `confirmZeroAdvance()` | Deal and Item `advancePending`, or `sold` right away for a $0 advance (FR-20, FR-21) |
| Advance received | `DealService.confirmAdvance()` or `markAdvanceNotReceived()` | Deal and Item `sold`, or the buyer is asked to check and send again (FR-21) |
| Pass or time out | `DealService.pass()`, `timeOutIfOverdue()`, or the `timeOutConfirmations` Cloud Function | Deal `passed` or `timedOut`; in the same transaction the Item reopens to everyone and the queued requests reopen; the seller picks again (FR-20) |
| Cancel | `DealService.cancel()` | Deal `cancelled`, Cancellation recorded, Item reopened unless expired, no money tracked (FR-42) |
| Expiry | the `expireListings` Cloud Function | Unsold Items `expired` and their open requests closed (FR-25) |
| Move-in | `MoveInService.start()` → `saveProgress()` → `confirm()` | Deals and Items `checked`; one BalancePayment per seller, with missing items taken off; mismatches noted with no balance change (FR-26) |
| Pay | `PaymentService.markPaid(payment, buyerId, method)` → `confirmReceived()` | Method recorded only; Deals and Items `completed`; the buyer's Handoff `completed` once every seller is settled (FR-28) |
| History | `HistoryService.listPastHandoffs()` | Read only (FR-39) |
