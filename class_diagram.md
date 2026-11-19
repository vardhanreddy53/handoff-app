# Handoff: Class Diagram

## Conventions

- Money is stored as `int` cents (`priceCents`, `amountCents`) to avoid rounding errors.
- All `DateTime` values are stored in UTC. `TimeFormatter` shows them in Boston time and the user's local time.
- `?` marks a nullable field. `$` marks a static member.
- Entities hold their own state changes (for example, `Request.accept()`). Services coordinate between entities, repositories, and notifications.
- Relationship arrows: `*--` composition (the part cannot exist without the whole), `o--` aggregation, `-->` association, `..>` dependency, `..|>` implements.

## Contents

1. [Overview](#1-overview)
2. [Accounts, addresses, and handoffs](#2-accounts-addresses-and-handoffs)
3. [Listings](#3-listings)
4. [Requests, deals, and advances](#4-requests-deals-and-advances)
5. [Move-in check and balance payment](#5-move-in-check-and-balance-payment)
6. [Safety, notifications, and ads](#6-safety-notifications-and-ads)
7. [Repositories](#7-repositories)
8. [Services](#8-services)
9. [Backlog: chat](#9-backlog-chat)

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
    User "1" --> "0..*" Request : sends
    Request "1" *-- "1..*" Offer : price history
    Request "1" --> "0..1" Deal : becomes
    Deal "1" *-- "1" Advance : has
    Deal "1" *-- "0..1" PickupPlan : has
    Deal "1" --> "0..*" Cancellation : records
    MoveInCheck "1" *-- "1..*" MoveInEntry : contains
    MoveInEntry "0..*" --> "1" Deal : checks
    BalancePayment "0..*" --> "1..*" Deal : settles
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
        +String? photoUrl
        -String? phone
        -String? venmoHandle
        -String? zelleContact
        +String timeZone
        +NotificationPreferences notificationPrefs
        +List~String~ deviceTokens
        +int itemsBoughtCount
        +int itemsSoldCount
        +int cancellationCount
        +DateTime createdAt
        +DateTime lastActiveAt
        +isNortheasternEmail(String email) bool$
        +updateProfile(String name, String? photoUrl) void
        +updatePaymentHandles(String? venmo, String? zelle) void
        +addDeviceToken(String token) void
        +removeDeviceToken(String token) void
        +incrementBought() void
        +incrementSold() void
        +incrementCancellations() void
    }

    class NotificationPreferences {
        +bool pushEnabled
        +bool requestsAndOffers
        +bool dealUpdates
        +bool reminders
        +isEnabled(NotificationType type) bool
    }

    class Address {
        +String id
        +String normalizedKey
        +List~String~ aliasKeys
        +String displayAddress
        +String street
        +String city
        +String state
        +String zip
        +String timeZone
        +DateTime createdAt
        +matches(String key) bool
        +addAlias(String key) void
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
        +HandoffStatus status
        +DateTime createdAt
        +DateTime? closedAt
        +isMovingOut() bool
        +daysUntilMove(DateTime now) int
        +changeMoveDate(DateTime date) void
        +close() void
    }

    class AddressSuggestion {
        <<value>>
        +String placeId
        +String displayAddress
        +String street
        +String city
        +String state
        +String zip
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
- `Address.normalizedKey` is the unique key for a building. `aliasKeys` lets one building with two street numbers (for example, 242 and 244) resolve to a single address (U10).
- `Unit.normalize()` maps "Apt #2", "Unit 2", "#2", and "2" to `"2"`. `JoinResult.savedAsLabel()` returns "Saved as Unit 2".
- `phone`, `venmoHandle`, and `zelleContact` are private. They are only revealed through `VisibilityPolicy` (Section 8).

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
- `Item.canPublish()` requires at least one photo, a title, a category, a condition, a set price (or `isFree`), and `aiDraft.allConfirmed()`. Publish stays disabled until then ("Confirm 2 fields to publish").
- `AiField.isUnsure()` returns `confidence < unsureThreshold` and drives the "Not sure" badge. The vision model never fills `priceCents`.
- `expiresAt` is copied from the seller's `Handoff.moveDate`. `isLocked()` is true from `sold` onward, so price and details can no longer be edited.

---

## 4. Requests, deals, and advances

A **Request** is a buyer's "Buy" or "Offer a price". When the seller accepts one, a **Deal** is created to track that buyer and seller through confirmation, the advance, pickup, and completion. The other open requests move to `queued`.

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
        +bool isSameUnit
        +int agreedPriceCents
        +Advance advance
        +PickupPlan? pickup
        +DealStatus status
        +bool sellerSharedContact
        +bool buyerSharedContact
        +DateTime createdAt
        +DateTime? confirmedAt
        +DateTime? soldAt
        +DateTime? checkedAt
        +DateTime? completedAt
        +balanceCents() int
        +confirmByBuyer() void
        +markSold(DateTime now) void
        +markChecked() void
        +complete(DateTime now) void
        +cancel(String userId, String? reason) Cancellation
        +shareContact(String userId) void
        +contactsVisibleTo(String userId) bool
        +needsPickup() bool
    }

    class Advance {
        +int requestedCents
        +int? sentCents
        +AdvanceStatus status
        +int attempts
        +DateTime? sentAt
        +DateTime? confirmedAt
        +DateTime? notReceivedAt
        +markSent(int amountCents, DateTime now) void
        +confirmReceived(DateTime now) void
        +markNotReceived(DateTime now) void
        +amountCents() int
    }

    class PickupPlan {
        +DateTime? scheduledAt
        +String? note
        +String? proposedBy
        +PickupStatus status
        +propose(String userId, DateTime at, String? note) void
        +agree(String userId) void
        +markDone() void
    }

    class Cancellation {
        +String id
        +String dealId
        +String cancelledBy
        +CancellationStage stage
        +String? reason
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
        awaitingAdvance
        advancePending
        sold
        checked
        completed
        cancelled
    }

    class AdvanceStatus {
        <<enumeration>>
        notSent
        sent
        received
        notReceived
    }

    class PickupStatus {
        <<enumeration>>
        notNeeded
        unscheduled
        proposed
        agreed
        done
    }

    class CancellationStage {
        <<enumeration>>
        beforeConfirmation
        beforeAdvance
        afterAdvance
    }

    Request "1" *-- "1..*" Offer : offers
    Request "1" --> "0..1" Deal : becomes
    Deal "1" *-- "1" Advance : advance
    Deal "1" *-- "0..1" PickupPlan : pickup
    Deal "1" --> "0..*" Cancellation : records
    Request --> RequestType
    Request --> RequestStatus
    Offer --> OfferParty
    Deal --> DealStatus
    Advance --> AdvanceStatus
    PickupPlan --> PickupStatus
    Cancellation --> CancellationStage
```

**Notes**
- `Request.offers` is the full price history. The first `Offer` comes from the buyer (the listed price for `buy`), and counters alternate between parties. `currentAmountCents()` is the latest offer.
- The seller sets `Advance.requestedCents` when accepting, with a default of $0 (U1). The buyer sees it pre-filled. Any amount from $0 to `agreedPriceCents` is valid.
- `Advance.confirmReceived()` leads to `Deal.markSold()` and `Item.markSold()`. `markNotReceived()` increments `attempts` and returns the advance to `notSent` so the buyer can resend (U9).
- `confirmWindow` is 24 hours. If the buyer passes or times out, the Deal is cancelled, the Item reopens, and the request at `queuePosition` 1 is notified (U6, U11).
- `PickupPlan` exists only when `isSameUnit` is false. Its status starts at `unscheduled` (U4).
- `Cancellation` records feed `User.cancellationCount`, which is shown on profiles (U14).

---

## 5. Move-in check and balance payment

```mermaid
classDiagram
    class MoveInCheck {
        +String id
        +String buyerId
        +String buyerHandoffId
        +List~MoveInEntry~ entries
        +MoveInStatus status
        +bool pendingSync
        +DateTime? startedAt
        +DateTime? confirmedAt
        +DateTime? undoUntil
        +Duration undoWindow$
        +entryFor(String dealId) MoveInEntry
        +updateEntry(MoveInEntry entry) void
        +isReadyToConfirm() bool
        +confirm(DateTime now) void
        +undo(DateTime now) void
        +canUndo(DateTime now) bool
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
        +hasIssue() bool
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
        +undoMarkPaid() void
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

    MoveInCheck "1" *-- "1..*" MoveInEntry : entries
    MoveInCheck ..> SellerBalance : produces
    MoveInEntry "1" o-- "0..5" Photo : buyerPhotos
    MoveInEntry "0..*" --> "1" Deal : checks
    BalancePayment "1" --> "1" SellerBalance : created from
    BalancePayment "0..*" --> "1..*" Deal : settles
    MoveInCheck --> MoveInStatus
    BalancePayment --> PaymentMethod
    BalancePayment --> PaymentStatus
```

**Notes**
- A buyer gets one `MoveInCheck` per incoming handoff, with one `MoveInEntry` for each sold Deal.
- `MoveInEntry.adjustedBalanceCents()` returns 0 when the item is missing or doesn't match its photos. `balancesBySeller()` groups the adjusted balances by seller (for example, Maya: $55 becomes $30 when the desk is missing).
- `pendingSync` supports the offline check: entries save locally and sync when the connection returns.
- `BalancePayment.confirmReceived()` completes every Deal in `dealIds`, and their Items become `completed`.

---

## 6. Safety, notifications, and ads

```mermaid
classDiagram
    class Report {
        +String id
        +String reporterId
        +ReportTargetType targetType
        +String targetId
        +ReportReason reason
        +String? details
        +ReportStatus status
        +String? reviewerNote
        +DateTime createdAt
        +DateTime? reviewedAt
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

    class ReportTargetType {
        <<enumeration>>
        listing
        user
    }

    class ReportReason {
        <<enumeration>>
        doesNotMatchPhotos
        unsafeOrProhibited
        spamOrDuplicate
        noShow
        notAStudent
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
        confirmWindowEnding
        buyerConfirmed
        buyerPassed
        nextInLine
        advanceSent
        advanceReceived
        advanceNotReceived
        morePhotosRequested
        photosAdded
        pickupProposed
        pickupAgreed
        itemSoldToOther
        expiryReminder
        itemsExpired
        moveInSoon
        moveInIssue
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

    Report --> ReportTargetType
    Report --> ReportReason
    Report --> ReportStatus
    Notification --> NotificationType
    AdPlacement --> AdScreen
```

**Notes**
- When a listing is reported, its Item goes to `hidden` until `Report.resolve()`. Reports about a person (for example, `noShow`) target a `user`.
- `AdScreen` lists the only screens allowed to show ads. Sign-in, listing, advance, move-in check, and payment screens are excluded because they are not in the enum.

---

## 7. Repositories

Repositories are the only classes that touch storage. Services depend on these interfaces, so the backend can be swapped without changing any logic. `Stream` methods let both phones see claims, counters, and advances within seconds.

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
    }

    class UnitRepository {
        <<interface>>
        +find(String addressId, String normalizedUnit) Future~Unit?~
        +listForAddress(String addressId) Future~List~Unit~~
    }

    class HandoffRepository {
        <<interface>>
        +listForUser(String userId) Stream~List~Handoff~~
        +listForAddress(String addressId) Future~List~Handoff~~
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
        +findConfirmWindowExpired(DateTime now) Future~List~Request~~
        +findActiveForItem(String itemId) Future~List~Request~~
    }

    class PhotoRequestRepository {
        <<interface>>
        +watchForItem(String itemId) Stream~List~PhotoRequest~~
    }

    class DealRepository {
        <<interface>>
        +watchForBuyer(String buyerId) Stream~List~Deal~~
        +watchForSeller(String sellerId) Stream~List~Deal~~
        +runTransaction(String dealId, Function update) Future~void~
    }

    class MoveInCheckRepository {
        <<interface>>
        +getForHandoff(String buyerHandoffId) Future~MoveInCheck?~
        +saveOffline(MoveInCheck check) Future~void~
        +syncPending() Future~void~
    }

    class BalancePaymentRepository {
        <<interface>>
        +watchForBuyer(String buyerId) Stream~List~BalancePayment~~
        +watchForSeller(String sellerId) Stream~List~BalancePayment~~
    }

    class ReportRepository {
        <<interface>>
        +listPending() Future~List~Report~~
    }

    class NotificationRepository {
        <<interface>>
        +watchForUser(String userId) Stream~List~Notification~~
        +markAllRead(String userId) Future~void~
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
    ReportRepository ..|> Repository
    NotificationRepository ..|> Repository
```

---

## 8. Services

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

    class AddressService {
        -AddressRepository addresses
        -UnitRepository units
        -HandoffRepository handoffs
        -ItemRepository items
        +autocomplete(String query) Future~List~AddressSuggestion~~
        +join(String userId, AddressSuggestion address, String rawUnit, HandoffRole role, DateTime moveDate) Future~JoinResult~
        +unitsAtAddress(String addressId, String userId) Future~List~UnitSummary~~
        +leave(String handoffId) Future~void~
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
    }

    class BrowseQuery {
        <<value>>
        +String addressId
        +String? unitId
        +ItemCategory? category
        +SortOption sort
    }

    class SortOption {
        <<enumeration>>
        newest
        priceLowToHigh
        priceHighToLow
        yourUnitFirst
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
        +accept(String requestId, int requestedAdvanceCents) Future~Deal~
        +confirm(String requestId) Future~void~
        +pass(String requestId) Future~void~
        +nextInLine(String itemId) Future~Request?~
        +promoteNext(String itemId) Future~void~
        +watchRequests(String itemId, RequestSort sort) Stream~List~Request~~
    }

    class RequestSort {
        <<enumeration>>
        newest
        highestAmount
        yourUnitFirst
    }

    class DealService {
        -DealRepository deals
        -ItemRepository items
        -RequestService requestService
        -NotificationService notifier
        +markAdvanceSent(String dealId, int amountCents) Future~void~
        +confirmAdvance(String dealId) Future~void~
        +markAdvanceNotReceived(String dealId) Future~void~
        +proposePickup(String dealId, String userId, DateTime at, String? note) Future~void~
        +agreePickup(String dealId, String userId) Future~void~
        +shareContact(String dealId, String userId) Future~void~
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
        +undo(String checkId) Future~void~
    }

    class PaymentService {
        -BalancePaymentRepository payments
        -DealRepository deals
        -NotificationService notifier
        +createPayments(String buyerId, List~SellerBalance~ balances) Future~List~BalancePayment~~
        +paymentLink(PaymentMethod method, String sellerId, int amountCents, String note) Future~Uri?~
        +markPaid(String paymentId, PaymentMethod method) Future~void~
        +confirmReceived(String paymentId) Future~void~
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
        -ItemRepository items
        +reportListing(String reporterId, String itemId, ReportReason reason, String? details) Future~Report~
        +reportUser(String reporterId, String userId, ReportReason reason, String? details) Future~Report~
        +review(String reportId, ReportStatus outcome, String? note) Future~void~
    }

    class SchedulerService {
        -ItemRepository items
        -RequestRepository requests
        -HandoffRepository handoffs
        -RequestService requestService
        -NotificationService notifier
        +sendExpiryReminders(DateTime now) Future~void~
        +expireListings(DateTime now) Future~void~
        +timeOutConfirmations(DateTime now) Future~void~
        +sendConfirmWindowWarnings(DateTime now) Future~void~
        +sendMoveInReminders(DateTime now) Future~void~
    }

    class VisibilityPolicy {
        -HandoffRepository handoffs
        +isAtAddress(String userId, String addressId) Future~bool~
        +canSeeItem(String userId, Item item) Future~bool~
        +canSeeUnitNumber(String userId, String addressId) Future~bool~
        +canSeeContact(String viewerId, Deal deal) bool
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
    BrowseQuery --> SortOption
    RequestService ..> RequestSort
    DealService ..> RequestService
    SchedulerService ..> RequestService
    MoveInService ..> PaymentService : hands balances to
    ListingService ..> NotificationService
    RequestService ..> NotificationService
    DealService ..> NotificationService
    MoveInService ..> NotificationService
    PaymentService ..> NotificationService
    SchedulerService ..> NotificationService
    NotificationService ..> TimeFormatter
```

**Key workflows across services**

| Step | Call | What changes |
| --- | --- | --- |
| Join an address | `AddressService.join()` | Finds or creates the Address and Unit, then creates the Handoff |
| List an item | `ListingService.createDraft()` → `runRecognition()` → `confirmField()` → `publish()` | Item goes from `draft` to `available` |
| Request | `RequestService.sendRequest()` | New Request (`open`), seller notified |
| Counter | `counter()` → `respondToCounter()` | Offer added; buyer notified (U3) |
| Accept | `RequestService.accept(requestId, requestedAdvanceCents)` | Request `accepted`, others `queued`, Deal created, Item `accepted` |
| Confirm | `RequestService.confirm()` | Deal `awaitingAdvance` |
| Pass or time out | `pass()` or `SchedulerService.timeOutConfirmations()` | Deal cancelled, Item reopened, `promoteNext()` |
| Advance | `DealService.markAdvanceSent()` → `confirmAdvance()` | Deal and Item `sold`, other requests `closed` |
| Expiry | `SchedulerService.expireListings()` | Unsold Items `expired`, seller and requesters notified |
| Move-in | `MoveInService.confirm()` | Deals `checked`, balances recalculated |
| Pay | `PaymentService.markPaid()` → `confirmReceived()` | Deals and Items `completed` |

---

## 9. Backlog: chat

In-app chat is in the backlog, not the MVP. Until then, contact sharing happens through `Deal.shareContact()` and pickup through `PickupPlan`. These classes show how chat would plug in later.

```mermaid
classDiagram
    class Chat {
        <<backlog>>
        +String id
        +String itemId
        +String sellerId
        +String buyerId
        +DateTime deleteAt
        +DateTime createdAt
        +computeDeleteAt(DateTime sellerMoveOut, DateTime buyerMoveIn) DateTime$
        +isExpired(DateTime now) bool
    }

    class Message {
        <<backlog>>
        +String id
        +String chatId
        +String senderId
        +String text
        +DateTime sentAt
        +DateTime? readAt
    }

    class ChatService {
        <<backlog>>
        +openChat(String itemId, String buyerId) Future~Chat~
        +send(String chatId, String senderId, String text) Future~Message~
        +watchMessages(String chatId) Stream~List~Message~~
        +deleteExpired(DateTime now) Future~void~
    }

    Chat "1" *-- "0..*" Message : messages
    ChatService ..> Chat
```

`Chat.computeDeleteAt()` returns 10 to 15 days after the later of the seller's move-out and the buyer's move-in (U7).
