# Handoff: App and Workflow Guide

*How the app works, end to end*

Sai Vardhan Reddy Pathuri, Sai Dheekshit Reddy Antham. Mobile Application Development, Northeastern University

**How to read this guide.** Sections 1 to 4 explain what Handoff is and the vocabulary it uses. Section 5 walks through every step of the workflow in order, with the screens that support it. Sections 6 to 9 collect the rules in one place: item and request states, who can see what, timing, and the data model. Sections 10 to 15 cover the technology, ads, edge cases, changes from user testing, open decisions, and scope. Requirement IDs (US-, FR-, NFR-) refer to the SRS, which is also where the wireframes are referenced.

> **The final SRS ([handoff_srs.md](handoff_srs.md)) is the source of truth.** This guide has been updated to match it. Features the SRS marks **Backlog** are labeled that way here and are not part of the MVP.

## 1. What Handoff Is

Handoff is a mobile app for Northeastern University students that lets the people moving out of an apartment building pass their furniture and household items to the people moving into the same building. Because the buyer and seller share an address, most items never need a truck, a storage unit, or a trip across the city. An item either stays exactly where it is, if the buyer is moving into the same unit, or gets carried a flight of stairs within the building.

### The problem

In Boston, roughly 70% of leases turn over on a single day, September 1. Outgoing tenants have a few days to get rid of beds, desks, and AC units, and much of it ends up on the curb. Incoming tenants, many of them international students who arrive without a car or local contacts, walk into an empty room and have to buy and transport everything again during the most expensive and congested week of the year. The people who could solve each other's problem live at the same address and move on the same day, yet they rarely meet.

### The core idea

Existing marketplaces match strangers by location or by school, so every sale still needs listing, negotiating, scheduling a pickup, and moving the item. Handoff matches people by address and move date instead. Anyone moving into a building can see what everyone moving out of that building is leaving, request items before they arrive, and lock in a deal with a small advance. They then check everything in person on move-in day before paying the rest.

### Ground rules

- **Northeastern only.** Every account requires a verified @northeastern.edu email.
- **No money through the app.** Handoff never processes, holds, or refunds payments. Students pay each other directly with Venmo, Zelle, or cash.

- **The seller is in control.** Sellers set their own prices, choose which request to accept, and decide what to do with items nobody wants. The AI never sets a price.
- **Free to use.** No fees and no ads. Students pay each other directly, outside the app.

## 2. Key Terms

| **Term** |** Meaning in Handoff** |
| --- | --- |
| Address | A building, identified by its street address in a standard format (for example, 242 Mission Hill Ave, Boston, MA 02120). An address holds one or more units. |
| Unit | One apartment inside an address (for example, Unit 2). Each unit holds the items listed by everyone moving out of it, so roommates share a unit. |
| Outgoing tenant (seller) | A student moving out of a unit who lists items. |
| Incoming tenant (buyer) | A student moving into a unit at an address, who can browse and request items from every unit at that address. |
| Item (listing) | One thing for sale or for free, with photos, a title, a category, a condition, a description, and a price. |
| Request | A buyer's interest in an item. It is either "Buy" at the listed price or "Offer a price" with a different amount. |
| Counter | A seller's reply to an offer with a different price. |
| Accept | The seller choosing one request. The item is then hidden from everyone except the seller and that buyer. |
| Confirmation window | The 24 hours after the seller accepts, in which the buyer pays the advance outside the app and marks it sent (or simply confirms a $0 advance). It ends at the seller's move-out time if that comes first. If the buyer passes or time runs out, the item reopens to everyone at the address, or expires if the seller has moved out. |
| Advance | A payment the seller asks for when accepting a request, from $0 up to the full price, which shows the buyer is serious. It is paid outside the app, and the buyer can ask the seller to change it. The buyer marks it sent, and the seller confirms it was received. Confirming the advance marks the item sold. |
| Sold | The state an item reaches when the seller confirms the advance, or as soon as the buyer confirms a $0 advance. A sold item is added to the buyer's list and no longer expires. |
| Cancel | The buyer or the seller ending a deal before the handoff is complete. The item reopens if it hasn't expired, and any money already paid is settled between the two students. |
| Balance | The agreed price minus the advance. The buyer pays it after checking the item on move-in day. |
| My items | The tab that holds two lists: Buying (what you have bought, grouped by seller and unit) and Selling (your unsold and sold items, with requests). |
| Move-in check | The buyer's check on move-in day that each item is present and matches the seller's photos. |
| Expiry | At the seller's move-out date, unsold items disappear. Sold items are unaffected. |
| Chat | A temporary conversation between one buyer and one seller about one item. |

