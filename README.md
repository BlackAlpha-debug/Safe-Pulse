# 🚨 RoadSOS — Autonomous Accident Detection & Crowdsourced Rescue Network

<div align="center">
  <p align="center">
    <strong>"Help reaches people even when they cannot ask for it."</strong>
  </p>

  <p align="center">
    <img src="https://img.shields.io/badge/Platform-Flutter%20%7C%20Dart-02569B?style=for-the-badge&logo=flutter" alt="Flutter Badge" />
    <img src="https://img.shields.io/badge/Backend-Flask%20%7C%20Python-3776AB?style=for-the-badge&logo=python&logoColor=white" alt="Flask Badge" />
    <img src="https://img.shields.io/badge/Frontend-React.js-61DAFB?style=for-the-badge&logo=react" alt="React Badge" />
    <img src="https://img.shields.io/badge/Realtime-Socket.io-010101?style=for-the-badge&logo=socketdotio" alt="SocketIO Badge" />
    <img src="https://img.shields.io/badge/Database-Firestore-FFCA28?style=for-the-badge&logo=firebase" alt="Firebase Badge" />
  </p>

  <p align="center">
    <a href="#-system-design">System Design</a> •
    <a href="#-detection-pipeline">Detection Pipeline</a> •
    <a href="#-real-time-communications">Real-Time Sockets</a> •
    <a href="#-volunteer-geohash-cascade">Geohash Cascade</a> •
    <a href="#-api-documentation">API Specs</a> •
    <a href="#-installation--running">Quick Start</a>
  </p>
</div>

---

## 📌 Project Overview

RoadSOS is a production-grade, autonomous accident detection and emergency response system. It bridges the critical communication gap that occurs during the **Golden Hour** (the first 60 minutes after impact) when road traffic accident victims are frequently unconscious or physically unable to summon assistance.

By shifting emergency coordination from manual SOS buttons to an autonomous on-device sensor fusion engine, RoadSOS instantly translates physical collisions into secure, real-time command center alerts and geolocated volunteer notifications.

---

## 💔 The Problem & The Mission

Every **4 minutes**, someone dies on a road in India. Globally, traffic accidents claim over **1.19 million lives** annually. 

1. **Unconscious Victims**: Existing safety applications rely on manual "Hold to send SOS" features. If a rider is unconscious, these systems are useless.
2. **The bystander Dilemma**: Passerby assistance is delayed, inconsistent, or hindered by the fear of legal liability.
3. **Information Lag**: Emergency command centers receive delayed, inaccurate locations, losing critical minutes attempting to locate the crash site.

**RoadSOS removes the human dependency from the emergency loop.** The moment an impact is confirmed, the system initiates a localized voice countdown. If the rider cannot cancel it, the platform takes immediate action: broadcasting GPS coordinates, calculating impact severity, alerting emergency contacts, and dispatching nearby registered volunteers.

---

## 🏗️ System Architecture

```mermaid
graph TB
    subgraph Mobile Device [Flutter Rider App]
        A[Raw Sensors: Accel / Gyro / GPS] --> B[Motion & Orientation Analyzers]
        B --> C[Inactivity Detector]
        C --> D[On-Device Detection Engine]
        D -->|Validates Impact| E[15s Countdown Overlay]
        E -->|No Cancellation| F[VoiceAlert Service]
        E -->|WS Socket event| G[SocketService Client]
        E -->|Internet Outage Fallback| H[Offline PlusCode SMS Engine]
    end

    subgraph Command Center Gateway [Flask API & Socket.IO Server]
        G -->|Bi-directional WebSockets| I[App Gateway]
        I -->|Database Transactions| J[Helper Service]
        I -->|Database Transactions| K[Dispatch Service]
        L[Firestore Snapshot Listener] -->|Broadcasts State Changes| I
    end

    subgraph Cloud Storage [Google Firestore]
        M[(incidents)]
        N[(helpers)]
        O[(missions)]
    end

    subgraph Command Center UI [React Dashboard]
        I -->|WebSocket events| P[Live Incident Map]
        I -->|WebSocket events| Q[Analytics KPI bar]
        I -->|WebSocket events| R[Interactive Incident Panel]
        I -->|WebSocket events| S[Simulation Control Panel]
    end

    J <-->|Geohash presence| N
    J <-->|Active mission updates| O
    K <-->|Incident status modifications| M
    L <-->|Real-time document streams| M
```

