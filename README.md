<div align="center">

<img src="https://github.com/user-attachments/assets/8d2e042f-847d-41d7-9502-b9a97ac9e191" alt="SafePulse Logo" width="80" />


# SafePulse

### Intelligent Autonomous Accident Response System

**FYI Project — UMT (University of Management and Technology)**

*Bridging the Golden Hour Gap via Real-Time Sensor Fusion & Autonomous Emergency Dispatch*

**Team Harrington** · National Road Safety Hackathon 2026

[GitHub Repository](https://github.com/Dakshin10/roadsaftey_harrington_iitm.git) · [PDF Report](https://drive.google.com/file/d/1UZ5nKYkousN-IexGkGN3vsnsHu6UynHM/view?usp=drivesdk)

</div>

---

## Abstract

SafePulse is a dual-portal autonomous accident detection and emergency response system. It consists of:

1. **Mobile Application (Flutter)** — carried by everyday riders and commuters. Uses on-device sensor fusion (accelerometer, gyroscope, GPS) to automatically detect collisions and broadcast live distress coordinates.
2. **Command Center Dashboard (React)** — monitored by police dispatchers, medical response teams, and emergency fleets to dispatch assets, track responders, and audit golden-hour SLAs.

Upon detecting a collision, SafePulse initiates a failsafe sequence: voice alert → 10-second countdown → automatic broadcast of the victim's live location and medical profile to emergency contacts, nearby volunteers, and the command center — all without requiring any user interaction.

---

## System Architecture

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                              SAFEPULSE ARCHITECTURE                             │
└─────────────────────────────────────────────────────────────────────────────────┘

┌──────────────┐    ┌──────────────────┐    ┌──────────────────────────────────┐
│  1. SENSORS  │    │    2. CONTEXT     │    │         3. DETECTION             │
│              │    │                  │    │                                  │
│ Accelerometer│───▶│  Speed Monitor   │───▶│  Impact    Rotation  Inactivity  │
│  ~30Hz m/s²  │    │                  │    │  >18 m/s²  >5 rad/s  60s post   │
│              │    │  Riding Mode FSM │    │                                  │
│  Gyroscope   │    │  idle → riding   │    │      Confidence ≥ 0.70           │
│  ~30Hz rad/s │    │    → suspicious  │    │  40% impact + 30% orient        │
│              │    │                  │    │         + 30% inactivity         │
│  GPS         │    │  Activates at    │    └────────────────┬─────────────────┘
│  Continuous  │    │  >20 km/h (5s)   │                     │
└──────────────┘    └──────────────────┘                     ▼
                                                ┌────────────────────────┐
                                                │ 4. EMERGENCY PIPELINE  │
                                                │                        │
                                                │ Voice Alert (TTS)      │
                                                │        ↓               │
                                                │ 10s Countdown          │
                                                │  (Cancel → safe)       │
                                                │        ↓               │
                                                │ Severity Score         │
                                                │  (Sigmoid weighted)    │
                                                │        ↓               │
                                                │ SMS Dispatch           │
                                                │  (Maps link + %)      │
                                                │        ↓               │
                                                │ Firestore Write        │
                                                │  (Incident doc)        │
                                                └───────────┬────────────┘
                                                            │
                    ┌───────────────────────────────────────┴──────────────────┐
                    ▼                                                          ▼
    ┌───────────────────────────┐                      ┌──────────────────────────┐
    │  5. DATABASE (Firestore)  │                      │   6. HELPER NETWORK      │
    │                           │                      │                          │
    │  incidents                │                      │  Geohash Index (9-char)  │
    │    coords, severity,      │                      │  Radius Search           │
    │    status                 │                      │    20→50→100→200m        │
    │                           │                      │  Max 3 responders        │
    │  helpers                  │                      │  Haversine distance      │
    │    geohash, presence      │                      │  Reputation scoring      │
    │                           │                      │  ETA ≈ 5 km/h           │
    │  missions                 │                      └──────────────────────────┘
    │    helper ↔ incident      │
    │                           │
    │  users                    │
    │    medical profile,       │
    │    emergency contacts     │
    │                           │
    │  Auth-gated reads         │
    │  Owner/Admin writes       │
    │  Role-based rules         │
    └───────────────────────────┘
                    │
                    ▼
    ┌───────────────────────────┐
    │ 7. COMMAND CENTER (React) │
    │                           │
    │  Live Map                 │
    │  Dispatch UI              │
    │  Analytics                │
    │                           │
    │  Firestore onSnapshot     │
    │  (Separate repo)          │
    └───────────────────────────┘
```

**Data Flow:** `Phone Sensors → Detection Engine → Emergency Pipeline → Firebase Firestore (direct) → Dashboard (onSnapshot)`

---

## Problem Statement

Road accidents frequently leave victims unconscious or seriously injured, making it impossible for them to manually call for help. Most existing emergency solutions depend on manual interaction — pressing an SOS button, opening an app, or making a phone call. These approaches fail during severe accidents where victims cannot interact with their devices.

SafePulse solves this with a fully automated system that detects accidents and initiates emergency response without any user intervention.

---

## Proposed Solution

- **Automatic Detection** — actively monitors physical forces using on-device mobile sensors
- **Multi-Signal Verification** — validates accidents through three-factor correlation before triggering alerts
- **Safety Countdown** — launches a local countdown overlay with TTS warnings to prevent false alarms
- **Failsafe Broadcast** — automatically alerts emergency contacts and dispatches rescuers if the victim is unresponsive
- **Live Telemetry & Tracking** — shares live location in real time with responders via Firestore
- **Helper Crowdsourcing** — notifies nearby volunteers dynamically using a geohash proximity network

---

## Accident Detection Logic

The system relies on multiple sensor signals. An emergency condition is triggered when:

| Signal | Condition | Details |
|--------|-----------|---------|
| **Sudden Impact** | `> 18.0 m/s²` | High G-force deceleration, requires 2 consecutive samples, 5s cooldown |
| **Abnormal Orientation** | `> 5.0 rad/s` | Sustained angular velocity change for 2 seconds |
| **Victim Inactivity** | `< 1.0 m/s²` for 60s | Lack of motion post-impact |

### Severity & Confidence Math

Severity is modeled using weighted sigmoid functions:

```
S_impact       = 1 / (1 + e^(-1.5 · (A_mag - 3.0)))
S_orientation  = 1 / (1 + e^(-1.0 · (Ω_mag - 4.0)))
S_speed        = 1 / (1 + e^(-0.1 · (V_pre - 60.0)))
S_inactivity   = min(T_inactive / 60.0, 1.0)
```

**Final Score** = `0.40 × S_impact + 0.25 × S_orientation + 0.20 × S_inactivity + 0.15 × S_speed`

| Level | Score | Example |
|-------|-------|---------|
| CRITICAL | ≥ 0.78 | High-speed collision, significant rotation, complete inactivity |
| HIGH | ≥ 0.55 | Moderate-speed collision, abnormal post-impact orientation |
| MEDIUM | ≥ 0.30 | Low-speed crash or slide |
| LOW | < 0.30 | Minor bump or drop |

---

## Emergency Response Flow

1. **Accident Detected** — on-device sensor fusion flags a threshold breach
2. **10-Second Countdown** — fullscreen blood-red alert overlay with TTS: *"Emergency detected. An accident alert is being sent. Tap Cancel if you are okay."*
3. **User Action** — rider can tap CANCEL within 10 seconds if it's a false alarm
4. **Automatic Escalation** (if countdown expires without response):
   - SMS notifications sent to emergency contacts with GPS coordinates + Google Maps link
   - Incident stored in Firestore
   - Geohash search triggered to notify nearby online volunteers
   - Live location tracking begins (GPS updates every 10s to Firestore)

---

## Core Features

| Feature | Description |
|---------|-------------|
| **Automatic Accident Detection** | Sensor fusion (accelerometer + gyroscope + GPS) identifies accidents without user interaction |
| **Emergency SMS Alerts** | Sends victim's location, coordinates, and Google Maps link to emergency contacts |
| **Live Location Tracking** | Responders track the victim in real time via continuous Firestore updates |
| **Nearby Helper Network** | Alerts volunteer responders within geohash radius of the incident |
| **False Alarm Prevention** | 10-second cancellation countdown with voice feedback before sending alerts |
| **Medical ID & QR Code** | First responders can access blood group, allergies, conditions, and contacts |
| **Safety Score Monitoring** | Real-time safety score with auto-SOS trigger when score drops below 30 |
| **Profile-First Flow** | New users must complete medical profile before accessing the app |

---

## Mobile App Screens

The Flutter app uses a dark glassmorphism design with frosted blur effects (Inter font family, `#0D0D0D` background).

**5-Tab Navigation:**

| Tab | Screen | Purpose |
|-----|--------|---------|
| Home | `home_screen.dart` | Protection toggle (shield button), live sensor tiles (accel/gyro/speed/GPS), SOS FAB |
| Monitoring | `monitoring_screen.dart` | Real-time safety score, sensor graphs, OpenStreetMap with user marker, Plus Code |
| Volunteer | `volunteer_screen.dart` | Responder toggle, impact stats, how-it-works guide, incident history |
| Alerts | `alerts_screen.dart` | Firestore incident feed with severity badges |
| Profile | `profile_screen.dart` | Avatar, medical info cards, emergency contacts, settings, sign out |

**Overlay Screens:**
- **Accident Detected** — crash alert with countdown ring, "SEND HELP NOW" / "I AM SAFE" buttons
- **Alert Sent** — confirmation with dispatch status, live map, share location

**Other Screens:**
- Auth (login/signup with glass card form)
- Medical ID editor (first-setup flow gate)
- Incidents timeline
- Volunteer alert (incoming dispatch for volunteers)
- Simulated lock screen (medical card + QR scanner demo)

---

## Technology Stack

| Component | Technology |
|-----------|------------|
| Mobile Application | Flutter (Dart) — Android & iOS |
| Database | Google Cloud Firestore (direct reads/writes, no backend) |
| Authentication | Firebase Auth (email + password) |
| Maps & Navigation | OpenStreetMap via `flutter_map` + `latlong2` (no API key) |
| SMS Alerts | `url_launcher` sms: URI scheme (native SMS app) |
| Voice Alerts | `flutter_tts` (en-IN) |
| Command Center | React (Firestore `onSnapshot` listeners) |
| AI Severity (Future) | YOLO object detection for visual crash assessment |

### Key Packages

| Package | Purpose |
|---------|---------|
| `firebase_core` / `cloud_firestore` | Cloud database sync |
| `sensors_plus` | Accelerometer & gyroscope access (~30Hz) |
| `geolocator` | High-precision GPS with continuous tracking |
| `flutter_tts` | Voice alert speech synthesis |
| `flutter_map` / `latlong2` | OpenStreetMap rendering |
| `url_launcher` | SMS dispatch & map navigation deep links |

---

## Database Design (Firestore)

### `incidents`
```json
{
  "latitude": 12.9716,
  "longitude": 77.5946,
  "victimLat": 12.9718,
  "victimLng": 77.5948,
  "timestamp": "2026-05-30T14:00:00Z",
  "status": "ACTIVE",
  "confidence": 0.88,
  "severity": "CRITICAL",
  "severityScore": 0.812,
  "plusCode": "7J4VXQCG+Q4",
  "trackingActive": true,
  "helperSlots": 1,
  "helperRequestOpen": true,
  "acceptedHelpers": [{ "uid": "...", "name": "...", "distanceMeters": 450.2 }],
  "dispatchedResources": [{ "type": "ambulance", "dispatchedAt": "..." }]
}
```

### `helpers`
```json
{
  "uid": "helper_101",
  "name": "Arjun Kumar",
  "status": "ONLINE",
  "geohash": "tdr1v7mqu",
  "reputationScore": 4.85,
  "latitude": 12.9720,
  "longitude": 77.5930
}
```

### `missions`
```json
{
  "incidentId": "incident_100",
  "helperId": "helper_101",
  "status": "EN_ROUTE"
}
```

### `users/{uid}`
```json
{
  "fullName": "...",
  "age": 25,
  "bloodGroup": "O+",
  "conditions": [],
  "allergies": [],
  "medications": [],
  "contacts": [{ "name": "...", "phone": "+91..." }]
}
```

---

## Helper Network — 9-Grid Geohash Cascade

To maintain database efficiency, SafePulse queries volunteers using geohashes rather than scanning raw coordinates:

1. **Precision Toggling** — 6-char geohash prefix for ≤1.5 km radius (1.2 km × 0.6 km cell), 5-char prefix for larger searches (4.9 km × 4.9 km)
2. **Neighbor Generation** — generates 8 jitter-offset coordinates in each compass direction, encodes into geohashes for surrounding cells
3. **Firestore Prefix Query** — queries across 9 geohash cells for `ONLINE` helpers
4. **Distance Filtering** — Haversine distance from incident center, sorted by proximity, max 3 responders

---

## UI Design System

Dark glassmorphism aesthetic with frosted blur effects.

| Token | Hex | Usage |
|-------|-----|-------|
| `background` | `#0D0D0D` | App background |
| `surface` | `#131313` | Surface / nav bars |
| `surfaceContainer` | `#201F1F` | Card backgrounds |
| `surfaceContainerHigh` | `#2A2A2A` | Elevated cards, inputs |
| `primary` | `#FFFFFF` | Primary text, icons |
| `onSurfaceVariant` | `#C4C7C8` | Secondary text |
| `outlineVariant` | `#444748` | Borders, dividers |
| `secondaryContainer` | `#C5020B` | Critical / SOS red accent |
| `secondary` | `#FFB4AA` | Soft red text |
| `tertiaryContainer` | `#72FE88` | Success green |
| `warning` | `#F59E0B` | Warning amber |
| `volunteerPurple` | `#8B5CF6` | Volunteer accent |

**Branding:** "Safe" in white + "Pulse" in red `#C5020B`

---

## Privacy & Safety

- **Minimal Tracking** — live location shared only after an active incident is confirmed
- **Opt-In Network** — volunteer notifications are entirely opt-in
- **Anonymity** — no personal identity details exposed to the volunteer network
- **Consented Capture** — device camera used only with explicit user consent

---

## Limitations

- Sensor baseline thresholds vary across different device hardware
- Extreme drops or sports maneuvers could trigger rare false positives
- Complete hardware destruction upon high-impact crashes prevents data transmission
- Continuous sensor queries require optimized background thread processing

---

## Future Scope

- Hospital & trauma team integration for victim severity sharing
- Police command center direct dispatch integration
- Government highway safety camera integration
- AI severity estimation via YOLO models on-device camera feeds
- Offline mesh networking for areas with poor cellular coverage
- FCM push notifications via Firebase Cloud Functions
- Background crash detection (`flutter_background_service`)

---

## Repository Structure

```
roadsaftey_harrington_iitm/
├── app/                        # Flutter Mobile Client
│   ├── lib/
│   │   ├── accident_detection/ # Motion, orientation, inactivity analyzers
│   │   ├── context_awareness/  # GPS speed → riding mode FSM
│   │   ├── emergency_handling/ # Pipeline: alert → countdown → dispatch
│   │   ├── helper_network/     # Geohash queries, Haversine filtering
│   │   ├── services/           # Auth, tracking, TTS, medical ID, maps
│   │   └── ui/                 # Theme, components, all screens
│   └── android/                # Android platform config
├── frontend_dashboard/         # React Command Center Dashboard
├── backend/                    # Flask WebSocket Server (legacy)
├── models/                     # ML Models (future scope)
├── assets/                     # Graphics & static resources
└── firestore.rules             # Firestore security rules
```

---

## Getting Started

### Flutter App
```bash
cd app
flutter pub get
flutter run
```

### Build Debug APK
```bash
cd app
flutter build apk --debug
```

### React Dashboard
```bash
cd frontend_dashboard
npm install
npm start
```

### Firebase Setup
1. Firebase project `safe-pulse-7409c` with Email/Password auth enabled
2. Cloud Firestore enabled
3. `google-services.json` in `app/android/app/`
4. (iOS) `GoogleService-Info.plist` in `app/ios/Runner/`

---

<div align="center">

**SafePulse** — *Because every second counts during the Golden Hour.*

**Team Harrington** · UMT · 2026

</div>
