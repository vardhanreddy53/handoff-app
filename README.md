# Handoff

**Team:** Sai Vardhan Reddy Pathuri, Sai Dheekshit Reddy Antham
**Course:** Mobile Application Development, Northeastern University

# Software Requirements Specification

## 1. Purpose

### 1.1 Definitions

These terms have a specific meaning in Handoff.

| Term | Meaning |
|---|---|
| Handoff | The transfer of furniture and household items from students moving out of an apartment building to students moving into the same building. |
| Address | An apartment building, identified by its street address in a standard format. An address holds one or more units. |
| Unit | One apartment inside an address, such as Unit 2. Roommates moving out of the same apartment list their items in the same unit. |
| Outgoing tenant (seller) | A student moving out of a unit who lists items to leave behind. |
| Incoming tenant (buyer) | A student moving into any unit at an address, who can browse and request items from every unit at that address. |
| Item (listing) | One thing offered for sale or for free, with photos, a title, a category, a condition, a description, and a price set by the seller. |
| Request | A buyer's interest in an item, either to buy at the listed price or to offer a different price. |
| Counter | A seller's reply to an offer with a different price. |
| Accept | The seller choosing one request. The item is then hidden from everyone except the seller and that buyer. |
| Next in line | The other requests on an accepted item, which wait in case the accepted deal falls through. |
| Confirmation window | The 24 hours a buyer has to confirm an accepted request before the next person in line is offered the item. |
| Advance (token) | A payment the seller asks for when accepting a request, from $0 up to the full price, which shows the buyer is serious. It is paid outside the app. |
| Sold | The state an item reaches when the seller confirms they received the advance. |
| Balance | The agreed price minus the advance, paid after the move-in check. |
| My items | The buyer's list of items bought, grouped by seller and unit, and the seller's list of sold and unsold items with their requests. |
| Pickup | Collecting an item from another unit in the same building, at a day and time the buyer and seller agree on. |
| Move-in check | The buyer's check on move-in day that each item is present and matches the seller's photos. |
| Expiry | The removal of unsold items on the seller's move-out date. |
| Turnover date | The day a lease ends and the next begins. In Boston, about 70% of leases turn over on September 1. |

### 1.2 Background

Boston's lease cycle concentrates most apartment turnovers onto a single day, September 1. Outgoing tenants have a few days to get rid of beds, desks, and AC units, and much of it ends up on the curb. Incoming tenants, many of them international students who arrive without a car or local contacts, walk into an empty room and have to buy and transport everything again during the most expensive and congested week of the year.

The people who could solve each other's problem live at the same address and move on the same day, but they rarely meet. Existing marketplaces such as Facebook Marketplace, OfferUp, and campus-only apps match buyers and sellers by location or by school, so every sale still needs listing, negotiating, scheduling, and moving items across the city. Managed resellers such as Move Loot tried to solve this with warehouses and trucks and shut down under those costs.

Handoff matches people by address and move date instead. Students moving out list what they are leaving, and students moving into any unit at the same address can see and request those items before they arrive, even from abroad. Items either stay in the room or are carried within the building, so there is no truck or storage. Every account is verified with a @northeastern.edu email, and all payments are made directly between students outside the app.

## 2. Overall Description

### 2.1 User Characteristics

**Technical background:** Comfortable with smartphones and common apps such as Instagram, WhatsApp, Venmo, and Facebook Marketplace. No special technical knowledge is required.

**Primary users:**

- **Outgoing tenants:** Graduating or relocating Northeastern students who need to clear out a room in a few days and would rather recover some money than haul items to the curb.
- **Incoming tenants:** Northeastern students, many of them international, who sign a lease before arriving in Boston and want a furnished room on day one without a car.
- **Roommates and co-op students:** Several students moving out of one apartment at once, and students rotating in and out mid-year around co-op cycles (January and July).

**Context of use:** Most outgoing activity happens in the two to four weeks before move-out. Most incoming activity happens remotely, often from another time zone, and on a phone rather than a laptop. Some users are moving out of one apartment and into another at the same time.

**Findings from our wireframe user study:** Many incoming users are non-native English speakers. Our non-technical participant was stopped by unfamiliar words such as "claim," "sign off," and "token," and trusted AI-filled fields without checking them. Our technical participant focused on edge cases such as signing in from a laptop and buildings with two street numbers. The design therefore uses short, plain words and asks users to confirm anything the app fills in for them.