---

## ⚙️ Core Technical Features

### 1. On-Device Sensor Fusion
- **Three-Factor Correlation**: Integrates linear acceleration forces, rotational rates, and inactivity signatures to detect crash profiles.
- **Offline Resiliency**: If mobile data is lost, the app encodes the victim's location using the **Google Open Location Code (Plus Code)** algorithm locally and sends it via SMS.
- **VoiceAlert System**: Integrates low-latency Text-to-Speech (TTS) to guide the rider and reassure them when help is dispatched.

### 2. Geohash Volunteer Proximity Network
- **Dynamic Presence Index**: Volunteers report their status (`ONLINE`/`OFFLINE`) to the server. Coordinates are translated into a Base32 Geohash string in Firestore.
- **9-Grid Bounding Box Query**: Resolves grid-edge errors by querying the center geohash cell and its 8 neighboring cells.
- **Mission Progression & Reputation**: Tracks active volunteer rescues. Completing rescues increments a helper's reputation score, while declining or abandoning assignments decrements it.
- **Deep-Linked Map Handshake**: Upon accepting a mission, volunteers receive a direct button to launch turn-by-turn navigation in Google Maps or Apple Maps.

### 3. Reactive Command Center Dashboard
- **Zero-Polling WebSockets**: Integrates Socket.IO to receive incident creations, updates, dispatches, and volunteer allocations instantly.
- **Automatic fallbacks**: Renders a styled list card fallback if Google Map API tokens are not configured.
- **Emergency Dispatch Timeline**: Displays a historical log for each incident (`ACTIVE` → `RESPONDING` → `RESOLVED`).

---

## 📈 Sensor Fusion & Detection Pipeline

To minimize false positives (such as dropping the phone, sudden braking, or riding over bumps), RoadSOS utilizes a multi-sensor fusion model:

```mermaid
graph TD
    A[Accelerometer X, Y, Z] --> B[Compute Magnitude A_mag]
    C[Gyroscope X, Y, Z] --> D[Compute Rotation Rate Omega_mag]
    E[GPS Speed] --> F[Log Pre-Impact Speed V_pre]
    
    B --> G{A_mag > 1.8G?}
    G -->|Yes| H[Increment Consecutive Samples]
    H --> I{Samples >= 2?}
    I -->|Yes| J[Confirm Impact Spike]
    
    D --> K{Omega_mag > 5.0 rad/s?}
    K -->|Yes| L[Start Sustained Orientation Timer]
    L --> M{Sustained for 2s?}
    M -->|Yes| N[Confirm Abnormal Orientation]
    
    J & N --> O[Calculate Severity Score S]
    O --> P{S > 0.70?}
    P -->|Yes| Q[Initiate Countdown & Inactivity Monitor]
```

### The Severity & Confidence Math
The severity of the impact is modeled using weighted sigmoid functions:

$$S_{\text{impact}} = \frac{1}{1 + e^{-1.5 \cdot (A_{\text{mag}} - 3.0)}}$$

$$S_{\text{orientation}} = \frac{1}{1 + e^{-1.0 \cdot (\Omega_{\text{mag}} - 4.0)}}$$

$$S_{\text{speed}} = \frac{1}{1 + e^{-0.1 \cdot (V_{\text{pre}} - 60.0)}}$$

$$S_{\text{inactivity}} = \min\left(\frac{T_{\text{inactive}}}{60.0}, 1.0\right)$$

The final Severity Score is computed as a weighted average of these factors:

