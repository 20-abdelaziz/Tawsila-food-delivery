# Tawsila — Food Delivery App

Tawsila is a Flutter food delivery app backed by Firebase. It runs on Android, iOS, web and desktop.

## Features

- **Accounts:** sign up, sign in, password reset and a profile you can edit. Admin rights come from a role stored on the user, not from the app.
- **Catalog:** restaurants and dishes with search, cuisine filters, sorting and favorites.
- **Cart and checkout:** vouchers, delivery fee and order totals.
- **Orders:** order history with live status and reorder.
- **Tawsila Assistant:** a chatbot that recommends meals from your budget, cravings and diet.
- **Voice assistant (Arabic and English):** opens screens, searches meals, adds to the cart, tells you your order status and reads dish details aloud.
- **Profile picture (optional):** take one with the camera or pick one from the gallery, change it, or remove it.
- **Admin dashboard:** manage restaurants, dishes, orders and vouchers.

## Tech stack

- Flutter 3.29 / Dart 3.7
- Firebase Auth, Cloud Firestore and Firebase Storage
- `speech_to_text`, `flutter_tts` and `image_picker`

## Getting started

```bash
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

## Project structure

```
lib/
  app/        config, theme, navigation
  data/       seed data
  logic/      pricing, recommender, voice command parser
  models/     data models
  pages/      screens (customer + admin)
  services/   auth, catalog, cart, orders, voice, profile photo
  widgets/    shared UI components
test/         unit and widget tests
```

## Tests

```bash
flutter test
```

## Notes

- Before you make this repository public, restrict the Firebase API keys in Google Cloud Console to your app IDs and domains.
- Voice recognition on the web needs Chrome or Edge and microphone permission.
