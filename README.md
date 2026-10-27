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

Each story follows the format "As a [role], I want [action] so that [benefit]," with acceptance criteria listed under it. **MVP** stories are needed for the minimum viable product. **Backlog** stories are saved for a future release.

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

The hi-fi wireframes are in Figma: [Handoff High-Fidelity Wireframes](https://www.figma.com/design/LBwnvvJXeeYwPVZVkofdeC). They were updated based on instructor feedback, our team's review, and the wireframe user study.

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
