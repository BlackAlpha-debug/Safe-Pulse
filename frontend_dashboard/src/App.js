import React, { useState, useEffect, useCallback } from 'react';
import TopBar from './components/TopBar';
import MapView from './components/MapView';
import IncidentPanel from './components/IncidentPanel';
import AnalyticsBar from './components/AnalyticsBar';
import { api } from './services/api';
import { socketService } from './services/socket';

const App = () => {
  const [incidents, setIncidents] = useState([]);
  const [selectedIncident, setSelectedIncident] = useState(null);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState(null);
  const [backendStatus, setBackendStatus] = useState('checking');

  const fetchData = useCallback(async () => {
    try {
      const data = await api.getIncidents();
      setIncidents(data);
      setError(null);
      setBackendStatus('connected');
      setSelectedIncident(prev => {
        if (!prev) return null;
        const updated = data.find(i => i.id === prev.id);
        return updated ? updated : prev;
      });
    } catch {
      setError('Failed to connect to backend.');
      setBackendStatus('disconnected');
    } finally {
      setIsLoading(false);
    }
  }, []);

  // Initial fetch
  useEffect(() => { fetchData(); }, [fetchData]);

  // Real-time subscriptions
  useEffect(() => {
    socketService.connect(
      () => { setBackendStatus('connected'); setError(null); },
      () => setBackendStatus('disconnected'),
    );

    socketService.subscribeToIncidentCreated(newInc => {
      setIncidents(prev => prev.some(i => i.id === newInc.id) ? prev : [newInc, ...prev]);
    });

    socketService.subscribeToIncidentUpdated(updated => {
      setIncidents(prev => prev.map(i => i.id === updated.id ? { ...i, ...updated } : i));
      setSelectedIncident(prev =>
        prev && prev.id === updated.id ? { ...prev, ...updated } : prev
      );
    });

    socketService.subscribeToIncidentDeleted(({ id }) => {
      setIncidents(prev => prev.filter(i => i.id !== id));
      setSelectedIncident(prev => (prev && prev.id === id ? null : prev));
    });

    socketService.subscribeToHelperAccepted(({ incidentId, slotsFilled }) => {
      setIncidents(prev =>
        prev.map(i => i.id === incidentId ? { ...i, helperSlots: slotsFilled } : i)
      );
    });

    return () => socketService.disconnect();
  }, []);

  const handleDispatch = (type, incidentId) => {
    socketService.emitDispatchResource(incidentId, type);
  };

  const handleUpdateStatus = (incidentId, status) => {
    socketService.emitUpdateStatus(incidentId, status);
    if (status === 'RESOLVED') {
      setSelectedIncident(null);
    }
  };

  return (
    <div className="app-container">
      <TopBar backendStatus={backendStatus} />
      <AnalyticsBar />

      <div className="main-content">
        {/* Map / Incident List */}
        <div className="map-section">
          {isLoading && (
            <div className="loading-overlay">
              <div className="spinner" />
              <p>Loading incident data...</p>
            </div>
          )}
          {!isLoading && error && (
            <div className="error-overlay">
              <p>⚠ {error}</p>
            </div>
          )}
          <MapView
            incidents={incidents}
            selectedIncident={selectedIncident}
            onSelectIncident={setSelectedIncident}
          />
        </div>

        {/* Side Panel */}
        <div className="panel-section">
          <IncidentPanel
            selectedIncident={selectedIncident}
            onDispatch={handleDispatch}
            onUpdateStatus={handleUpdateStatus}
          />
        </div>
      </div>
    </div>
  );
};

export default App;
