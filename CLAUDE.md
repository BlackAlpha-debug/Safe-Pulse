# Safe Pulse -- Intelligent Accident Response System

## Project Overview

Automated road accident detection and emergency response system. Two-part architecture: Flutter mobile app + React command center dashboard. No backend server -- all data flows through Firebase directly.

## Architecture

```
Phone Sensors -> Detection Engine -> Emergency Pipeline -> Firebase Firestore (direct) -> Dashboard (onSnapshot)
```

### Flutter App (`app/`)
- **SDK**: Flutter >=3.10.7, Dart <4.0.0
- **Entry**: `app/lib/main.dart` -- initializes Firebase, gates on FirebaseAuth, builds DetectionEngine + EmergencyService
- **Package name**: `roadsos_app` (internal only -- user-visible name is "Safe Pulse")
- **Auth**: Firebase Auth (email + password)
- **Database**: Direct Firestore reads/writes (no backend middleman)
- **Map**: OpenStreetMap via `flutter_map` + `latlong2` (no API key needed)

### Dashboard (`frontend_dashboard/`)
- **Framework**: React
- **Data**: Should use Firestore `onSnapshot` listeners (migration from REST/Socket.IO pending)

## UI Design System

Dark glass-card aesthetic. GlassCard uses solid semi-transparent fill (no BackdropFilter blur -- removed for performance).

### Theme Toggle
Dark/light mode toggle via `ThemeNotifier` (ValueNotifier in `main.dart`, global `themeNotifier`). Toggle button is in the shared AppBar (sun/moon icon). `LifePulseColors` for dark, `LifePulseColorsLight` for light. `MaterialApp` uses `theme`/`darkTheme`/`themeMode` pattern.

### AppColors Resolver (`lib/ui/theme.dart`)
All screen files use `AppColors.tokenName(context)` instead of `LifePulseColors.X` directly. `AppColors` checks `Theme.of(context).brightness` and returns the correct dark/light value. This ensures the entire app responds to the theme toggle, not just the AppBar and bottom nav. `LifePulseColors` and `LifePulseColorsLight` are still the source-of-truth color definitions; `AppColors` is the runtime resolver. `simulated_lock_screen.dart` is the only screen that still uses `LifePulseColors` directly (intentionally dark-only).

### Color Palette (`lib/ui/theme.dart` -- `LifePulseColors`)
| Token | Hex | Usage |
|-------|-----|-------|
| `background` | `#0D0D0D` | App background |
| `surface` | `#131313` | Surface/nav bars |
| `surfaceContainer` | `#201F1F` | Card backgrounds |
| `surfaceContainerHigh` | `#2A2A2A` | Elevated cards, inputs |
| `surfaceContainerHighest` | `#353534` | Highest elevation |
| `primary` | `#FFFFFF` | Primary text, icons |
| `onSurfaceVariant` | `#C4C7C8` | Secondary text |
| `outlineVariant` | `#444748` | Borders, dividers |
| `secondaryContainer` | `#C5020B` | Critical/SOS red accent |
| `secondary` | `#FFB4AA` | Soft red text |
| `tertiaryContainer` | `#72FE88` | Success green |
| `tertiaryFixedDim` | `#53E16F` | Live status green |
| `warning` | `#F59E0B` | Warning amber |
| `volunteerPurple` | `#8B5CF6` | Volunteer accent |

**Light theme** (`LifePulseColorsLight`): background `#F5F5F5`, surface `#FFFFFF`, primary `#1A1A1A`, secondaryContainer `#C5020B` (same red accent).

### Shared AppBar (`lib/ui/shared_app_bar.dart`)
All 5 tab screens use `buildSafePulseSliverAppBar(context)` -- consistent SafePulse branding (security icon + "Safe" white + "Pulse" red) with a dark/light mode toggle button in the actions. No per-screen AppBar customization.