$$\text{Score} = 0.40 \cdot S_{\text{impact}} + 0.25 \cdot S_{\text{orientation}} + 0.20 \cdot S_{\text{inactivity}} + 0.15 \cdot S_{\text{speed}}$$

- **CRITICAL** (Score $\ge 0.78$): High-speed collision, significant rotation, and complete inactivity.
- **HIGH** (Score $\ge 0.55$): Moderate-speed collision, abnormal post-impact orientation.
- **MEDIUM** (Score $\ge 0.30$): Low-speed crash or slide.
- **LOW** (Score $< 0.30$): Minor bump or drop.

---

## 📡 Real-Time Communications (Socket.IO Specs)

The entire real-time synchronization is built on WebSockets. Below is the event schema:

| Event Name | Direction | Sender | Payload Schema | Description |
| :--- | :--- | :---: | :--- | :--- |
| `create_incident` | Inbound | Flutter | `{ latitude: float, longitude: float, confidence: float, severity: string, severityScore: float, plusCode: string }` | Registers a new accident. |
| `update_location` | Inbound | Flutter | `{ incidentId: string, latitude: float, longitude: float }` | Broadcasts the victim's live coordinates. |
| `dispatch_resource` | Inbound | React | `{ incidentId: string, type: 'ambulance'\|'police' }` | Dispatches emergency services. |
| `update_status` | Inbound | React | `{ incidentId: string, status: 'RESPONDING'\|'RESOLVED' }` | Transitions the state of the incident. |
| `helper_respond` | Inbound | Flutter | `{ incidentId: string, helperUid: string, accepted: bool, distanceMeters: float }` | Records a volunteer's response. |
| `incident_created` | Outbound | Flask | Full Incident JSON | Broadcasts a new accident to the dashboard. |
| `incident_updated` | Outbound | Flask | Updated Incident fields JSON | Broadcasts updates (such as coordinates or dispatch status). |
| `helper_accepted` | Outbound | Flask | `{ incidentId: string, helperUid: string, slotsFilled: int }` | Confirms volunteer slot updates. |

---

## 🗺️ Helper Network (9-Grid Geohash Cascade)

To maintain database efficiency, RoadSOS queries volunteers using **Geohashes** rather than scanning raw coordinates.

```
+-------------+-------------+-------------+
|             |             |             |
|   Neighbor  |   Neighbor  |   Neighbor  |
|    North-W  |    North    |   North-E   |
|   (Prefix)  |   (Prefix)  |   (Prefix)  |
|             |             |             |
+-------------+-------------+-------------+
|             |   Incident  |             |
|   Neighbor  |    Center   |   Neighbor  |
|     West    |   (gbsuv7)  |     East    |
|   (Prefix)  |   [Victim]  |   (Prefix)  |
|             |             |             |
+-------------+-------------+-------------+
|             |             |             |
|   Neighbor  |   Neighbor  |   Neighbor  |
|   South-W   |    South    |   South-E   |
|   (Prefix)  |   (Prefix)  |   (Prefix)  |
|             |             |             |
+-------------+-------------+-------------+
```

1. **Precision Toggling**: The search engine uses a 6-character Geohash prefix for search radii $\le 1.5\text{km}$ (covering a $1.2\text{km} \times 0.6\text{km}$ cell). For larger searches, it scales to a 5-character prefix ($4.9\text{km} \times 4.9\text{km}$ cell).
2. **Jitter Offset Neighbor Generation**: The backend generates 8 coordinates shifted in each compass direction by the cell dimensions. It encodes these shifted coordinates into Geohashes to find the surrounding cells.
3. **Database Prefix Query**: Firestore performs prefix matching on these 9 cells:
   ```python
   db.collection('helpers').where('status', '==', 'ONLINE') \
                           .where('geohash', '>=', prefix) \
                           .where('geohash', '<=', prefix + '\uf8ff')
   ```
4. **Distance Filtering**: The backend filters the results by calculating the exact Haversine distance from the center, sorting by proximity, and returning available volunteers.

---