## 3. Who Uses Handoff

### Outgoing tenants

Graduating or relocating students who need to clear a room in a few days and would rather recover some money than haul items to the curb. Most of their activity happens in the two to four weeks before move-out.

### Incoming tenants

Students who have signed a lease and want a furnished room on day one. Many are international students arriving from abroad without a car, so most of their activity happens remotely, on a phone, and often from another time zone. Many are non-native English speakers, so the app uses short, plain words such as "Buy," "Offer a price," and "Advance."

### Roommates and people with both roles

- Several roommates moving out of the same unit all list into that one unit. Each item belongs to whoever listed it.
- One account can be moving out of one address and moving into another at the same time. Home shows both handoffs side by side.

- Co-op cycles create smaller turnover waves in January and July, when one room changes hands while the rest of the unit stays.

## 4. The Journey at a Glance

A complete handoff for one item moves through these stages. Section 5 explains each one in detail.

| **#** |** Stage** |** What happens** |** Who acts** |
| --- | --- | --- | --- |
| 1 | Sign in | Enter a Northeastern email and open the sign-in link. | Both |
| 2 | Add address | Enter the street address, unit, and move date. The app finds or creates the address and unit. | Both |
| 3 | List items | Photograph each item, check the AI draft, set a price, and publish. | Seller |
| 4 | Browse | See every item from every unit at your address, filtered by unit, searched, sorted, or on a map. | Buyer |
| 5 | Chat (optional) | Ask the seller questions or request more photos. | Both |
| 6 | Request | Buy at the listed price or offer a different price. | Buyer |
| 7 | Choose | Compare all requests, wait for more if you like, and accept one. | Seller |
| 8 | Confirm | Within 24 hours (or by the seller's move-out, if sooner), pay the advance outside the app and mark it sent, or pass. | Buyer |
| 9 | Mark sold | Confirm the advance arrived. The item is now sold. A $0 advance is sold as soon as the buyer confirms. | Seller |
| 10 | Move-in check | On move-in day, check each item against the seller's photos. | Buyer |
| 11 | Pay and close | Pay the balance outside the app. The seller confirms receipt. | Both |

## 5. The Workflow in Detail

### 5.1 Signing in

There is no separate sign-up and sign-in. New and returning users both enter their Northeastern email and tap "Email me a sign-in link". If the email doesn't end in @northeastern.edu, an inline error appears immediately and the button stays disabled.

The app sends a one-time sign-in link that expires after 15 minutes. The screen shows the address it was sent to, an "Edit" option for typos, and a resend timer. If the user opens the email on a laptop instead of the phone, the email also contains a 6-digit code they can type into the phone to finish signing in. Until the email is verified, the user cannot list, request, or browse.

After the first sign-in, the user completes their profile (FR-38): a display name, and optionally a phone number. The phone number stays hidden from other users. Profile photos are planned for a later release (FR-43, Backlog).

The 6-digit code (FR-2) is not a built-in Firebase feature. A Cloud Function sends one email with both the sign-in link and the code, and signs the user in when the code is entered.


### 5.2 Home

After signing in, returning users land on Home. It shows every handoff they are part of as a card: the role (moving in or moving out), the move date and how many days are left, and the address and unit. In the 3 days before a move-out, the card warns "Unsold items expire in 2 days" (FR-25). Tapping a card opens My items. A person has at most one move-out and one move-in at a time; a card's delete button removes a move so they can add a different one. Below the cards are two buttons to start a new handoff, "Moving out" and "Moving in." The chat button at the top opens all chats. A bottom tab bar is always visible with Home, Browse, My items, and Profile.

### 5.3 Adding an address

Starting a handoff opens the address form. The role the user chose on Home is carried over and shown as a fixed header ("I'm moving out" or "I'm moving in") with a small "Change" link, so the user can't accidentally fill in the wrong role. The form has three fields: the street address, the apartment or unit, and the move-out or move-in date. When moving out, it also asks for the move-out time in Boston time (default 12:00 PM). Unsold items expire at that time (FR-25), and a buyer's confirmation window can't run past it (FR-20).

#### How the address and unit are matched

- The street address field uses autocomplete, so every address is saved in the same standard format.
- The unit field accepts whatever the lease says ("Apt #2," "Unit 2," "#2," "2") and normalizes it to a single value. The form shows the saved value ("Saved as Unit 2") so the user knows it matched.

- The backend checks whether the address already exists. If not, it creates the address.
- It then checks whether that unit exists under the address. If not, it creates the unit.

- The user is attached to the unit. A message explains the result, for example: "This address is on Handoff. Units 1 and 3 have listings. You'll be added to Unit 2, alongside any roommates."

For an outgoing tenant, the next step is adding items. For an incoming tenant, the form instead lists every unit at the address with its item count, marking their own unit ("5 items. They stay in your room") and the others ("3 items. Carry within the building"). A "See all items" button leads to Browse.

Privacy: a unit number is only shown to people who have added themselves to that address.


### 5.4 Listing an item

From My items (Selling), the seller taps "Add item". They can take up to five photos per item with the camera or pick them from the gallery. A strip along the bottom shows taken photos and empty slots, and a hint reminds them to fit the whole item in the frame. "Next: review item" moves on.

Recognition runs on the phone, with no custom training. Google ML Kit finds the item in each photo and names it ("Couch," "Wood"), and Gemma, a small language model from Google, turns those names into a title, a category, and a short description. The model (584 MB) downloads once, the first time someone lists an item, and the photo screen shows its progress. Until it is ready, or if it takes too long, the draft comes from ML Kit's names alone: a title and a category, with the description left to the seller. Every AI-filled field is highlighted in yellow until the seller taps to confirm or edit it. Fields the model is unsure about carry a "Not sure" badge. Publish stays disabled, with a label such as "Confirm 2 fields to publish," until every highlighted field is confirmed. The seller also picks a condition (Like new, Good, or Fair). If no category fits, the seller picks "Other" and types what the item is, such as "Bike"; buyers see that on the item page, and search finds it.

The seller must set the price. A "Free" toggle sets it to $0 and disables the price field. The app never suggests or sets a price.

If recognition fails or the connection drops, the photos are kept and an error explains what happened. The seller can try again or fill in every field by hand, and nothing they entered is lost.


#### Managing an item

Tapping any item on My items (Selling) opens its management page. From here the seller can change the price, edit details and photos, view the requests and chats on the item, or remove it. If a buyer has asked for more photos, the request appears at the top with an "Add photos" shortcut. Once an item is sold, its price and details are locked.

### 5.5 Browsing

Browse shows every available item at the buyer's address, from every unit. A search box finds items by keyword in the title, category (including what the seller typed for "Other"), and description (FR-41). Filter chips narrow it to "All," "Unit 2 (yours)," "Unit 1," and so on, and every tile carries a tag saying where the item is: "Your unit" if it stays in place, or the unit number if it needs carrying. The buyer chooses the sort field (price, date listed, move-out date, or unit) and the order, and the app can remember the choice (FR-17). A List / Map switch shows the building on a map with its distance to Northeastern's Boston campus and the number of items in each unit, and can open directions (FR-40). Items that have been accepted or sold for someone else are not shown.

Tapping an item opens its detail page. It shows a photo carousel, title, price, condition, description, location tag, and the seller's name and move-out date. From here the buyer can message the seller, ask for more photos, or report the listing. The two main buttons are "Offer a price" and "Buy for $40."


### 5.6 Chatting

Chat lets a buyer ask about an item before or after requesting it. There is a separate chat for each item and each buyer, so a seller with three interested buyers has three separate conversations. Chats are reached from the item page, the seller's item page, and the chat button on Home.

- Phone numbers and emails stay hidden. Either person can tap "Share my number" once they're comfortable, for example after agreeing on a price.
- Chats are temporary. A chat is deleted automatically 10 to 15 days after the later of the seller's move-out and the buyer's move-in, and the deletion date is shown at the top of every chat.

### 5.7 Sending a request

The buyer either taps "Buy for $40" to request at the listed price or "Offer a price" to propose a different amount, with an optional message. Before sending, the sheet explains two things:

- What the seller sees: the buyer's name and the unit they're moving into, but not their phone or email.
- How long the request lasts: there is no timer. A request stays open until the item is sold, the listing expires at the seller's move-out, or the buyer withdraws it.

### 5.8 Choosing a request (seller)

Each item's Requests page lists every request. Each one shows the buyer's name, the unit they're moving into (with a "Your unit" tag for buyers moving into the seller's own unit), whether they asked to buy at the listed price or offered a different amount, and buttons to message, counter, or accept. The seller can handle several requests at once and doesn't have to answer quickly. They can wait until more people have requested and then pick the offer they prefer. Requests can be sorted by amount, newest, or unit (FR-17).