### Component Library (`lib/ui/components.dart`)
- `GlassCard` -- solid semi-transparent container with border (blur parameter kept in constructor but unused for performance). Defaults resolve via `AppColors.glassCardFill(context)` / `AppColors.glassCardBorder(context)` for theme awareness.
- `CountdownRing` -- circular progress countdown for emergencies
- `StatusDotLive` -- animated pulsing live indicator dot
- `SosPulseShield` -- pulsing shield icon for protection status
- `LiveMapPreview` -- stylized map preview widget

### Screen Architecture

**5-Tab Navigation** (`lib/ui/app_shell.dart`):
1. **Home** (`home_screen.dart`) -- protection toggle (shield button), live sensor tiles (accelerometer, gyroscope, speed, GPS) that activate only when protection is on, quick stats, recent activity, SOS FAB
2. **Monitoring** (`monitoring_screen.dart`) -- real-time safety score, sensor graphs, live OpenStreetMap with user marker, Plus Code location, SOS auto-trigger when score < 30
3. **Volunteer** (`volunteer_screen.dart`) -- responder toggle, impact stats, how-it-works, incident history
4. **Alerts** (`alerts_screen.dart`) -- Firestore incident feed with severity badges
5. **Profile** (`profile_screen.dart`) -- avatar, medical info cards, emergency contacts, settings (Edit Medical ID, Incident History), sign out