### 2.2 User Stories



**US-1 (MVP)** As a Northeastern student, I want to sign in with my @northeastern.edu email so that other users know I'm a real student.
- Only emails ending in @northeastern.edu are accepted, and any other email shows an error right away.
- A one-time sign-in link is sent to my email and expires after 15 minutes. I can't browse, list, or request items until my email is verified.
- After signing in, Home shows every handoff I'm part of, including moving out of one place and into another.
- I can edit my name and photo, sign out, or delete my account.

**US-2 (MVP)** As an outgoing tenant, I want to enter my address and unit the way my lease writes them so that my roommates and I end up on the same unit.
- The street address uses autocomplete so it is saved in one standard format.
- "Apt #2," "Unit 2," "#2," and "2" are all saved as the same unit, and the form shows the saved value ("Saved as Unit 2").
- If the address or unit already exists, I'm added to it. If not, it's created.
- Each item shows who listed it, and only that person can edit or remove it.

**US-3 (MVP)** As an outgoing tenant, I want to photograph an item and have the app draft its listing so that listing my whole room takes minutes.
- I can add up to five photos from the camera or my gallery.
- The app drafts the title, category, and description, and highlights each field until I confirm or edit it. Fields it is unsure about are marked "Not sure."
- If the app can't recognize the item, my photos are kept and I can fill in the details myself.
- I set the price or mark the item free. The app never suggests a price.
- I can edit, reprice, or remove the item until it is sold.

**US-4 (MVP)** As an incoming tenant, I want to see what everyone in my new building is leaving so that I can furnish my room before I arrive, without a car.
- I see items from every unit at my address, filtered by unit and sorted by price.
- Each item is tagged "Your unit" or with its unit number, so I know what stays in my room and what needs carrying.
- Each item shows its photos, condition, price, and the seller's verified status.
- Items accepted or sold for someone else are hidden, and I can report a listing that doesn't match its photos.

**US-5 (MVP)** As an incoming tenant, I want to buy an item at the listed price or offer a different price so that I can negotiate before I arrive.
- Before sending, I see that the seller will see my name and the unit I'm moving into, but not my phone or email.
- My request stays open until the item is sold, the listing expires, or I withdraw it.
- I get an alert when the seller counters or accepts, and I have 24 hours to confirm or pass on an accepted request.

**US-6 (MVP)** As an outgoing tenant, I want to compare every request and ask for an advance so that I sell to a serious buyer.
- I see each requester's name and the unit they're moving into, and I can wait for more requests, counter, or accept one.
- Accepting hides the item from others, and the other requests wait in line in case the deal falls through.
- I set an advance from $0 up to the full price. Confirming that I received it marks the item sold.
- I'm reminded 3 days before my move-out date, and unsold items expire on that date.
- The app never processes, holds, or refunds money.

**US-7 (MVP)** As an incoming tenant, I want to check my items against the seller's photos on move-in day so that I only pay for what's actually there.
- My items shows everything I bought, grouped by seller and unit, with the advance paid and the balance due.
- For each item I mark "Here" and "Matches photos," with the seller's photo next to mine.
- If an item is missing, my balance is recalculated and the seller is notified.
- I mark the balance paid, and the seller confirms it to complete the handoff.

**US-8 (Backlog)** As an incoming tenant, I want to message a seller inside the app so that I can ask questions and plan a pickup without sharing my number.
- Each item has a separate chat for each buyer.
- Phone numbers and emails stay hidden until one of us chooses to share them.
- Chats are deleted automatically 10 to 15 days after the later of the seller's move-out and the buyer's move-in.

### 2.3 App Workflow

**Part 1: Signing in and adding an address**

```mermaid
flowchart TD
    A([Open app]) --> B[Enter Northeastern email]
    B --> C{"Ends in @northeastern.edu?"}
    C -- No --> B
    C -- Yes --> D[Open one-time sign-in link]
    D --> E{Verified?}
    E -- No --> B
    E -- Yes --> F[Home: all my handoffs]
    F --> G{Start a handoff as}
    G -- Moving out --> H[Enter address, unit, and move-out date]
    G -- Moving in --> I[Enter address, unit, and move-in date]
    H --> J{Address exists?}
    I --> J
    J -- No --> K[Create address]
    J -- Yes --> L{Unit exists?}
    K --> L
    L -- No --> M[Create unit]
    L -- Yes --> N[Add user to unit]
    M --> N
    N --> O{Role}
    O -- Moving out --> P([Go to Part 2: Listing items])
    O -- Moving in --> Q([Go to Part 3: Requesting through move-in])
```

