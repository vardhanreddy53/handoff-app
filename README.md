<h1 align="center">Handoff</h1>

<p align="center">
  <b>Furnish your new room before you arrive, from the people moving out of your building.</b>
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white">
  <img alt="Firebase" src="https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore%20%7C%20FCM-FFCA28?logo=firebase&logoColor=black">
  <img alt="Platforms" src="https://img.shields.io/badge/platforms-iOS%20%7C%20Android-lightgrey">
  <img alt="Status" src="https://img.shields.io/badge/status-in%20development-orange">
</p>

---

## Overview

**Handoff** is a mobile marketplace that connects Northeastern University students **moving out** of an apartment building with students **moving into the same building**. Because buyers and sellers share an address, furniture either stays in the room or is carried down the hall. There are no trucks, no storage, and no curbside waste.

About 70% of Boston leases turn over on **September 1**. Outgoing tenants have days to get rid of beds, desks, and AC units, and much of it ends up on the curb. Incoming tenants, many of them international students without a car, arrive to an empty room during the most expensive week of the year. Existing marketplaces match people by city or by school. Handoff matches them **by address and move date**.

## Key features

| | Feature | Description |
|---|---|---|
| 🔐 | **Verified students only** | Passwordless sign-in with a @northeastern.edu email link, or a 6-digit code on another device |
| 🏢 | **Address and unit matching** | "Apt #2", "Unit 2", "#2", and "2" all resolve to the same unit, so roommates list together |
| 📸 | **AI-assisted listings** | Snap up to five photos and the app drafts the title, category, and description for the seller to confirm. Sellers always set the price |
| 🛋️ | **Building-wide browsing** | See every item from every unit at your new address. Search, filter by unit, and sort your way |
| 🗺️ | **Map view** | See your building on a map with its distance to Northeastern's Boston campus and items per unit, and get directions |
| 💬 | **Private chat** | Message sellers without sharing your phone number. Chats delete themselves after the move |
| 🤝 | **Fair requests** | Buy at the listed price or make an offer. Sellers compare requests, counter, and accept, and the others wait in line |
| ⏱️ | **24-hour confirmation** | Accepted buyers confirm within 24 hours by sending the advance, or the item reopens to everyone in the building |
| 💵 | **Advance** | Sellers can ask for a small advance to lock in a serious buyer, and buyers can ask to change it. Payments happen outside the app |
| ✅ | **Move-in check** | On move-in day, check each item against the seller's photos. The balance adjusts automatically for anything missing |
| 🗂️ | **History** | Look back at past handoffs: every item bought or sold, its amount, and how it ended |
| 🔔 | **Real-time alerts** | Push notifications for every change, shown in Boston time and your local time |
| 🌗 | **Accessible by design** | Light and dark themes, WCAG 2.1 AA contrast, screen-reader labels, and plain language |

> Handoff **never processes, holds, or refunds money**. All payments are made directly between students.

## How it works

```mermaid
flowchart LR
    A[Sign in with<br/>Northeastern email] --> B[Add address,<br/>unit, move date]
    B --> C{Role}
    C -- Moving out --> D[Photograph items<br/>AI drafts listing]
    C -- Moving in --> E[Browse items<br/>in your building]
    D --> F[Compare requests<br/>accept + set advance]
    E --> G[Buy or<br/>offer a price]
    G --> F
    F --> H[Buyer confirms<br/>within 24 h]
    H --> I[Advance paid<br/>item sold]
    I --> J[Move-in check<br/>against photos]
    J --> K([Balance paid<br/>handoff complete])
```

## Tech stack

| Layer | Technology |
|---|---|
| Mobile app | Flutter (Dart), one codebase for iOS and Android |
| State management | `provider` |
| Navigation | `go_router` with a persistent bottom tab bar |
| Authentication | Firebase Authentication (email-link sign-in, domain-restricted), plus a Cloud Function for the 6-digit code |
| Database | Cloud Firestore |
| Media | Cloud Storage |
| Image recognition | Firebase AI Logic (vision model) |
| Notifications | Firebase Cloud Messaging |
| Scheduled jobs | Cloud Functions (expiry, reminders, confirmation windows, chat cleanup) |
| Maps and places | Google Maps (`google_maps_flutter`) and Google Places autocomplete |
| Testing | `flutter_test` and Mockito, with a 70% coverage target on business logic |