Accepting opens a confirmation sheet where the seller sets the advance, from $0 up to the full price (FR-21). The sheet explains the consequences: the item is hidden from everyone else, the buyer has 24 hours to confirm, and the other requesters stay in line. If the deal falls through, the item reopens to everyone, those requests are open again, and the seller can accept another request.


### 5.9 Confirming (buyer)

My items (Buying) shows the buyer that their request was accepted, with the deadline ("Accepted. Confirm by Dec 12, 4:18 PM Boston"). Tapping it opens the advance step. It shows the item, the agreed price, the advance the seller asked for, and the deadline in Boston time and local time (NFR-8). The deadline is 24 hours after acceptance, or the seller's move-out time if that comes first. Before the deadline, the buyer confirms by paying the advance outside the app and tapping "I've sent $10," or taps "Pass on this item" (no penalty). If the advance is $0, the buyer just confirms and the item is sold right away. If the buyer passes or the deadline passes, the item reopens to everyone at the address, the requests in line are open again, and the seller can accept another request (FR-20). If the deadline was the seller's move-out, the item expires instead, and the requests on it close (FR-25).

### 5.10 The advance

The advance is how Handoff separates real buyers from casual requests. It is a payment the seller asks for when accepting a request, anywhere from $0 to the full price. It is paid outside the app with Venmo, Zelle, or cash.

