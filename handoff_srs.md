# Handoff: Software Requirements Specification

**Team:** Sai Vardhan Reddy Pathuri, Sai Dheekshit Reddy Antham\
**Course:** Mobile Application Development, Northeastern University\
**Version:** 1.0 (final) · **Date:** December 14, 2026

## Contents

1. [Purpose](#1-purpose)
   - [1.1 Definitions](#11-definitions)
   - [1.2 Background](#12-background)
2. [Overall Description](#2-overall-description)
   - [2.1 User Characteristics](#21-user-characteristics)
   - [2.2 User Stories](#22-user-stories)
   - [2.3 Wireframes](#23-wireframes)
   - [2.4 App Workflow](#24-app-workflow)
   - [2.5 Class Diagram](#25-class-diagram)
3. [Requirements](#3-requirements)
   - [3.1 Functional Requirements](#31-functional-requirements)
   - [3.2 Non-Functional Requirements](#32-non-functional-requirements)
4. [Gantt Chart](#4-gantt-chart)
5. [Project Backlog](#5-project-backlog)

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
| Next in line | The other requests on an accepted item, which wait in case the accepted deal falls through. If it does, the item reopens and their requests are open again. |
| Confirmation window | The 24 hours after the seller accepts a request, in which the buyer confirms by paying the advance and marking it sent (or simply confirms if the advance is $0). The window ends at the seller's move-out time instead if that comes first. If the buyer passes or the window runs out, the item reopens to everyone at the address, unless the seller has moved out, in which case it expires. |
| Advance | A payment the seller asks for when accepting a request, from $0 up to the full price, which shows the buyer is serious. It is paid outside the app, and the buyer can ask the seller to change it. The app always says "advance" and never "token," because the user study found "token" confusing (NFR-7). |
| Sold | The state an item reaches when the seller confirms they received the advance, or as soon as the buyer confirms if the advance is $0. |
| Cancel | The buyer or the seller ending a deal before the handoff is complete. The item reopens if it hasn't expired. Any money already paid is settled between the two students, not by the app. |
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

Each story follows the format "As a [role], I want [action] so that [benefit]," with acceptance criteria listed under it. All eight stories are **MVP**, needed for the minimum viable product. Parts of them saved for a future release are listed as **Backlog** requirements in Section 3 and ranked in Section 5.

**US-1 (MVP)** As a Northeastern student, I want to sign in with my @northeastern.edu email so that other users know I'm a real student.
- Only emails ending in @northeastern.edu are accepted, and any other email shows an error right away.
- A one-time sign-in link is sent to my email and expires after 15 minutes. There is no password.
- If I open the email on another device, I can type the 6-digit code from the email on my phone instead.
- I can't browse, list, or request items until my email is verified.
- After my first sign-in, I set a display name, and I can add a phone number. My phone number stays hidden.
- After signing in, Home shows every handoff I'm part of, including moving out of one place and into another.
- From Profile I can edit my name and phone, choose how the app looks (follow my phone, light, or dark), see my past handoffs in History, sign out, or delete my account.

**US-2 (MVP)** As an outgoing tenant, I want to enter my address and unit the way my lease writes them so that my roommates and I end up on the same unit.
- The street address uses autocomplete so it is saved in one standard format.
- "Apt #2," "Unit 2," "#2," and "2" are all saved as the same unit, and the form shows the saved value ("Saved as Unit 2").
- When moving out, I enter my move-out date and time in Boston time. Unsold items expire at that time (FR-25), and buyers must confirm before it (FR-20).
- If the address or unit already exists, I'm added to it. If not, it's created.
- Each item shows who listed it, and only that person can edit or remove it.

**US-3 (MVP)** As an outgoing tenant, I want to photograph an item and have the app draft its listing so that listing my whole room takes minutes.
- I can add up to five photos from the camera or my gallery.
- The app drafts the title, category, and description, and highlights each field until I confirm or edit it. Fields it is unsure about are marked "Not sure."
- If the app can't recognize the item, my photos are kept and I can fill in the details myself.
- If no category fits, I pick "Other" and type what the item is, such as "Bike."
- I set the price or mark the item free. The app never suggests a price.
- I can edit, reprice, or remove the item until it is sold.

**US-4 (MVP)** As an incoming tenant, I want to see what everyone in my new building is leaving so that I can furnish my room before I arrive, without a car.
- I see items from every unit at my address, filtered by unit, and I can search them by keyword.
- I choose how items are sorted (price, date listed, move-out date, or unit) and in which order, and the app can remember my choice.
- Each item is tagged "Your unit" or with its unit number, so I know what stays in my room and what needs carrying.
- Each item shows its photos, condition, price, and seller, and I can ask the seller for more photos.
- I can switch to a map that shows my building, how far it is from Northeastern's Boston campus, and how many items each unit has.
- Items accepted or sold for someone else are hidden, and I can report a listing that doesn't match its photos.

**US-5 (MVP)** As an incoming tenant, I want to buy an item at the listed price or offer a different price so that I can negotiate before I arrive.
- Before sending, I see that the seller will see my name and the unit I'm moving into, but not my phone or email.
- My request stays open until the item is sold, the listing expires, or I withdraw it.
- My items shows when the seller counters or accepts my request, and the deadline to confirm.
- I can ask the seller to change the advance they set.
- I have 24 hours, or until the seller's move-out time if that comes first, to confirm an accepted request by paying the advance outside the app and marking it sent, or to pass on it with no penalty. If the advance is $0, confirming marks the item sold right away.
- I can cancel a deal before the handoff is complete. Any money already paid is settled between me and the seller.

**US-6 (MVP)** As an outgoing tenant, I want to compare every request and ask for an advance so that I sell to a serious buyer.
- I see each requester's name and the unit they're moving into, I can sort requests by amount, newest, or unit, and I can wait for more requests, counter, or accept one.
- Accepting hides the item from others, and the other requests wait in line in case the deal falls through. I can see who is next in line.
- If the buyer passes, doesn't confirm within 24 hours, or either of us cancels, the item reopens and the requests in line are open again.
- I set an advance from $0 up to the full price, and I can change it if the buyer asks. Confirming that I received it marks the item sold.
- In the 3 days before my move-out date, Home warns me that unsold items will expire, and they expire on that date.
- The app never processes, holds, or refunds money.

**US-7 (MVP)** As an incoming tenant, I want to check my items against the seller's photos on move-in day so that I only pay for what's actually there.
- My items shows everything I bought, grouped by seller and unit, with the advance paid and the balance due.
- For each item I mark "Here" and "Matches photos," with the seller's photo next to mine.
- If an item is missing, my balance is recalculated and the seller sees it on the balance. If an item is here but doesn't match the photos, the seller sees that too but the balance doesn't change; any price change is agreed between us outside the app.
- I mark the balance paid, and the seller confirms it to complete the handoff.
- If a deal is cancelled after my check and I haven't paid yet, that item comes off my balance.

**US-8 (MVP)** As an incoming tenant, I want to message a seller inside the app so that I can ask questions and plan a pickup without sharing my number.
- I can message the seller from the item page, before or after sending a request.
- Each item has a separate chat for each buyer.
- Phone numbers and emails stay hidden until one of us taps "Share my number."
- Chats are deleted automatically 10 to 15 days after the later of the seller's move-out and the buyer's move-in, and the deletion date is shown at the top of the chat.

### 2.3 Wireframes

The hi-fi wireframes are kept in a separate document: [handoff_wireframes.pdf](handoff_wireframes.pdf). It has 15 screens in the light theme and dark versions of six of them (D01, D05, D06, D09, D12, D14), which show that both themes use the same layout (NFR-6).

| # | Screen | What it shows | Requirements |
|---|---|---|---|
| 01 | Sign in | The Northeastern email field, "Email me a sign-in link" for new and returning users, and "How Handoff works." | FR-1, FR-34 |
| 02 | Home | Every handoff the user is part of with its counts, the warning that unsold items expire soon, and buttons to start moving out or moving in. | FR-3, FR-25 |
| 03 | Add address | The street address with autocomplete, the unit as written on the lease ("Saved as Unit 2"), the move date, and the items already at the address. | FR-5, FR-6 |
| 04 | Review AI draft | The title, category, and description the AI filled in, each confirmed with "Looks right" or marked "Not sure," plus the condition and a price or Free. | FR-9, FR-10 |
| 05 | Browse | Items from every unit at the address, with search, unit filters, sorting, and a "Your unit" tag. | FR-13, FR-17, FR-41 |
| 06 | Item detail | Photos, price, condition, unit, and seller, with "Message," "More photos," "Offer a price," "Buy," and the report flag. | FR-12, FR-14, FR-15, FR-31 |
| 07 | Requests | Every request on an item with the buyer's name and unit, sorted by offer, with Message, Counter, and Accept. | FR-16, FR-17, FR-18 |
| 08 | Send an advance | The deadline in Boston and local time, the advance and balance, "Ask to change," how the buyer paid, "I've sent," and "Pass on this item." | FR-20, FR-21, FR-22, NFR-8 |
| 09 | My items | The buyer's items grouped by seller and unit, the total due at move-in, and "Start move-in check." | FR-23, FR-26 |
| 10 | Enter code | The 6-digit code from the email, to finish signing in on another device. | FR-2 |
| 11 | Complete profile | The display name, verified email, and optional phone, after the first sign-in. | FR-38 |
| 12 | Chat | One chat per item and buyer, its deletion date, a note when new photos are added, and "Share my number." | FR-12, FR-36 |
| 13 | Sort items | The sort field and order, and "Remember my choice." | FR-17 |
| 14 | Map view | The building on a map, its distance to Northeastern's Boston campus, the items in each unit, and directions. | FR-40 |
| 15 | History | Past handoffs with each item bought, sold, or expired, its amount, and how it ended. | FR-39 |

**Backlog elements in the wireframes.** Three elements belong to Backlog requirements (Section 5) and are not in the MVP app:

- **Alerts tab:** the wireframes' bottom bar has five tabs, including Alerts. The app has four (Home, Browse, My items, Profile) until notifications are built (FR-30).
- **Push alerts switch:** on Complete profile (11). It comes with notifications (FR-30).
- **Add a photo:** on Complete profile (11). It comes with profile photos (FR-43).

A few labels also changed slightly while the app was built. For example, the map shows the distance in miles instead of walking time, and the sort sheet's button says "Apply" instead of "Show 10 items."

**Screens without a wireframe.** These screens follow the same design and the App Workflow (Section 2.4): adding photos, the item not being recognized, the seller's page for an item, buying or offering a price, accepting a request and setting the advance, the buyer's page after acceptance, the seller confirming the advance, the chat list, the move-in check, paying and confirming the balance, Profile, Edit profile, Help, and reporting a listing.

### 2.4 App Workflow

**Part 1: Signing in and adding an address**

```mermaid
flowchart TD
    A([Open app]) --> B[Enter Northeastern email]
    B --> C{"Ends in @northeastern.edu?"}
    C -- No --> B
    C -- Yes --> D{Email opened on this phone?}
    D -- Yes --> D1[Open one-time sign-in link]
    D -- No --> D2[Type 6-digit code from the email]
    D1 --> E{Verified?}
    D2 --> E
    E -- No --> B
    E -- Yes --> P0{First sign-in?}
    P0 -- Yes --> P1[Complete profile: name and optional phone]
    P0 -- No --> F[Home: all my handoffs]
    P1 --> F
    F --> G{Start a handoff as}
    G -- Moving out --> H[Enter address, unit, and move-out date and time]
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
    A([Browse items from every unit at my address, as a list or on a map, sorted my way]) --> B[Open an item and optionally chat with the seller]
    B --> C[Buy at listed price or offer a price]
    C --> D{Seller response}
    D -- Counter --> C
    D -- Wait for more requests --> D
    D -- Move-out date passes --> X([Unsold item expires and its requests close])
    D -- Accept and set advance --> E[Item hidden from others, other requests wait in line]
    E -- Buyer asks to change advance --> E1[Seller updates the advance]
    E1 --> E
    E --> F{"Before the deadline (24 hours, or the seller's move-out if sooner), buyer pays the advance outside the app and marks it sent?"}
    F -- "No, passes, or time runs out" --> G[Item reopens, requests in line open again]
    F -- "Time runs out at the seller's move-out" --> X
    G --> D
    F -- Yes --> Z{Advance is $0?}
    Z -- Yes --> J
    Z -- No --> I{Seller received advance?}
    I -- No --> H[Buyer checks and resends]
    H --> I
    I -- Yes --> J[Item marked sold and added to buyer's list]
    J -- Either side cancels --> G
    J --> K[Move-in day: check each item against seller's photos]
    K --> L[Balance recalculated for missing items; mismatches shown to the seller]
    L --> M[Buyer pays balance outside the app and marks it paid]
    M --> N[Seller confirms receipt]
    N --> O([Handoff complete, added to History])
```

### 2.5 Class Diagram

The full class diagram is kept in a separate document: [class_diagram.md](class_diagram.md). It models the MVP requirements, matches the code in `lib/`, and has nine parts: an overview; accounts, addresses, and handoffs; listings; requests, deals, and advances; move-in check, balance payment, and history; chat; safety; repositories; and services, including the Cloud Functions. Backlog features (Section 5) are left out.

The overview below shows how the main entities connect. Fields, methods, and the rules each class enforces are in the full diagram.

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

The app is built in layers:

- **Entities**, such as `Item`, `Request`, and `Deal`, hold their own state changes. For example, `Request.accept()` marks a request accepted and links it to its deal.
- **Services**, such as `ListingService`, `RequestService`, and `DealService`, carry out each step of a handoff by coordinating entities and repositories.
- **Repositories** are interfaces with Firebase implementations, so screens never talk to Firebase directly and every layer can be unit-tested with Mockito mocks (NFR-15).
- **Cloud Functions** run the work that must happen on time or that the app isn't allowed to do, such as expiring listings, timing out unconfirmed deals, and deleting old chats.

## 3. Requirements

Each requirement is marked **MVP** (critical for the minimum viable product) or **Backlog** (saved for a future release). Backlog requirements are ranked and planned in Section 5. The Story column links each requirement to the user stories in Section 2.2. In-app payments, resolving disputes over money or item condition, delivery or moving services, storage, and exporting unclaimed items to other marketplaces are out of scope.

### 3.1 Functional Requirements

| ID | Requirement | Description | Priority | Story |
|---|---|---|---|---|
| FR-1 | Email-link sign-in | The system shall sign users in without a password through a one-time link emailed to a @northeastern.edu address. | MVP | US-1 |
| FR-2 | Sign-in code | The system shall include a 6-digit code in the sign-in email so that users can finish signing in on another device. | MVP | US-1 |
| FR-3 | Home | The system shall show every handoff a user is part of, including moving out and moving in at the same time. | MVP | US-1 |
| FR-4 | Profile | The system shall let users edit their name and phone, choose the app's appearance (follow the phone, light, or dark), open History, sign out, and delete their account. | MVP | US-1 |
| FR-5 | Address matching | The system shall save addresses and unit numbers in one standard format and reuse existing ones. | MVP | US-2 |
| FR-6 | Shared units | The system shall let roommates list items in the same unit and let only the person who listed an item edit it. | MVP | US-2 |
| FR-7 | Building aliases | The system shall treat a building with two street numbers as one address. | Backlog | US-2 |
| FR-8 | Photo capture | The system shall let sellers add up to five photos per item from the camera or gallery. | MVP | US-3 |
| FR-9 | AI listing draft | The system shall draft the title, category, and description from the photos, and the seller shall confirm each field or enter details by hand. If no category fits, the seller shall pick "Other" and type what the item is. | MVP | US-3 |
| FR-10 | Seller pricing | The system shall require sellers to set every price or mark an item free, and shall never suggest a price. | MVP | US-3 |
| FR-11 | Listing management | The system shall let sellers edit, reprice, or remove an item until it is sold. | MVP | US-3 |
| FR-12 | Photo requests | The system shall let buyers ask a seller for more photos, show the request to the seller on the item, and show the buyer the new photos when they are added. | MVP | US-4 |
| FR-13 | Building-wide browsing | The system shall show buyers items from every unit at their address, filtered by unit. | MVP | US-4 |
| FR-14 | Item details | The system shall show each item's photos, condition, price, unit, and seller. | MVP | US-4 |
| FR-15 | Requests | The system shall let buyers buy at the listed price or offer a different price, and keep requests open until resolved. | MVP | US-5 |
| FR-16 | Request review | The system shall show sellers each requester's name and unit, and let them counter or wait for more requests. | MVP | US-6 |
| FR-17 | Custom sorting | The system shall let users choose the sort field and order, and remember the choice: on Browse by price, date listed, move-out date, or unit; on Requests by amount, newest, or unit. | MVP | US-4, US-6 |
| FR-18 | Accept and queue | The system shall hide an accepted item from others and keep the other requests in line. | MVP | US-6 |
| FR-19 | Next-in-line view | The system shall show sellers who is next in line under an accepted item. | MVP | US-6 |
| FR-20 | Confirmation window | The system shall give buyers 24 hours after acceptance to confirm by marking the advance sent, or by confirming a $0 advance. The window shall end at the seller's move-out time if that comes first. If the buyer passes or the window ends, the system shall reopen the item to everyone at the address and reopen the requests in line; if the window ended at the seller's move-out, the item shall expire instead (FR-25). | MVP | US-5, US-6 |
| FR-21 | Advance | The system shall let the seller set an advance from $0 to the full price when accepting, let the buyer ask to change it, and mark the item sold when the seller confirms receiving it, or immediately when the buyer confirms a $0 advance. The buyer records how they paid (Venmo, Zelle, or cash); these buttons only record the method and do not open any app (see FR-29). | MVP | US-5, US-6 |
| FR-22 | No in-app payments | The system shall never process, hold, or refund payments. | MVP | US-6 |
| FR-23 | My items | The system shall show buyers their items bought and balance due, and sellers their sold and unsold items with requests. | MVP | US-6, US-7 |
| FR-24 | Pickup scheduling | The system shall let buyers and sellers record a pickup time for items in other units. | Backlog | US-7 |
| FR-25 | Expiry | The system shall expire unsold items on the seller's move-out date and warn the seller on Home in the 3 days before. | MVP | US-6 |
| FR-26 | Move-in check | The system shall let buyers check each item against the seller's photos and recalculate the balance for missing items. Items that are present but don't match the photos shall be reported to the seller without changing the balance. | MVP | US-7 |
| FR-27 | Move-in undo | The system shall let buyers undo a move-in confirmation within 24 hours. | Backlog | US-7 |
| FR-28 | Closing the handoff | The system shall let the buyer mark the balance paid, recording how they paid (Venmo, Zelle, or cash), and let the seller confirm it. The payment-method buttons only record the method and do not open any app (see FR-29). When every balance is settled, the buyer's move-in is complete. A move-in with nothing left to pay is completed the day after the move-in date. | MVP | US-7 |
| FR-29 | Payment shortcuts | The system shall open Venmo or Zelle with the amount filled in. | Backlog | US-7 |
| FR-30 | Notifications | The system shall send push alerts for every change on a user's handoffs, each with an action, following the user's alert settings. | Backlog | US-5, US-6 |
| FR-31 | Listing reports | The system shall let users report a listing and hide it until it is reviewed. | MVP | US-4 |
| FR-32 | User reports | The system shall let users report another user from their profile. | Backlog | US-4 |
| FR-33 | Reliability record | The system shall show completed handoffs and cancellations on profiles. | Backlog | US-6 |
| FR-34 | Help | The system shall provide a help section that explains each step of a handoff. | MVP | None |
| FR-35 | Ads | The system shall show banner ads only on Browse and My items. | Backlog | None |
| FR-36 | In-app chat | The system shall provide a temporary chat for each item and buyer, with contact details hidden until a user taps "Share my number." | MVP | US-8 |
| FR-37 | Localization | The system shall support languages other than English. | Backlog | None |
| FR-38 | Profile setup | The system shall ask for a display name, and optionally a phone number, after a user's first sign-in. | MVP | US-1 |
| FR-39 | History | The system shall list a user's past handoffs with each item bought, sold, or expired, its amount, its date, and how it ended. | MVP | US-1 |
| FR-40 | Map view | The system shall show the address on a map with its distance to Northeastern's Boston campus and the number of items in each unit, and open directions. | MVP | US-4 |
| FR-41 | Search | The system shall let buyers search the items at their address by keyword in the title, category (including what the seller typed for "Other"), and description. | MVP | US-4 |
| FR-42 | Cancel a deal | The system shall let either the buyer or the seller cancel a deal before the handoff is complete, reopen the item and the requests in line if it hasn't expired, and show the other person that the deal was cancelled. If the deal is cancelled after the move-in check and the balance is not paid yet, the item shall come off the balance. The system shall not track or refund money already paid. | MVP | US-5, US-6 |
| FR-43 | Profile photo | The system shall let users add a photo to their profile during setup and from Profile. | Backlog | US-1 |

### 3.2 Non-Functional Requirements

| ID | Requirement | Description | Priority |
|---|---|---|---|
| NFR-1 | Performance | Drafts appear within 5 seconds, Home opens within 3 seconds, and updates reach the other user within 5 seconds. | MVP |
| NFR-2 | Recognition accuracy | Image recognition identifies the right category for at least 80% of common furniture photos. | MVP |
| NFR-3 | Privacy | Unit numbers, contact details, and requester information are shown only to the people involved. | MVP |
| NFR-4 | Security | Data is transmitted securely, and no payment card or bank information is stored. | MVP |
| NFR-5 | Usability | A first-time seller can add an address and publish an item in under 3 minutes. | MVP |
| NFR-6 | Accessibility | Every button, image, and input has a screen-reader label for TalkBack and VoiceOver. Text contrast meets WCAG 2.1 AA: at least 4.5:1 for normal text, and at least 3:1 for large text (18 pt, or 14 pt bold), icons, and other UI parts. The app has light and dark themes that follow the phone's setting, users can also pick light or dark in Profile, and both themes meet these ratios. Layouts still work with the system text size at 200%. Touch targets are at least 44 × 44 pt on iOS and 48 × 48 dp on Android. Color is never the only way information is shown. | MVP |
| NFR-7 | Plain language | Labels use one fixed set of words across the app (such as "Buy," "Offer a price," and "Advance"), and messages are short sentences that non-native English speakers can understand. | MVP |
| NFR-8 | Time zones | Deadlines and dates are shown in local time and Boston time. | MVP |
| NFR-9 | Compatibility | Built with Flutter, the course's mobile platform, for iOS and Android. Item recognition runs on the phone, which needs Android 11 or later. | MVP |
| NFR-10 | Error recovery | Failed uploads or syncs show a retry option without losing what the user entered. | MVP |
| NFR-11 | Offline access | My items and the move-in check work without a connection and sync later. | Backlog |
| NFR-12 | Reliability | The app runs without crashing in at least 99% of sessions. | Backlog |
| NFR-13 | Scalability | Supports at least 1,000 concurrent users during the week before September 1. | Backlog |
| NFR-14 | Extensibility | Sign-in is limited to @northeastern.edu at launch, and another university's email domain can be added through configuration without code changes. | Backlog |
| NFR-15 | Testability | Business logic has at least 70% line coverage, measured with `flutter test --coverage`. Unit tests use Mockito to mock services and data sources. | MVP |

## 4. Gantt Chart

Every task through the final pitch on December 11, 2026 is done. The future releases build the Backlog in the order ranked in Section 5: Release 1.1 covers ranks 1 to 4, and Release 1.2 covers ranks 5 to 9. Release 1.3 (ranks 10 to 14) is planned for summer 2027, before the next September 1 turnover, and is left off the chart so the semester's tasks stay readable.

```mermaid
gantt
    title Handoff Project Plan
    dateFormat YYYY-MM-DD
    axisFormat %b %d

    section Planning and design
    Project proposal                      :done, d1, 2026-09-28, 2026-10-06
    Draft SRS                             :done, d2, 2026-10-07, 2026-10-19
    Low and medium-fidelity wireframes    :done, d3, 2026-10-07, 2026-10-20
    Wireframe user study                  :done, d4, 2026-10-19, 2026-10-22
    Hi-fi wireframes and final SRS        :done, d5, 2026-10-23, 2026-10-30
    SRS and wireframe revisions           :done, d6, 2026-11-17, 2026-11-21

    section Setup
    MVP scope review with instructor      :done, s1, 2026-10-30, 3d
    Flutter project and repository setup  :done, s2, after s1, 3d
    Backend and services decision         :done, s3, after s1, 4d

    section Sprint 1
    Sign-in and verification              :done, a1, 2026-11-06, 5d
    Home and profile                      :done, a2, after a1, 3d
    Address and unit matching             :done, a3, 2026-11-09, 6d

    section Sprint 2
    Photo capture and image recognition   :done, b1, 2026-11-16, 5d
    Review, publish, and edit listings    :done, b2, after b1, 3d
    My items selling list                 :done, b3, 2026-11-20, 4d

    section Sprint 3
    Browse, search, and item detail       :done, c1, 2026-11-24, 4d
    Chat                                  :done, c2, 2026-11-24, 6d
    Requests, counters, accept, queue, cancel :done, c3, after c1, 5d

    section Sprint 4
    Advance and marking sold              :done, e1, 2026-12-01, 3d
    My items buying list and expiry       :done, e2, 2026-12-01, 4d
    Move-in check and paying the balance  :done, e3, after e1, 3d
    Reporting and help                    :done, e4, 2026-12-03, 4d
    Map view and History                  :done, e5, 2026-12-01, 4d

    section Refinements
    Appearance setting                    :done, r1, 2026-12-03, 1d
    Item recognition on the phone         :done, r2, 2026-12-03, 4d
    Other category and follow-up fixes    :done, r3, 2026-12-08, 7d

    section Testing and pitch
    Unit tests with Mockito and coverage  :done, t0, 2026-12-04, 4d
    Testing and bug fixes                 :done, t1, 2026-12-06, 4d
    Usability test with a clickable build :done, t2, 2026-12-07, 3d
    Pitch deck and demo                   :done, t3, 2026-12-08, 3d
    Final pitch                           :done, milestone, m1, 2026-12-11, 0d
    Final SRS, class diagram, and CI tests :done, t4, 2026-12-12, 3d

    section Future release
    Release 1.1, Backlog ranks 1 to 4     :f1, 2027-01-11, 21d
    Release 1.2, Backlog ranks 5 to 9     :f2, after f1, 21d
```

## 5. Project Backlog

The Backlog holds the requirements saved for a future release. They were left out of the MVP so the semester could deliver one complete handoff, from listing an item to closing the balance, and none of them blocks that flow today. Each item is ranked by how much it helps students around move-in and move-out, and the ranks set the order of the future releases in Section 4.

| Rank | ID | Item | Priority | Why it matters | Already in place | Release |
|---|---|---|---|---|---|---|
| 1 | FR-30 | Notifications | High | Buyers have 24 hours to confirm an accepted request (FR-20). Today they only learn about counters, acceptances, and deadlines by opening the app. | Four Cloud Functions already record alerts for timeouts, expiry, reminders, and closed handoffs, and each user's alert settings are stored. | 1.1 |
| 2 | FR-29 | Payment shortcuts | High | Opening Venmo or Zelle with the amount filled in makes paying the advance and the balance faster and avoids typos. | The payment buttons already record how the buyer paid (FR-21, FR-28). | 1.1 |
| 3 | NFR-11 | Offline access | High | The move-in check happens inside the building on move-in day, where the signal can be weak. | None. | 1.1 |
| 4 | FR-24 | Pickup scheduling | Medium | Items in other units have to be carried over, and a recorded time makes pickups easier to plan. | Buyers and sellers agree on a time in the in-app chat (FR-36). | 1.1 |
| 5 | FR-37 | Localization | Medium | Many incoming students are non-native English speakers (Section 2.1). | Plain, short labels and messages (NFR-7). | 1.2 |
| 6 | FR-27 | Move-in undo | Medium | Lets a buyer fix an item they marked by mistake during the move-in check. | None. | 1.2 |
| 7 | FR-43 | Profile photo | Low | A face helps strangers trust each other. | Users and public profiles already have a photo field. | 1.2 |
| 8 | FR-33 | Reliability record | Low | Shows sellers and buyers who has completed handoffs before. | History (FR-39) records how each handoff ended. | 1.2 |
| 9 | FR-32 | User reports | Low | Lets users report a person, not only a listing. | Listing reports (FR-31) and their review process. | 1.2 |
| 10 | NFR-12 | Reliability | Low | Crash-free sessions matter most during the September 1 rush. | None. Needs crash reporting to measure. | 1.3 |
| 11 | NFR-13 | Scalability | Low | Supports the busy week before September 1. | Firebase scales on demand. Needs a load test. | 1.3 |
| 12 | FR-7 | Building aliases | Low | A few buildings have two street numbers, a case raised in the user study. | Users enter the address on their lease. | 1.3 |
| 13 | NFR-14 | Extensibility | Low | Opens Handoff to students at other universities. | The allowed email domain is set in the app, the sign-in Cloud Function, and the security rules. It would move to configuration. | 1.3 |
| 14 | FR-35 | Ads | Low | Pays for running the app once it has enough users. | None. | 1.3 |

Release 1.1 is planned for January 2027 and Release 1.2 for February 2027 (Section 4). Release 1.3 is planned for summer 2027, before the next September 1 turnover.