**Part 2: Listing items (outgoing tenant)**

```mermaid
flowchart TD
    A([Add item]) --> B[Take or choose up to 5 photos]
    B --> C[Image recognition drafts title, category, and description]
    C --> D{Recognized?}
    D -- No --> E[Enter details by hand]
    D -- Yes --> F[Confirm or edit each drafted field]
    E --> G[Pick condition and set a price or mark free]
    F --> G
    G --> H[Publish item]
    H --> I{More items?}
    I -- Yes --> A
    I -- No --> J([Wait for requests])
```

**Part 3: Requesting through move-in**

```mermaid
flowchart TD
    A([Browse items from every unit at my address]) --> B[Open an item]
    B --> C[Buy at listed price or offer a price]
    C --> D{Seller response}
    D -- Counter --> C
    D -- Wait for more requests --> D
    D -- Move-out date passes --> X([Unsold item expires, seller and requesters notified])
    D -- Accept and set advance --> E[Item hidden from others, other requests wait in line]
    E --> F{Buyer confirms within 24 hours?}
    F -- "No, or passes" --> G[Next in line notified, item visible again]
    G --> D
    F -- Yes --> H[Buyer pays advance outside the app and marks it sent]
    H --> I{Seller received advance?}
    I -- No --> H
    I -- Yes --> J[Item marked sold and added to buyer's list]
    J --> K[Move-in day: check each item against seller's photos]
    K --> L[Balance recalculated for missing items]
    L --> M[Buyer pays balance outside the app and marks it paid]
    M --> N[Seller confirms receipt]
    N --> O([Handoff complete])
```

### 2.4 Hi-Fi Wireframes

The hi-fi wireframes are created using Figma. 

| Screen | Wireframe | What it shows | Changed based on feedback |
|---|---|---|---|
| 1. Sign in | <img src="img/wireframes/1.jpeg" width="180"> | Northeastern email and a one-time sign-in link | One sign-in for new and returning users (instructor). Error for non-Northeastern emails (team review). |
| 2. Home | <img src="img/wireframes/2.jpeg" width="180"> | Every handoff the user is part of, with a summary and expiry warning | Returning users land here with access to their account (instructor). Moving out and moving in on one account. |
| 3. Add address | <img src="img/wireframes/3.jpeg" width="180"> | Address, unit, and move date, with every unit at the address | Building, unit, and date merged into one form for both roles (instructor). "Saved as Unit 2" shows unit formats match (team review). |
| 4. Review AI draft | <img src="img/wireframes/4.jpeg" width="180"> | Drafted title and category, condition, and price | Yellow fields and "Not sure" badges (team review). "Looks right" button to confirm a field (user study). |
| 5. Browse | <img src="img/wireframes/5.jpeg" width="180"> | Every item at the address, filtered by unit and sorted by price | Unit filters and "Your unit" tags (team review). Sorting by price and the tab bar pinned to the bottom (instructor). |
| 6. Item detail | <img src="img/wireframes/6.jpeg" width="180"> | Photos, condition, seller status, and request buttons | "Buy" and "Offer a price" replace "Claim" (team review). Note on what the seller sees (team review). |
| 7. Requests | <img src="img/wireframes/7.jpeg" width="180"> | Every request with name, unit, and amount | Requests stay open with no timer. Sorting requests (user study). |
| 8. Send an advance | <img src="img/wireframes/8.jpeg" width="180"> | Agreed price, the advance the seller asked for, and the balance | Seller sets the advance (user study). "Advance (token)" explained in plain words (team review). Deadline in Boston and local time, and "Pass on this item" with no penalty (user study). |
| 9. My items | <img src="img/wireframes/9.jpeg" width="180"> | Items bought, grouped by seller and unit, and the balance due | Replaces the shared checklist (instructor). Pickup time for items in other units (user study). |