- On the advance screen, the buyer sees the agreed price, the advance the seller asked for, and the balance due at move-in calculated automatically. The buyer can tap "Ask to change" to ask the seller for a different advance, and the seller can update it.
- The buyer pays the seller outside the app, picks how they paid (Venmo, Zelle, or cash), and taps "I've sent $10." These buttons only record the payment method and do not open any app (FR-21).

- The seller is asked "Did you get Arjun's advance?" and checks their payment app.
- If the seller taps "Confirm," the item is marked sold. It is added to the buyer's list and moved to "Sold" on the seller's list.

- If the seller taps "Not received," the buyer's deal page says so, and they can check and resend.

The app takes no responsibility for advances. It doesn't hold, verify, or refund them, and a warning on the advance screen says so. Any dispute over an advance is between the two students.

#### Cancelling a deal

Either the buyer or the seller can cancel a deal at any point before the handoff is complete (FR-42). The other person's deal page shows it was cancelled, and the item and the requests in line reopen if the item hasn't expired. If the deal is cancelled after the move-in check and the buyer hasn't paid yet, the item comes off the balance. The app does not track or refund money already paid. Settling it is the responsibility of both students.


### 5.11 My items

My items is the shared record of every deal, and it replaces the shared checklist from earlier versions. A toggle at the top switches between two lists.

- **Buying:** every item the user has bought, grouped by seller and unit (for example, "From Maya C., your unit" and "From Leo M., Unit 1"). Each item shows its price, the advance paid, and the balance due. Pickup scheduling for items in other units is planned for a later release (FR-24, Backlog). The total due at move-in is at the bottom, along with a "Start move-in check" button.
- **Selling:** unsold items with their request counts, and sold items with the buyer's name and advance. A banner warns when unsold items will expire. Under each accepted item, the seller sees who is next in line (FR-19).

### 5.12 Expiry

Listings are tied to the seller's move-out date. In the last three days, Home and My items warn the seller while there's still time to accept a request. On the move-out date, every unsold item disappears from Browse and the requests on it close. What happens to the physical item is then up to the seller. Sold items are not affected by expiry and stay on both lists until the handoff is complete.

### 5.13 The move-in check

On move-in day, the buyer opens My items (Buying) and starts the move-in check. For each item, they see the seller's photo next to a space for their own photo, and two toggles: "Here" and "Matches photos." If an item is missing, the buyer marks it and the seller sees it on the balance. If an item is here but doesn't match the photos, the buyer adds a note that the seller sees, but the balance doesn't change; any price change is agreed between the two students outside the app (FR-26). Offline use of the move-in check is planned for a later release (NFR-11, Backlog).

Before confirming, a dialog summarizes what was received and recalculates the balance owed to each seller. For example, if the desk is missing, the balance to Maya changes from $55 to $30. Undoing a confirmation is planned for a later release (FR-27, Backlog).

### 5.14 Paying the balance and closing

The final screen lists each seller with the balance owed. The buyer pays outside the app. Sellers with nothing left to pay are marked "Nothing to pay." After paying, the buyer picks how they paid (Venmo, Zelle, or cash) and taps "I've paid," and the seller confirms receipt, which closes the handoff (FR-28). When every balance is settled, the buyer's move-in moves to History. A move-in with nothing left to pay, such as one where nothing was bought, is completed the day after the move-in date. These buttons only record the payment method and do not open any app. Opening Venmo or Zelle with the amount filled in is planned for a later release (FR-29, Backlog).


