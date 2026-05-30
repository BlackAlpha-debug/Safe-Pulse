import React from 'react';
import { GoogleMap, useLoadScript, Marker } from '@react-google-maps/api';

const mapContainerStyle = { width: '100%', height: '100%' };
const defaultCenter = { lat: 20.5937, lng: 78.9629 };
const GOOGLE_MAPS_API_KEY = process.env.REACT_APP_GOOGLE_MAPS_KEY || '';

const SEVERITY_EMOJI = {
  CRITICAL: '🚨',
  HIGH: '🔴',
  MEDIUM: '🟠',
  LOW: '🟢',
};

const STATUS_ICONS = {
  ACTIVE:     'http://maps.google.com/mapfiles/ms/icons/red-dot.png',
  RESPONDING: 'http://maps.google.com/mapfiles/ms/icons/orange-dot.png',
  CRITICAL:   'http://maps.google.com/mapfiles/ms/icons/purple-dot.png',
  RESOLVED:   'http://maps.google.com/mapfiles/ms/icons/green-dot.png',
};

const IncidentListCard = ({ incident, isSelected, onClick }) => {
  const sev = incident.severity || 'unknown';
  const emoji = SEVERITY_EMOJI[sev] || '🔴';
  const timeStr = incident.timestamp
    ? new Date(incident.timestamp).toLocaleTimeString('en-IN', {
        hour: '2-digit',
        minute: '2-digit',
      })
    : '—';

  return (
    <div
      className={`incident-list-card sev-${sev} ${isSelected ? 'selected' : ''}`}
      onClick={() => onClick(incident)}
      role="button"
      tabIndex={0}
      onKeyDown={e => e.key === 'Enter' && onClick(incident)}
    >
      <div className={`incident-list-icon sev-${sev}`}>{emoji}</div>
      <div className="incident-list-info">
        <div className="incident-list-title">
          {incident.city || `${incident.latitude?.toFixed(4)}, ${incident.longitude?.toFixed(4)}`}
        </div>
        <div className="incident-list-sub">
          {incident.latitude?.toFixed(5)}, {incident.longitude?.toFixed(5)}
        </div>
      </div>
      <div className="incident-list-right">
        <span className={`status-badge status-${incident.status?.toLowerCase()}`}>
          {incident.status}
        </span>
        <span style={{ fontSize: 10, color: 'var(--text-muted)', fontFamily: 'var(--font-mono)' }}>
          {timeStr}
        </span>
      </div>
    </div>
  );
};

const MapFallback = ({ incidents, selectedIncident, onSelectIncident }) => (
  <div className="map-fallback">
    <div className="map-fallback-header">
      <h3>📡 LIVE INCIDENTS</h3>
      <span className="incident-count-badge">{incidents.length} active</span>
    </div>
    <div className="map-no-api-notice">
      ⚠ Set <code>REACT_APP_GOOGLE_MAPS_KEY</code> to enable live map view
    </div>
    <div className="incident-list">
      {incidents.length === 0 ? (
        <div className="no-incidents-state">
          <div className="pulse-ring">✅</div>
          <p style={{ fontSize: 14, fontWeight: 600 }}>All clear — no active incidents</p>
          <p style={{ fontSize: 12 }}>Use the Demo Panel to simulate an incident</p>
        </div>
      ) : (
        incidents.map(inc => (
          <IncidentListCard
            key={inc.id}
            incident={inc}
            isSelected={selectedIncident?.id === inc.id}
            onClick={onSelectIncident}
          />
        ))
      )}
    </div>
  </div>
);

const MapView = ({ incidents, onSelectIncident, selectedIncident }) => {
  const { isLoaded, loadError } = useLoadScript({
    googleMapsApiKey: GOOGLE_MAPS_API_KEY,
  });

  if (!GOOGLE_MAPS_API_KEY) {
    return (
      <MapFallback
        incidents={incidents}
        selectedIncident={selectedIncident}
        onSelectIncident={onSelectIncident}
      />
    );
  }

  if (loadError) {
    return (
      <MapFallback
        incidents={incidents}
        selectedIncident={selectedIncident}
        onSelectIncident={onSelectIncident}
      />
    );
  }

  if (!isLoaded) {
    return (
      <div className="loading-overlay">
        <div className="spinner" />
        <p style={{ color: 'var(--text-secondary)', fontSize: 13 }}>Loading map...</p>
      </div>
    );
  }

  const center =
    incidents.length > 0
      ? { lat: incidents[0].latitude, lng: incidents[0].longitude }
      : defaultCenter;

  return (
    <GoogleMap mapContainerStyle={mapContainerStyle} zoom={12} center={center}>
      {incidents.map(inc => (
        <Marker
          key={inc.id}
          position={{ lat: inc.latitude, lng: inc.longitude }}
          onClick={() => onSelectIncident(inc)}
          icon={STATUS_ICONS[inc.status] || STATUS_ICONS.ACTIVE}
        />
      ))}
    </GoogleMap>
  );
};

export default MapView;