## 3. Requirements

Each requirement is marked **MVP** (critical for the minimum viable product) or **Backlog** (saved for a future release). The Story column links each requirement to the user stories in Section 2.2. In-app payments, delivery or moving services, storage, and exporting unclaimed items to other marketplaces are out of scope.

### 3.1 Functional Requirements

| ID | Requirement | Description | Priority | Story |
|---|---|---|---|---|
| FR-1 | Northeastern sign-in | Users sign in only with a verified @northeastern.edu email through a one-time link. | MVP | US-1 |
| FR-2 | Sign-in code | A 6-digit code lets users finish signing in on another device. | Backlog | US-1 |
| FR-3 | Home | Shows every handoff a user is part of, including moving out and moving in at the same time. | MVP | US-1 |
| FR-4 | Profile | Users can edit their name and photo, sign out, and delete their account. | MVP | US-1 |
| FR-5 | Address matching | Addresses and unit numbers are saved in one standard format, and existing ones are reused. | MVP | US-2 |
| FR-6 | Shared units | Roommates list items in the same unit, and only the person who listed an item can edit it. | MVP | US-2 |
| FR-7 | Building aliases | A building with two street numbers is treated as one address. | Backlog | US-2 |
| FR-8 | Photo capture | Sellers add up to five photos per item from the camera or gallery. | MVP | US-3 |
| FR-9 | AI listing draft | Image recognition drafts the title, category, and description, and the seller confirms each field or enters details by hand. | MVP | US-3 |
| FR-10 | Seller pricing | Sellers set every price or mark an item free. The app never suggests a price. | MVP | US-3 |
| FR-11 | Listing management | Sellers can edit, reprice, or remove an item until it is sold. | MVP | US-3 |
| FR-12 | Photo requests | Buyers can ask a seller for more photos. | Backlog | US-4 |
| FR-13 | Building-wide browsing | Buyers see items from every unit at their address, filtered by unit and sorted by price. | MVP | US-4 |
| FR-14 | Item details | Each item shows its photos, condition, price, unit, and the seller's verified status. | MVP | US-4 |
| FR-15 | Requests | Buyers buy at the listed price or offer a different price. Requests stay open until resolved. | MVP | US-5 |
| FR-16 | Request review | Sellers see each requester's name and unit, can counter, and can wait for more requests. | MVP | US-6 |
| FR-17 | Request sorting | Sellers can sort requests by price, unit, or newest. | Backlog | US-6 |
| FR-18 | Accept and queue | An accepted item is hidden from others, and the other requests wait in line. | MVP | US-6 |
| FR-19 | Next-in-line view | Sellers see who is next in line under an accepted item. | Backlog | US-6 |
| FR-20 | Confirmation window | Buyers confirm an accepted request within 24 hours or pass it to the next person. | MVP | US-5 |
| FR-21 | Advance | The seller sets an advance from $0 to the full price, and confirming it marks the item sold. | MVP | US-6 |
| FR-22 | No in-app payments | The app never processes, holds, or refunds payments. | MVP | US-6 |
| FR-23 | My items | Buyers see items bought and the balance due. Sellers see sold and unsold items with requests. | MVP | US-6, US-7 |
| FR-24 | Pickup scheduling | Buyers and sellers record a pickup time for items in other units. | Backlog | US-7 |
| FR-25 | Expiry | Unsold items expire on the seller's move-out date, with a reminder 3 days before. | MVP | US-6 |
| FR-26 | Move-in check | Buyers check each item against the seller's photos, and the balance is recalculated for missing items. | MVP | US-7 |
| FR-27 | Move-in undo | Buyers can undo a move-in confirmation within 24 hours. | Backlog | US-7 |
| FR-28 | Closing the handoff | The buyer marks the balance paid and the seller confirms it. | MVP | US-7 |
| FR-29 | Payment shortcuts | Venmo and Zelle open with the amount filled in. | Backlog | US-7 |
| FR-30 | Notifications | Push alerts for every change on a user's handoffs, each with an action. | MVP | US-5, US-6 |
| FR-31 | Listing reports | Users report a listing, and it is hidden until reviewed. | MVP | US-4 |
| FR-32 | User reports | Users report another user from their profile. | Backlog | US-4 |
| FR-33 | Reliability record | Profiles show completed handoffs and cancellations. | Backlog | US-6 |
| FR-34 | Help | A help section explains each step of a handoff. | MVP | None |
| FR-35 | Ads | Banner ads appear only on Browse and My items. | MVP | None |
| FR-36 | In-app chat | A temporary chat for each item and buyer, with contact details hidden until shared. | Backlog | US-8 |
| FR-37 | Localization | The app can be shown in languages other than English. | Backlog | None |