## 🗄️ Database Design (Firestore)

### 1. `incidents`
```json
{
  "latitude": 12.9716,
  "longitude": 77.5946,
  "victimLat": 12.9718,
  "victimLng": 77.5948,
  "timestamp": "2026-05-30T14:00:00Z",
  "status": "ACTIVE", // ACTIVE | RESPONDING | RESOLVED
  "source": "mobile", // mobile | demo
  "trackingActive": true,
  "confidence": 0.88,
  "severity": "CRITICAL", // LOW | MEDIUM | HIGH | CRITICAL
  "severityScore": 0.812,
  "plusCode": "7J4VXQCG+Q4",
  "helperSlots": 1,
  "helperRequestOpen": true,
  "acceptedHelpers": [
    {
      "uid": "helper_101",
      "name": "Arjun Kumar",
      "phone": "+919876543210",
      "acceptedAt": "2026-05-30T14:01:10Z",
      "distanceMeters": 450.2
    }
  ],
  "dispatchedResources": [
    {
      "type": "ambulance",
      "dispatchedAt": "2026-05-30T14:02:15Z"
    }
  ]
}
```

### 2. `helpers`
```json
{
  "uid": "helper_101",
  "name": "Arjun Kumar",
  "phone": "+919876543210",
  "status": "BUSY", // ONLINE | OFFLINE | BUSY
  "latitude": 12.9720,
  "longitude": 77.5930,
  "geohash": "tdr1v7mqu",
  "reputationScore": 4.85,
  "activeMissionId": "mission_incident_100_helper_101",
  "fcmToken": "fcm_token_string_here",
  "updatedAt": "2026-05-30T14:00:30Z"
}
```

### 3. `missions`
```json
{
  "id": "mission_incident_100_helper_101",
  "incidentId": "incident_100",
  "helperId": "helper_101",
  "helperName": "Arjun Kumar",
  "helperPhone": "+919876543210",
  "status": "EN_ROUTE", // ASSIGNED | EN_ROUTE | ON_SCENE | COMPLETED | ABANDONED
  "assignedAt": "2026-05-30T14:01:10Z",
  "updatedAt": "2026-05-30T14:01:30Z"
}
```

---

## 🚀 Installation & Running Locally

### Backend Command Center (Flask)
1. Navigate to the directory:
   ```bash
   cd backend_command_center
   ```
2. Place your service account key JSON as `serviceAccountKey.json` in the directory.
3. Install dependencies:
   ```bash
   pip install -r requirements.txt
   ```
4. Start the server:
   ```bash
   python app.py
   ```
*The Socket.IO server will start on `http://localhost:5000`.*

### React Dashboard
1. Navigate to the directory:
   ```bash
   cd frontend_dashboard
   ```
2. Install dependencies:
   ```bash
   npm install
   ```
3. Start the application:
   ```bash
   npm start
   ```
*The dashboard will launch on `http://localhost:3000`.*

### Flutter App
1. Navigate to the directory:
   ```bash
   cd roadsos_app
   ```
2. Run package fetch:
   ```bash
   flutter pub get
   ```
3. Launch on an emulator or device:
   ```bash
   flutter run
   ```

---

## 🔒 Security Hardening Policies

- **Location Privacy**: Victim location sharing is active only during an active incident. Once marked `RESOLVED`, location updates cease, and volunteer read access to the coordinates is revoked.
- **Firestore Access Rules**: Implements strict security filters:
  - Users can read and write only their own records in `/helpers`.
  - `/missions` and `/incidents` updates require authentication and role validations.
- **SMS Flood Control**: Integrates token bucket rate limiters to prevent Twilio API abuse.

---

## 🗺️ Future Roadmap

- **Q3 2026**: Integrate with motorcycle Bluetooth helmet headsets to monitor helmet retention status.
- **Q4 2026**: Implement offline mesh networking to bridge gaps in areas with poor cellular coverage.
- **Q1 2027**: Integrate with regional emergency service dashboards.

---

## 📄 License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.