### 5.15 Alerts

An alerts feed and push notifications are planned for a later release (FR-30, Backlog). Until then, each person sees what changed where they act on it: requests and their status in My items, deadlines on the request and advance pages, the expiry warning on Home, new chat messages on the chat button, and payment status on the balance. The Cloud Functions already record each alert in Firestore, so the feed can be added without changing them. The planned alerts are:

- Sellers: a new request, offer, or chat message arrives; a buyer asks for more photos; a buyer confirms or passes; a buyer marks an advance sent; unsold items expire in 3 days; items have expired.
- Buyers: a request is accepted or countered; the confirmation window is running out; the seller confirms or doesn't receive the advance; new photos are added; an item they requested is sold to someone else; the move-in date is near.

### 5.16 Profile and help

Profile shows the user's name and verified Northeastern email. From here users can edit their name and phone, choose the appearance (follow the phone, light, or dark), open History, read "How Handoff works" (FR-34), sign out, or delete their account (FR-4). History lists past handoffs with each item bought, sold, or expired, its amount, its date, and how it ended (FR-39). A reliability record (FR-33) is planned for a later release (Backlog).

### 5.17 Reporting and safety

Any listing can be reported from its detail page with a reason: it doesn't match the photos, it's unsafe or prohibited, it's spam or a duplicate, or something else. A reported listing is hidden until reviewed. The seller never sees who reported it. Reviews happen in the Firebase console: dismissing a report lists the item again, and taking action removes it. Reporting a person, such as a no-show, is planned for a later release (FR-32, Backlog).

Safety comes from several layers: every user has a verified Northeastern email; buyers pay only a small advance before seeing an item; timestamped condition photos are compared at move-in; contact details stay hidden by default; and no payment data is ever stored. A student-to-student handoff is also safer than taking curbside furniture, which can carry bed bugs.

## 6. Item and Request States

### Item states