### 3.2 Non-Functional Requirements

| ID | Requirement | Description | Priority |
|---|---|---|---|
| NFR-1 | Performance | Drafts appear within 5 seconds, Home opens within 3 seconds, and updates reach the other user within 5 seconds. | MVP |
| NFR-2 | Recognition accuracy | Image recognition identifies the right category for at least 80% of common furniture photos. | MVP |
| NFR-3 | Privacy | Unit numbers, contact details, and requester information are shown only to the people involved. | MVP |
| NFR-4 | Security | Data is transmitted securely, and no payment card or bank information is stored. | MVP |
| NFR-5 | Usability | A first-time seller can add an address and publish an item in under 3 minutes. | MVP |
| NFR-6 | Accessibility | Screen-reader labels throughout, and text contrast that meets WCAG 2.1 AA. | MVP |
| NFR-7 | Plain language | Short, simple words that non-native English speakers can understand. | MVP |
| NFR-8 | Time zones | Deadlines and dates are shown in local time and Boston time. | MVP |
| NFR-9 | Compatibility | Built with Flutter, the course's mobile platform, for iOS and Android. | MVP |
| NFR-10 | Error recovery | Failed uploads or syncs show a retry option without losing what the user entered. | MVP |
| NFR-11 | Offline access | My items and the move-in check work without a connection and sync later. | Backlog |
| NFR-12 | Reliability | The app runs without crashing in at least 99% of sessions. | Backlog |
| NFR-13 | Scalability | Supports at least 1,000 concurrent users during the week before September 1. | Backlog |
| NFR-14 | Extensibility | Another university's email domain can be added through configuration. | Backlog |

## 4. Gantt Chart (Draft)

```mermaid
gantt
    title Handoff Project Plan (Draft)
    dateFormat YYYY-MM-DD
    axisFormat %b %d

    section Planning and design
    Project proposal                      :done, d1, 2026-09-28, 2026-10-06
    Draft SRS                             :done, d2, 2026-10-07, 2026-10-19
    Low and medium-fidelity wireframes    :done, d3, 2026-10-07, 2026-10-20
    Wireframe user study                  :done, d4, 2026-10-19, 2026-10-22
    Hi-fi wireframes and final SRS        :active, d5, 2026-10-23, 2026-10-30

    section Setup
    MVP scope review with instructor      :s1, 2026-10-30, 3d
    Flutter project and repository setup  :s2, after s1, 3d
    Backend and services decision         :s3, after s1, 4d

    section Sprint 1
    Sign-in and verification              :a1, 2026-11-06, 5d
    Home and profile                      :a2, after a1, 3d
    Address and unit matching             :a3, 2026-11-09, 6d

    section Sprint 2
    Photo capture and image recognition   :b1, 2026-11-16, 5d
    Review, publish, and edit listings    :b2, after b1, 3d
    My items selling list                 :b3, 2026-11-20, 4d

    section Sprint 3
    Browse and item detail                :c1, 2026-11-24, 4d
    Requests, counters, accept, and queue :c3, after c1, 5d

    section Sprint 4
    Advance and marking sold              :e1, 2026-12-01, 3d
    My items buying list and expiry       :e2, 2026-12-01, 4d
    Move-in check and paying the balance  :e3, after e1, 3d
    Alerts, reporting, help, and ads      :e4, 2026-12-03, 4d

    section Testing and pitch
    Testing and bug fixes                 :t1, 2026-12-06, 4d
    Usability test with a clickable build :t2, 2026-12-07, 3d
    Pitch deck and demo                   :t3, 2026-12-08, 3d
    Final pitch                           :milestone, m1, 2026-12-11, 0d

    section Future release
    In-app chat                           :f1, 2027-01-11, 14d
    Other backlog features                :f2, 2027-01-11, 21d
```
## 4. Class Diagram 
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
