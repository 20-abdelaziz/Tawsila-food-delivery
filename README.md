<div align="center">

<img src="assets/images/tawsila_logo.png" alt="Tawsila logo" width="260" />

# Tawsila — Food Delivery App

**Good food, found fast.**

This food delivery app is built with Flutter and Firebase. It includes a smart meal recommender, an Arabic and English voice assistant, live order tracking and a full admin dashboard.

![Flutter](https://img.shields.io/badge/Flutter-3.29-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.7-0175C2?logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore%20%7C%20Storage-FFCA28?logo=firebase&logoColor=black)
![Platforms](https://img.shields.io/badge/Platforms-Android%20%7C%20iOS%20%7C%20Web%20%7C%20Desktop-F76B15)

</div>

---

## Demo

<p align="center">
  <a href="docs/demo.mp4"><img src="docs/demo.webp" width="300" alt="Demo video"></a>
  <br><sub>Sign in, order with a voucher and follow the order live. Recorded with demo data on the local Firebase emulators. <a href="docs/demo.mp4">Watch the full-quality video</a></sub>
</p>

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/01-login.jpg" width="220" /><br /><sub><b>Sign in</b></sub></td>
    <td align="center"><img src="docs/screenshots/02-home.jpg" width="220" /><br /><sub><b>Home</b></sub></td>
    <td align="center"><img src="docs/screenshots/03-restaurant.jpg" width="220" /><br /><sub><b>Restaurant menu</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/04-dish.jpg" width="220" /><br /><sub><b>Dish details</b></sub></td>
    <td align="center"><img src="docs/screenshots/05-cart.jpg" width="220" /><br /><sub><b>Cart with voucher</b></sub></td>
    <td align="center"><img src="docs/screenshots/06-order-tracking.jpg" width="220" /><br /><sub><b>Live order tracking</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/07-assistant.jpg" width="220" /><br /><sub><b>Tawsila Assistant</b></sub></td>
    <td align="center"><img src="docs/screenshots/08-voice-assistant.jpg" width="220" /><br /><sub><b>Voice assistant (Arabic)</b></sub></td>
    <td align="center"><img src="docs/screenshots/09-account.jpg" width="220" /><br /><sub><b>Account</b></sub></td>
  </tr>
</table>

### Desktop and web

<p align="center">
  <img src="docs/screenshots/10-desktop-login.jpg" width="49%" />
  <img src="docs/screenshots/11-admin-dashboard.jpg" width="49%" />
</p>

---

## Features

### For customers
- **Accounts:** sign up, sign in, reset your password and edit your profile.
- **Optional profile picture:** take one with the camera or pick one from the gallery, then change or remove it. You get a default avatar if you skip it.
- **Restaurants and dishes:** search, filter by cuisine, sort and save favorites.
- **Cart and checkout:** delivery, takeaway or dine-in, with discount vouchers and a clear breakdown of fees and totals.
- **Order tracking:** order status updates live, with order history and reorder.
- **Tawsila Assistant:** a chatbot that recommends meals based on your budget, cravings, diet and area.
- **Voice assistant:** speak or type commands in Arabic or English. It is built for elderly users and anyone who finds reading hard. It can:
  - move between screens ("open my orders" / "افتح طلباتي")
  - search for meals and restaurants ("دوّر على بيتزا")
  - suggest meals within a budget ("اقترح أكلة فراخ بأقل من 200")
  - add a dish to the cart, check the order status and answer common questions
  - read dish and restaurant details aloud

### For admins
- A dashboard with orders, revenue and customer stats.
- Manage restaurants, menu items, vouchers and order statuses.
- Admin rights come from a role stored on the user and are enforced by the Firestore security rules, not by the app UI.

---

## Tech stack

| Layer | Technology |
|-------|------------|
| UI | Flutter 3.29, Material 3, responsive layouts for mobile, tablet and desktop |
| Auth | Firebase Authentication (email and password) |
| Database | Cloud Firestore with role-based security rules |
| Files | Firebase Storage (profile pictures) |
| Voice | `speech_to_text`, `flutter_tts` |
| Media | `image_picker` |

---

## Getting started

```bash
git clone https://github.com/20-abdelaziz/Tawsila-food-delivery.git
cd Tawsila-food-delivery
flutter pub get
flutter run
```

### Run against the local Firebase emulators

```bash
firebase emulators:start --only auth,firestore,storage
flutter run -d chrome --dart-define=USE_EMULATOR=true
```

### Deploy security rules

```bash
firebase deploy --only firestore:rules
firebase deploy --only storage   # after Firebase Storage is enabled
```

### Create the first admin

Every account starts as a customer. To make one an admin:

1. Sign up in the app.
2. In the Firebase console (or the Emulator UI at http://localhost:4000), open Firestore and find the account under `users`.
3. Change its `role` field from `customer` to `admin`.

### Run the tests

```bash
flutter test
```

---

## Project structure

```
lib/
  app/        config, theme, navigation
  data/       starter catalog (restaurants, dishes, vouchers)
  logic/      pricing, meal recommender, voice command parser
  models/     data models
  pages/      screens (customer + admin)
  services/   auth, catalog, cart, orders, voice, profile photo
  widgets/    shared UI components
test/         unit and widget tests
docs/         screenshots
```

---

## Notes

- The Firebase keys in this repository identify the project and are not secrets. Access is controlled by the security rules. If you use your own project, also restrict its keys to your app IDs and domains.
- Voice recognition on the web needs Chrome or Edge and microphone permission.
- The screenshots use demo data on the local Firebase emulators.