**Overlay Screens** (shown via `showGeneralDialog` from AppShell):
- `accident_detected_screen.dart` -- redesigned crash alert with pulsing SOS orb (radial gradient + animated glow), countdown card with bottom progress bar, call mode toggle cards with icon containers, green "I AM SAFE" button, "SEND HELP NOW" red button. Uses `SingleTickerProviderStateMixin` for pulse animation.
- `alert_sent_screen.dart` -- confirmation with dispatch status, live map, share location
- `beacon_screen.dart` -- post-call inactivity beacon (dead-man's switch). Two phases: 10s countdown ("Are you okay?") then strobe (white/red alternating + flashlight SOS + loud TTS loop). Single tap dismisses. Shown when call ends via `EmergencyState.beaconing`.

**Other Screens**:
- `auth_screen.dart` -- login/signup with glass card form
- `medical_id_screen.dart` -- medical ID editor (also used for first-setup flow)
- `incidents_screen.dart` -- detailed incident timeline
- `volunteer_alert_screen.dart` -- incoming dispatch alert for volunteers
- `simulated_lock_screen.dart` -- bypass medical card + QR scanner demo

### Branding
- App name: **Safe Pulse** (displayed as "Safe" in white + "Pulse" in red `#C5020B`)
- Android label: `android:label="Safe Pulse"` in AndroidManifest.xml
- Internal package name remains `roadsos_app` (renaming would break Firebase config)

### Profile-First Flow
On first login/signup, users are routed to `MedicalIDScreen(isFirstSetup: true)` before accessing the main app. The `_ProfileGate` widget in `main.dart` checks `MedicalIDService().isProfileComplete` (requires fullName, bloodGroup, age > 0, and at least one contact with a phone number).

## Key Modules (Flutter App)

### Accident Detection (`lib/accident_detection/`)
Rule-based crash detection -- NO ML models. Three analyzers fed by sensor streams:
- **MotionAnalyzer**: impact > 18.0 m/s2, requires 2 consecutive samples, 5s cooldown
- **OrientationAnalyzer**: angular velocity > 5.0 rad/s sustained 2s
- **InactivityDetector**: < 1.0 m/s2 for 60s post-impact
- **DetectionEngine**: weighted confidence = 0.40*impact + 0.30*orientation + 0.30*inactivity, triggers at >= 0.70

### Context Awareness (`lib/context_awareness/`)
GPS speed -> riding mode state machine (idle/riding/suspicious). Detection engine only runs while riding (>20 km/h for 5s).

### Emergency Handling (`lib/emergency_handling/`)
Pipeline: voice alert -> 10s countdown -> auto emergency call -> severity scoring -> parallel SMS + Firestore write -> live tracking via Firestore updates.
- `CountdownManager.forceComplete()` -- skips remaining countdown and completes with `true` (used by "Send Help Now")
- `EmergencyService.skipCountdown()` -- calls forceComplete to immediately trigger the alert pipeline
- `EmergencyService.setCallMode(CallMode)` -- sets whether AI speaks or user speaks during emergency call
- Auto emergency call: places direct call to helpline via `flutter_phone_direct_caller`. Uses speakerphone + mic loopback strategy for TTS-over-call: sets `MODE_IN_CALL` + speakerphone on + maxes `STREAM_VOICE_CALL` and `STREAM_MUSIC` volume so mic picks up TTS and transmits it. Waits for actual OFFHOOK call state (via EventChannel) before speaking, with 15s timeout fallback. AI speaks victim details (name, location, speed, blood type, conditions, allergies) via `speakForCall()` with completion callbacks. Supports English and Urdu.
- Post-call beacon: after call ends (OFFHOOK→idle transition), emits `EmergencyState.beaconing` which shows `BeaconScreen` -- 10s inactivity countdown then strobe/TTS/flashlight alarm. Tap to dismiss.
Emergency contacts are read from the user's Firestore profile (MedicalIDService) at send time.

### Helper Network (`lib/helper_network/`)
Direct Firestore geohash queries (no backend). Cascading radius search, Haversine distance filter, max 3 responders, reputation scoring.

### Services (`lib/services/`)
- `auth_service.dart` -- Firebase Auth singleton (signIn, signUp, signOut)
- `live_tracking_service.dart` -- GPS updates every 10s written directly to Firestore incident doc
- `voice_alert_service.dart` -- TTS alerts (en-IN and ur), `speakCustom()` for general alerts, `speakForCall()` for emergency call messages (awaits completion, slightly faster rate 0.45)
- `plus_code_service.dart` -- Open Location Code encoder (pure Dart, with NaN/Infinity guards)
- `medical_id_service.dart` -- user medical profile loaded/saved from Firestore `users/{uid}`. Includes helplineNumber, region, vehicleInfo fields. Region-based default helplines (PK: 1122, US: 911, IN: 112, UK: 999, EU: 112) with user override.
- `auto_call_service.dart` -- direct emergency call via `flutter_phone_direct_caller` (ACTION_CALL), speakerphone loopback via platform channel (`com.safepulse/audio`), waits for OFFHOOK via EventChannel (`com.safepulse/call_state`), TTS victim details in English/Urdu with completion-based repeat. Falls back to dialer if CALL_PHONE permission denied.
- `map_navigation_service.dart` -- launches Google Maps/Apple Maps for navigation

## Database (Firestore)

Four collections:
- **`users/{uid}`**: fullName, age, gender, bloodGroup, conditions, allergies, medications, address, preferredHospital, contacts[], helplineNumber, region, vehicleInfo, language
- **`incidents`**: latitude, longitude, victimUid, severity, status (ACTIVE/RESPONDING/RESOLVED/CRITICAL), confidence, plusCode, trackingActive, victimLat/victimLng, acceptedHelpers[], dispatchedResources[]
- **`helpers/{uid}`**: name, phone, geohash (9-char), status (ONLINE/OFFLINE/BUSY), reputationScore, latitude, longitude
- **`missions`**: incidentId, helperId, status (ASSIGNED/EN_ROUTE/ON_SCENE/COMPLETED/ABANDONED)

Security rules in `firestore.rules` -- users/{uid} owner-only, incidents auth-gated, helpers owner-write.

## Sensors

| Sensor | Package | Rate | Permission |
|--------|---------|------|------------|
| Accelerometer | `sensors_plus` | uiInterval (~30Hz) | None needed |
| Gyroscope | `sensors_plus` | uiInterval (~30Hz) | None needed |
| GPS | `geolocator` | Continuous (distanceFilter: 10m), 2-min refresh timer on monitoring tab | ACCESS_FINE_LOCATION |

## Home Screen Sensor Behavior

Sensors are **inactive by default**. They only start when the user taps the shield button to activate protection:
- Accelerometer: shows magnitude in G (divided by 9.81)
- Gyroscope: shows angular velocity in deg/s (multiplied by 180/pi)
- Speed: derived from GPS position (`speed * 3.6` for km/h)
- GPS: shows "Offline" when inactive, "Acquiring..." when starting, "Precise" once position obtained
- All tiles show "--" when protection is off; LIVE badge appears only with real data

When protection is paused/stopped, all sensor subscriptions are cancelled and values reset.

## Monitoring Screen Safety Score & SOS

- Safety score defaults to 94 when engine is not running (prevents false red screen)
- When score drops below 30, an SOS is auto-triggered via `globalDetectionEngine.simulateEvent(EngineEvent.accidentDetected)`
- SOS resets when score recovers above 30
- Map uses `flutter_map` with OpenStreetMap tiles and a red marker at user position
- Location refreshes every 2 minutes via periodic timer
- Plus Code encoding has NaN/Infinity guards to prevent crashes

## Performance Optimizations

- **No BackdropFilter**: removed from GlassCard and bottom nav bar to eliminate GPU blur rasterization
- **Sensor UI throttle**: setState throttled to ~5Hz (200ms interval) on HomeScreen and MonitoringScreen
- **Tab visibility**: HomeScreen and MonitoringScreen accept `isActive` flag; hidden tabs pause sensor streams, GPS, animations, and timers
- **GPS distanceFilter**: set to 10m (fires only on meaningful movement)
- **Chart timer**: MonitoringScreen chart updates at 500ms (not 200ms)
- **shouldRepaint**: MonitoringScreen chart painter compares values instead of returning true

## What Does NOT Exist Yet

- No ML models (models/ directory is empty). YOLO severity estimation is future scope only.
- FCM push notifications (notification_service.dart is a placeholder -- implement via Firebase Cloud Functions)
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
5. (iOS) Download `GoogleService-Info.plist` -> place in `app/ios/Runner/`

## Commands

```bash
# Flutter app
cd app && flutter pub get && flutter run

# Build debug APK
cd app && flutter build apk --debug

# Install on connected device/emulator
cd app && flutter install --debug

# Dashboard
cd frontend_dashboard && npm install && npm start
```

## Dev Notes

- No Flask backend needed -- the app writes directly to Firestore
- The app serves Rider + Volunteer roles via 5-tab bottom navigation
- Severity uses sigmoid-weighted scoring, not ML -- see `core/severity_engine.dart`
- Geohash precision is 9 characters (~4.77m cells)
- Emergency SMS uses `url_launcher` sms: URI scheme (opens native SMS app)
- Plus Codes are a pure Dart implementation -- no Google API needed
- OpenStreetMap tiles are free, no API key required
- Firebase Spark (free) plan supports the full deployment
- Flutter SDK path on this machine: `/Users/qasimfawad/Downloads/flutter/bin/flutter`
- Physical device: Infinix X6881 (device ID: 12998704A5001645, 320px width)
- Android emulator: `emulator-5554` (Pixel 9 Pro API 37)
- Small-screen overflow: profile section headers use `Flexible` + ellipsis; accident screen content is scrollable via `SingleChildScrollView`
- PUB_CACHE set to `D:\PubCache` (must be on same drive as project to avoid Kotlin incremental compiler path errors)
- Platform channels: `com.safepulse/audio` MethodChannel (speakerphone, `configureCallAudio`/`restoreCallAudio`, torch, volume, brightness, wakelock), `com.safepulse/call_state` EventChannel (idle/ringing/offhook)
- Android permissions: CALL_PHONE (direct emergency calls), READ_PHONE_STATE (call state detection), ACCESS_FINE_LOCATION, CAMERA (flashlight), MODIFY_AUDIO_SETTINGS (speakerphone + audio mode)
- `EmergencyState` enum: `idle → countdown → alerting → completed → beaconing → completed/idle` (also `cancelled`)
- Dual language support: English (en) and Urdu (ur) via `lib/ui/language.dart` (`S.get()` lookup, `languageNotifier` ValueNotifier)
