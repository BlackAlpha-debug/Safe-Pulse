# RoadSOS — Intelligent Accident Response System

## Project Overview

Automated road accident detection and emergency response system for the National Road Safety Hackathon 2026 (Team Harrington, IIT Madras). Two-part architecture: Flutter mobile app + React command center dashboard. No backend server — all data flows through Firebase directly.

## Architecture

```
Phone Sensors → Detection Engine → Emergency Pipeline → Firebase Firestore (direct) → Dashboard (onSnapshot)
```

### Flutter App (`app/`)
- **SDK**: Flutter >=3.10.7, Dart <4.0.0
- **Entry**: `app/lib/main.dart` — initializes Firebase, gates on FirebaseAuth, builds DetectionEngine + EmergencyService
- **Package name**: `roadsos_app`
- **Auth**: Firebase Auth (email + password)
- **Database**: Direct Firestore reads/writes (no backend middleman)
- **Map**: OpenStreetMap via `flutter_map` + `latlong2` (no API key needed)

### Dashboard (`frontend_dashboard/`)
- **Framework**: React
- **Data**: Should use Firestore `onSnapshot` listeners (migration from REST/Socket.IO pending)

## Key Modules (Flutter App)

### Accident Detection (`lib/accident_detection/`)
Rule-based crash detection — NO ML models. Three analyzers fed by sensor streams:
- **MotionAnalyzer**: impact > 18.0 m/s², requires 2 consecutive samples, 5s cooldown
- **OrientationAnalyzer**: angular velocity > 5.0 rad/s sustained 2s
- **InactivityDetector**: < 1.0 m/s² for 60s post-impact
- **DetectionEngine**: weighted confidence = 0.40*impact + 0.30*orientation + 0.30*inactivity, triggers at >= 0.70

### Context Awareness (`lib/context_awareness/`)
GPS speed → riding mode state machine (idle/riding/suspicious). Detection engine only runs while riding (>20 km/h for 5s).

### Emergency Handling (`lib/emergency_handling/`)
Pipeline: voice alert → 10s countdown → severity scoring → parallel SMS + Firestore write → live tracking via Firestore updates.
Emergency contacts are read from the user's Firestore profile (MedicalIDService) at send time.

### Helper Network (`lib/helper_network/`)
Direct Firestore geohash queries (no backend). Cascading radius search, Haversine distance filter, max 3 responders, reputation scoring.

### Services (`lib/services/`)
- `auth_service.dart` — Firebase Auth singleton (signIn, signUp, signOut)
- `live_tracking_service.dart` — GPS updates every 10s written directly to Firestore incident doc
- `voice_alert_service.dart` — TTS alerts (en-IN)
- `plus_code_service.dart` — Open Location Code encoder (pure Dart)
- `medical_id_service.dart` — user medical profile loaded/saved from Firestore `users/{uid}`
- `map_navigation_service.dart` — launches Google Maps/Apple Maps for navigation

## Database (Firestore)

Four collections:
- **`users/{uid}`**: fullName, age, gender, bloodGroup, conditions, allergies, medications, address, preferredHospital, contacts[]
- **`incidents`**: latitude, longitude, victimUid, severity, status (ACTIVE/RESPONDING/RESOLVED/CRITICAL), confidence, plusCode, trackingActive, victimLat/victimLng, acceptedHelpers[], dispatchedResources[]
- **`helpers/{uid}`**: name, phone, geohash (9-char), status (ONLINE/OFFLINE/BUSY), reputationScore, latitude, longitude
- **`missions`**: incidentId, helperId, status (ASSIGNED/EN_ROUTE/ON_SCENE/COMPLETED/ABANDONED)

Security rules in `firestore.rules` — users/{uid} owner-only, incidents auth-gated, helpers owner-write.

## Sensors

| Sensor | Package | Rate | Permission |
|--------|---------|------|------------|
| Accelerometer | `sensors_plus` | ~50Hz (gameInterval) | None needed |
| Gyroscope | `sensors_plus` | ~50Hz | None needed |
| GPS | `geolocator` | On 5m movement | ACCESS_FINE_LOCATION |

## What Does NOT Exist Yet

- No ML models (models/ directory is empty). YOLO severity estimation is future scope only.
- FCM push notifications (notification_service.dart is a placeholder — implement via Firebase Cloud Functions)
- Dashboard migration to Firestore onSnapshot (currently still has REST/Socket.IO code)
- Background crash detection while app is backgrounded (needs `flutter_background_service`)

## Firebase Project

- **Project ID**: `safe-pulse-7409c`
- **Project Number**: `901172683700`
- **Storage Bucket**: `safe-pulse-7409c.firebasestorage.app`
- **Android App ID**: `1:901172683700:android:4628aafcb393d8a5f6c8e1`
- **Package Name**: `com.example.roadsos_app`

## Setup Requirements

1. Firebase project `safe-pulse-7409c` is created
2. Enable Authentication (Email/Password) in Firebase Console
3. Enable Cloud Firestore in Firebase Console
4. `google-services.json` is placed in `app/android/app/` (DONE)
5. (iOS) Download `GoogleService-Info.plist` → place in `app/ios/Runner/`

## Commands

```bash
# Flutter app
cd app && flutter pub get && flutter run

# Dashboard
cd frontend_dashboard && npm install && npm start
```

## Dev Notes

- No Flask backend needed — the app writes directly to Firestore
- The app serves Rider + Volunteer roles via bottom tab navigation
- Severity uses sigmoid-weighted scoring, not ML — see `core/severity_engine.dart`
- Geohash precision is 9 characters (~4.77m cells)
- Emergency SMS uses `url_launcher` sms: URI scheme (opens native SMS app)
- Plus Codes are a pure Dart implementation — no Google API needed
- OpenStreetMap tiles are free, no API key required
- Firebase Spark (free) plan supports the full deployment