## Architecture

Handoff uses a **feature-first layered architecture** that follows the [class diagram](class_diagram.md). UI and state stay inside each feature. All data access goes through repositories, so screens never talk to Firebase directly and every layer can be unit-tested with mocks.

```
Screens / Widgets  ──▶  Controllers (ChangeNotifier)  ──▶  Services (workflow logic)  ──▶  Repositories  ──▶  Firebase
```

```
lib/
├── main.dart
├── app/                  # App root, routing, dependency injection, Firebase setup
├── core/
│   ├── constants/        # Email domain, timers, Firestore paths
│   ├── theme/            # Light and dark themes
│   ├── utils/            # Validators, time formatter (Boston + local), money
│   ├── errors/
│   └── widgets/          # Shared UI components
├── data/
│   ├── models/           # User, Address, Unit, Handoff, Item, Request, Offer, Deal, Advance, ...
│   └── repositories/     # Repository interfaces; the only layer that touches Firestore and Storage
├── services/             # Auth, Listing, Browse, Request, Deal, MoveIn, Payment, Chat, Maps, ...
└── features/
    ├── auth/             # Sign in, enter code, complete profile
    ├── home/             # Every handoff the user is part of
    ├── address/          # Address, unit, and move date
    ├── listing/          # Photo capture, AI draft review, manage item
    ├── browse/           # Browse, item detail, sorting, map view, reporting
    ├── requests/         # Offers, requests, accept, confirmation
    ├── advance/          # Send and confirm the advance
    ├── my_items/         # Buying and selling lists
    ├── move_in/          # Move-in check and closing the handoff
    ├── chat/
    ├── alerts/
    └── profile/          # Profile, alert settings, history, help
test/                     # Mirrors lib/ (core, data, services, features)
functions/                # Cloud Functions
firestore.rules
storage.rules
```

## Getting started

### Prerequisites

The full list is in [requirements.txt](requirements.txt). In short:

- Flutter 3.47+ (stable) and Dart 3.13+
- Xcode 16+ with CocoaPods (iOS), Android Studio with SDK 34+ (Android)
- Node.js 20+, Firebase CLI, and FlutterFire CLI

### Setup

```bash
# 1. Clone and install packages
git clone <repo-url>
cd cs5520-online-fall26-finalproject-group-3
flutter pub get

# 2. Connect Firebase (generates lib/firebase_options.dart)
npm install -g firebase-tools
dart pub global activate flutterfire_cli
firebase login
flutterfire configure --platforms=android,ios

# 3. Run (the Maps key enables address autocomplete and the map;
#    without it, address search offers a few sample Boston addresses and the
#    map view shows the building's details without the map. The key needs
#    Places API (New), Maps SDK for iOS, and Maps SDK for Android enabled)
flutter run --dart-define=MAPS_API_KEY=<your-google-maps-api-key>

# Or keep your keys in secrets.json (git-ignored; copy secrets.example.json):
flutter run --dart-define-from-file=secrets.json
# (in VS Code, Run and Debug -> "Handoff" does the same)
```

### Quality checks

```bash
flutter analyze
flutter test --coverage
```

## Roadmap

- [x] Requirements, user research, and hi-fi wireframes
- [x] Project architecture
- [ ] Sign-in, profile, and address matching
- [ ] AI-assisted listings
- [ ] Browsing, chat, and requests
- [ ] Advance, My items, and move-in check
- [ ] Map view, history, alerts, reporting, and help
- [ ] Testing and usability study

**Planned for a future release:** pickup scheduling, Venmo and Zelle shortcuts, move-in undo, offline move-in check, building aliases, user reports, reliability records, localization, and banner ads.

## Documentation

| Document | Description |
|---|---|
| [Software Requirements Specification](handoff_srs.md) | User stories, functional and non-functional requirements, wireframes, project timeline |
| [App and Workflow Guide](Handoff_App_and_Workflow_Guide.md) | Screen-by-screen workflow, item and request states, privacy rules, data model |
| [Class Diagram](class_diagram.md) | Entities, repositories, and services, with fields, methods, and relationships |

## Team

Built for **CS 5520 Mobile Application Development** at **Northeastern University**, Fall 2026.

- **Sai Vardhan Reddy Pathuri**
- **Sai Dheekshit Reddy Antham**