| **State** |** Meaning** |** Who can see it** |
| --- | --- | --- |
| Draft | Photos taken, AI draft not yet confirmed or published. | Seller only |
| Available | Published with no accepted request. May have open requests. | Everyone at the address |
| Accepted | Seller accepted a request; waiting for the buyer to confirm (24 hours, or until the seller's move-out if sooner). | Seller and that buyer |
| Advance pending | Buyer confirmed and marked the advance sent; waiting for the seller. | Seller and that buyer |
| Sold | Seller confirmed the advance. On both My items lists. | Seller and that buyer |
| Checked | Buyer completed the move-in check (present, missing, or not as described). | Seller and that buyer |
| Completed | Balance paid and confirmed by the seller. | Seller and that buyer |
| Expired | Unsold at the seller's move-out date. Removed from Browse. | Seller only |
| Removed or hidden | Removed by the seller, or hidden after a report pending review. | Seller only |

Transitions back: if the buyer passes or the confirmation window runs out, an Accepted item returns to Available and the requests in line are open again; the seller can then accept another request. If either side cancels before the handoff is complete, the item also returns to Available unless it has expired. Any money already paid is settled between the two students.

### Request states

| **State** |** Meaning** |
| --- | --- |
| Open | Sent and waiting. No timer. |
| Countered | The seller proposed a different price. The buyer can accept it, offer again, or withdraw. |
| Accepted | The seller chose this request. The buyer has 24 hours (or until the seller's move-out, if sooner) to pay the advance and mark it sent, or to pass. |
| Confirmed | The buyer marked the advance sent, or confirmed a $0 advance. |
| Queued | Another request was accepted. This one waits in line in case that deal falls through. |
| Passed or timed out | The buyer declined, or didn't confirm before the deadline. |
| Withdrawn | The buyer cancelled the request before it was accepted. |
| Cancelled | The buyer or the seller cancelled the deal after acceptance. The item reopens if it hasn't expired. |
| Closed | The item was sold to someone else or expired. The request shows as closed in the buyer's My items. |

## 7. Who Can See What

| **Information** |** Visible to** |
| --- | --- |
| Items at an address (available) | Everyone who has added themselves to that address |
| Unit numbers | People who have added themselves to that address |
| An accepted or sold item | Only the seller and that buyer |
| A requester's name and the unit they're moving into | The seller of that item |
| Offer amounts | The seller, and each buyer for their own request |
| Phone number and email | Nobody, until the user chooses to share them in chat |
| Chat messages | The two people in that chat, until it is deleted |
| Payment details | Never stored by the app |

## 8. Timing Rules

| **Rule** |** Timing** |
| --- | --- |
| Sign-in link | Expires 15 minutes after it is sent |
| Request | No timer. Open until sold, expired, or withdrawn |
| Buyer confirmation window | 24 hours after the seller accepts, or the seller's move-out time if that comes first, to pay the advance and mark it sent |
| Expiry warning | On Home and My items in the 3 days before the seller's move-out date |
| Listing expiry | Unsold items disappear on the seller's move-out date |
| Chat deletion | 10 to 15 days after the later of the seller's move-out and the buyer's move-in |
| Finishing a move-in | When every balance is settled, or the day after the move-in date if nothing is left to pay |
| Move-in undo | Backlog (FR-27): 24 hours after the buyer confirms the move-in check |
| Dates and times | Shown in the user's local time, with move dates also in Boston time |

## 9. Data Model

The main entities stored in Firestore, with their key fields. Names match the [class diagram](class_diagram.md), which also lists each entity's methods and enums. Money is stored as whole cents, and all times are stored in UTC.

| **Entity** |** Key fields** |
| --- | --- |
| User | id, name, email, emailVerified, profileComplete, photoUrl, phone (hidden until shared in chat), timeZone, notificationPrefs, savedBrowseSort, savedRequestSort, deviceTokens, createdAt. photoUrl, notificationPrefs, and deviceTokens are kept for profile photos and alerts (Backlog). |
| NotificationPreferences | pushEnabled, requestsAndOffers, dealUpdates, messages, reminders (part of User; for alerts, Backlog) |
| Address | id (= normalizedKey), normalizedKey (canonical key, for example 242-mission-hill-ave-02120), displayAddress, street, city, state, zip, latitude, longitude, timeZone, createdAt |
| Unit | id (= addressId_normalizedUnit), addressId, normalizedUnit (for example "2"), displayLabel ("Unit 2"), createdAt |
| Address member | userId, joinedAt. Stored under each Address; security rules show units and items only to members (NFR-3). |
| Handoff | id, userId, addressId, unitId, role (moving out or moving in), moveDate (exact move-out time, or noon Boston on the move-in day), addressLabel, unitLabel (copied for Home cards), status, createdAt, closedAt. A user has at most one active move-out and one active move-in. |
| Item | id, sellerId, sellerHandoffId, addressId, unitId, unitLabel, title, category, otherCategory (what the seller typed for "Other"), condition, description, priceCents, isFree, photos, aiDraft, status, acceptedRequestId, acceptedBuyerId, dealId, expiresAt (seller's move-out), createdAt (date listed), updatedAt, publishedAt |
| Photo | id, url, storagePath, uploadedBy, kind (listing or move-in), order, takenAt |
| PhotoRequest | id, itemId, buyerId, note, status, createdAt, fulfilledAt |
| Request | id, itemId, sellerId, buyerId, buyerHandoffId, buyerUnitId, isSameUnit, type (buy or offer), message, status, offers, queuePosition, createdAt, acceptedAt, confirmBy, closedAt |
| Offer | id, from (buyer or seller), amountCents, message, createdAt. A request's price history: the buyer's offer, then counters. |
| Deal | id, itemId, requestId, sellerId, buyerId, sellerHandoffId, buyerHandoffId, isSameUnit, agreedPriceCents, advance, status, confirmBy (24 hours after accept, or the seller's move-out if sooner), windowEndsAtMoveOut, queuedRequestIds (the requests in line), item and people labels for display, confirmedAt, soldAt, checkedAt, completedAt, endedAt |
| Advance | requestedCents (set by the seller), changeRequestedCents, changeRequestNote, sentCents, method (Venmo, Zelle, or cash; record only), status, sentAt, confirmedAt, notReceivedAt (part of Deal) |
| Cancellation | id, dealId, cancelledBy, cancelledByRole (buyer or seller), stage, reason, itemReopened, createdAt |
| MoveInCheck | id (= buyerHandoffId), buyerId, buyerHandoffId, addressId, entries, dealIds, status, startedAt, confirmedAt |
| MoveInEntry | dealId, itemId, sellerId, present, matchesPhotos, buyerPhotos, note, originalBalanceCents (part of MoveInCheck) |
| BalancePayment | id (buyerHandoffId_sellerId), buyerId, sellerId, buyerHandoffId, names and unit for display, lines (one per item: original and adjusted amount, missing, mismatch, note), dealIds, amountCents, method (Venmo, Zelle, or cash; record only), status (due, markedPaid, confirmed, or nothingToPay), createdAt, buyerMarkedPaidAt, sellerConfirmedAt |
| Chat | id (itemId_buyerId), itemId, sellerId, buyerId, itemTitle, itemPhotoUrl, sellerName, buyerName, requestId, sharedContacts (phone and email of whoever tapped "Share my number"), lastMessagePreview, lastMessageAt, lastSenderId, readAt, deleteAt (10 to 15 days after the later of move-out and move-in), createdAt |
| Message | id, chatId, senderId, text, kind (text, or the note that someone shared their number), sentAt |
| Report | id (itemId_reporterId), reporterId, itemId, sellerId, addressId, itemTitle, reason, details, status (pending, dismissed, actionTaken), reviewerNote, createdAt, reviewedAt |
| Notification | id, userId, type, refType, refId, title, body, actionLabel, read, pushed, createdAt. Written by Cloud Functions now; shown once alerts are built (FR-30, Backlog). |

History (FR-39) is not stored separately. It is built from a user's closed Handoffs, Deals, and expired Items.

## 10. Technology

- **App:** Flutter (Dart), one codebase for iOS and Android (NFR-9). State with `provider`, navigation with `go_router`. See the README for the folder layout.
- **Sign-in:** Firebase Authentication email-link sign-in, restricted to the northeastern.edu domain. The 6-digit code for other devices needs a Cloud Function that emails the link and code (Firebase Trigger Email extension with an email provider) and signs the user in with a custom token.

- **Database:** Cloud Firestore for users, addresses, units, items, requests, advances, chats, and checks.
- **Photos:** Cloud Storage. Security rules limit access to people at the same address.

- **Address lookup:** Google Places API autocomplete, normalized into a canonical address key with latitude and longitude, plus unit-number normalization.
- **Item recognition:** On the phone, with no custom training. Google ML Kit object detection and image labeling name the item, and Gemma 3 1B (run with LiteRT-LM through `flutter_edge_ai`) writes the title, category, and description. Confidence comes from ML Kit's labels. The model file downloads once from Cloud Storage. Phones need Android 11 or later.

- **Server logic:** Cloud Functions handle sign-in codes, confirmation windows, expiry, finishing handoffs, balances after a cancel, report reviews, and chat deletion. They also record alerts in Firestore for the future alerts feature; push notifications (Firebase Cloud Messaging) are Backlog (FR-30).

- **Maps:** Google Maps for the map view, with directions opened in the phone's maps app (FR-40).
- **Payments:** none (FR-22). Venmo and Zelle shortcuts are Backlog (FR-29).
- **Testing:** `flutter_test` and Mockito, with at least 70% line coverage on business logic (NFR-15; currently 81%). The security rules and Cloud Functions are tested against the Firebase emulators.

## 11. Monetization

Handoff is free and shows no ads in this release. Banner ads on Browse and My items (FR-35) are in the Backlog. Move-in week is a high-intent moment for relevant advertisers such as furniture stores, movers, internet providers, and renter's insurance, so ads are the likely first source of income if Handoff grows; they would never be shown on sign-in, listing, advance, move-in check, or payment screens. Possible future options include sponsored placements for local move-in services and partnerships with university offices such as international student services.

## 12. Edge Cases

| **Situation** |** What happens** |
| --- | --- |
| Roommates moving out of the same unit | They all list into one unit. Each item belongs to the person who listed it. |
| User moving out of one place and into another | Both handoffs appear on Home, and My items shows Buying and Selling. |
| Same unit typed differently ("Apt #2" vs "2") | Normalized to one unit. The form shows "Saved as Unit 2." |
| Seller waits for more requests | Allowed. Requests have no timer, but the expiry warning on Home prompts the seller before move-out. |
| Buyer doesn't confirm in time | The item reopens to everyone, the requests in line are open again, and the seller can accept another request. |
| Seller accepts close to move-out | The buyer's deadline is the seller's move-out time instead of 24 hours. If the buyer doesn't confirm by then, the item expires. |
| Advance is $0 | The item is sold as soon as the buyer confirms. |
| Buyer wants a different advance | The buyer taps "Ask to change," and the seller can update it. |
| Advance not received | The seller taps "Not received", and the buyer's deal page asks them to check and resend. |
| Seller or buyer backs out | Either side can cancel before the handoff is complete. The item reopens if it hasn't expired. The app takes no responsibility for money already paid; it is settled between the two students. |
| No one requests an item | It expires on the move-out date, and the seller decides what to do with it. |
| Item missing on move-in | The buyer marks it and the balance is recalculated. The seller sees it on the balance. |
| Item different from the photos | The buyer adds a note that the seller sees on the balance. The balance doesn't change; any price change is agreed outside the app. |
| Deal cancelled after the move-in check | If the balance isn't paid yet, the item comes off it. If nothing is left to pay, the balance is settled. A balance already marked paid stays as it is. |
| Move-in with nothing bought | It is completed the day after the move-in date and appears in History. |
| Buyer confirms move-in by mistake | Backlog (FR-27): undo within 24 hours. |
| No connection on move-in day | Backlog (NFR-11): offline move-in check that syncs later. |
| AI recognition fails | Photos are kept, and the seller can retry or enter details by hand. |
| Drafting model not downloaded yet, or slow | The draft uses ML Kit's labels: a title and category, with the description left to the seller. |
| No category fits | The seller picks "Other" and types what the item is. |
| Non-Northeastern email | An inline error appears and sign-in is blocked. |
| Sign-in link opened on a laptop | Enter the 6-digit code on the phone. |
| Misleading or unsafe listing | Report it. It is hidden until reviewed. |

## 13. Changes from User Testing

The walkthroughs with Ruchit Nagendra and Raga Paramesh, instructor feedback, and later SRS updates led to these changes. They are now part of the final SRS and are reflected above.

- **In the MVP:** the seller sets the advance when accepting (U1); Counter opens an offer sheet and the buyer sees the counter in My items (U3); a "Looks right" button in each yellow AI field (U5); next in line under each accepted item (U6); chat deletion 10 to 15 days after the later of move-out and move-in (U7); Boston time and local time together (U8); "advance" instead of "token" (NFR-7); clearer "Not received" and "Pass on this item" outcomes (U9, U11); "Listed by" on roommates' items (U12); custom sorting on Browse and Requests (U15); search (FR-41); cancelling a deal by either side (FR-42); asking to change the advance (FR-21); the 6-digit sign-in code, profile setup, History (FR-39), the map view (FR-40), and light and dark themes with a choice in Profile.
- **Backlog:** pickup scheduling (U4, FR-24), building aliases (U10, FR-7), payment shortcuts and the return prompt (U13, FR-29), cancellations on profiles (U14, FR-33), localization (U16, FR-37), alerts and push notifications (FR-30), banner ads (FR-35), and profile photos (FR-43).

### Differences from the hi-fi wireframes

- **Bottom tab bar:** four tabs (Home, Browse, My items, Profile). The Alerts tab is gone because alerts moved to the Backlog (FR-30); chats open from a button on Home.
- **Home (02):** each card shows the move date, the days left, and the expiry warning, but not the "2 bought / $55 due / 1 request" counts.
- **Complete profile (11):** no photo (FR-43, Backlog) and no push-alerts switch (FR-30, Backlog).
- **Map view (14):** the map shows the building and campus, the distance in miles, a Directions button, and a list of units with their item counts below it, instead of unit chips and a "See items" button on the map card.
- **Profile:** adds an Appearance row (follow the phone, light, or dark).

## 14. Open Decisions

- **Verifying who is moving in.** Anyone can currently add themselves to an address and browse its items. Options include uploading part of a lease, a code from the landlord, or seller approval for buyers from other units.
- **Visibility outside the building.** Only people who have added themselves to an address see its items. Whether others should ever see them, for example after a set date, is still open.

Settled for this release:

- **Same-unit priority.** No priority. Requests show the buyer's unit with a "Your unit" tag, and the seller chooses.
- **Chat details.** Chat is text only, plus "Share my number." Photos in chat are not supported.

## 15. Scope

### In the MVP

Every requirement marked MVP in the SRS: Northeastern email-link sign-in with a 6-digit code, profile setup, address and unit matching, AI-assisted listing with editable drafts, photo requests, building-wide browsing with search, custom sorting, and a map view, requests and counters, the confirmation window and next in line, the advance step with change requests, cancelling a deal, My items, temporary chat, expiry, the move-in check and closing, History, listing reports, help, and light and dark themes with an appearance choice.

### Backlog

Alerts and push notifications, profile photos, building aliases, pickup scheduling, move-in undo, payment shortcuts, user reports, reliability record, localization, offline access, and banner ads.

### Out of scope

In-app payments of any kind, resolving disputes over money or item condition, delivery or moving services, storage, exporting unclaimed items to other marketplaces, and multi-item capture from one photo. Other universities' email domains are Backlog (NFR-14).
