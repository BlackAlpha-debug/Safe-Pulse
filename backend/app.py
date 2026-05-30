import os
import logging
import time
from flask import Flask, request, g
from flask_cors import CORS
import firebase_admin
from firebase_admin import credentials

from extensions import socketio
from routes.health_routes import health_bp
from routes.incident_routes import incident_bp
from routes.dispatch_routes import dispatch_bp
from routes.helper_routes import helper_bp
from routes.analytics_routes import analytics_bp
from routes.demo_routes import demo_bp

# Configure structured logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s [%(levelname)s] %(name)s: %(message)s',
    datefmt='%Y-%m-%d %H:%M:%S'
)
logger = logging.getLogger('RoadSoS')


def setup_firestore_listener(app):
    from firebase_admin import firestore
    from extensions import socketio
    
    try:
        db = firestore.client()
    except Exception as e:
        logger.warning(f"Could not start Firestore listener: {e}")
        return

    def clean_data(data):
        if isinstance(data, dict):
            return {k: clean_data(v) for k, v in data.items()}
        elif isinstance(data, list):
            return [clean_data(item) for item in data]
        elif hasattr(data, 'isoformat'):
            return data.isoformat()
        elif type(data).__name__ == 'DatetimeWithNanoseconds':
            return str(data)
        return data

    def on_snapshot(col_snapshot, changes, read_time):
        with app.app_context():
            for change in changes:
                doc = change.document
                data = clean_data(doc.to_dict())
                data['id'] = doc.id
                
                if change.type.name == 'ADDED':
                    logger.info(f"Firestore added: {doc.id}")
                    socketio.emit('incident_created', data)
                elif change.type.name == 'MODIFIED':
                    logger.info(f"Firestore modified: {doc.id}")
                    socketio.emit('incident_updated', data)
                elif change.type.name == 'REMOVED':
                    logger.info(f"Firestore removed: {doc.id}")
                    socketio.emit('incident_deleted', {'id': doc.id})

    # Watch incidents collection
    db.collection('incidents').on_snapshot(on_snapshot)
    logger.info("Firestore listener registered on 'incidents' collection.")


@socketio.on('connect')
def handle_connect():
    logger.info("Client connected to SocketIO")


@socketio.on('disconnect')
def handle_disconnect():
    logger.info("Client disconnected from SocketIO")


@socketio.on('create_incident')
def handle_create_incident(data):
    logger.info(f"Socket event: create_incident received: {data}")
    from services.firestore_service import FirestoreService
    import uuid
    from datetime import datetime, timezone
    
    fs = FirestoreService()
    lat = float(data.get('latitude', 0.0))
    lng = float(data.get('longitude', 0.0))
    confidence = float(data.get('confidence', 0.5))
    severity = data.get('severity', 'LOW')
    severity_score = float(data.get('severityScore', 0.1))
    plus_code = data.get('plusCode', '')

    now_iso = datetime.now(timezone.utc).isoformat().replace('+00:00', 'Z')
    incident_data = {
        'latitude': lat,
        'longitude': lng,
        'victimLat': lat,
        'victimLng': lng,
        'timestamp': now_iso,
        'status': 'ACTIVE',
        'source': 'mobile',
        'trackingActive': True,
        'acceptedHelpers': [],
        'helperSlots': 0,
        'helperRequestOpen': True,
        'dispatchedResources': [],
        'confidence': confidence,
        'severity': severity,
        'severityScore': severity_score,
        'plusCode': plus_code,
    }

    if fs.is_connected:
        try:
            doc_id = fs.add_document('incidents', incident_data)
            incident_data['id'] = doc_id
            logger.info(f"Incident created via socket in Firestore: {doc_id}")
        except Exception as e:
            logger.error(f"Failed to add incident to Firestore: {e}")
            incident_data['id'] = f"sock_{uuid.uuid4().hex[:8]}"
            socketio.emit('incident_created', incident_data)
    else:
        incident_data['id'] = f"sock_{uuid.uuid4().hex[:8]}"
        socketio.emit('incident_created', incident_data)


@socketio.on('update_location')
def handle_update_location(data):
    logger.info(f"Socket event: update_location received: {data}")
    from services.firestore_service import FirestoreService
    fs = FirestoreService()
    incident_id = data.get('incidentId')
    lat = float(data.get('latitude', 0.0))
    lng = float(data.get('longitude', 0.0))
    
    if incident_id and fs.is_connected:
        try:
            fs.update_document('incidents', incident_id, {
                'victimLat': lat,
                'victimLng': lng,
                'trackingActive': True
            })
        except Exception as e:
            logger.error(f"Failed to update location: {e}")


@socketio.on('dispatch_resource')
def handle_dispatch_resource(data):
    logger.info(f"Socket event: dispatch_resource received: {data}")
    from services.dispatch_service import DispatchService
    dispatch_service = DispatchService()
    incident_id = data.get('incidentId')
    dispatch_type = str(data.get('type', '')).lower()
    
    if incident_id and dispatch_type:
        try:
            dispatch_service.dispatch_responder(incident_id, dispatch_type)
        except Exception as e:
            logger.error(f"Failed to dispatch resource via socket: {e}")


@socketio.on('update_status')
def handle_update_status(data):
    logger.info(f"Socket event: update_status received: {data}")
    from services.incident_service import IncidentService
    incident_service = IncidentService()
    incident_id = data.get('incidentId')
    status = str(data.get('status', '')).upper()
    
    if incident_id and status:
        try:
            incident_service.update_status(incident_id, status)
        except Exception as e:
            logger.error(f"Failed to update status via socket: {e}")


@socketio.on('helper_respond')
def handle_helper_respond(data):
    logger.info(f"Socket event: helper_respond received: {data}")
    from services.helper_service import HelperService
    helper_service = HelperService()
    incident_id = data.get('incidentId')
    helper_uid = data.get('helperUid')
    accepted = bool(data.get('accepted', False))
    distance = float(data.get('distanceMeters', 0.0))
    
    if incident_id and helper_uid:
        try:
            if accepted:
                result = helper_service.accept_incident(incident_id, helper_uid, distance)
                if result['success']:
                    socketio.emit('helper_accepted', {
                        'incidentId': incident_id,
                        'helperUid': helper_uid,
                        'helperName': result.get('helperName', 'Volunteer'),
                        'slotsFilled': result['slotsFilled'],
                        'distanceMeters': distance,
                        'missionId': result.get('missionId'),
                    })
            else:
                helper_service.decline_incident(incident_id, helper_uid)
        except Exception as e:
            logger.error(f"Failed helper respond via socket: {e}")


@socketio.on('stop_tracking')
def handle_stop_tracking(data):
    logger.info(f"Socket event: stop_tracking received: {data}")
    from services.firestore_service import FirestoreService
    fs = FirestoreService()
    incident_id = data.get('incidentId')
    
    if incident_id and fs.is_connected:
        try:
            fs.update_document('incidents', incident_id, {'trackingActive': False})
        except Exception as e:
            logger.error(f"Failed to stop tracking: {e}")


def create_app():
    app = Flask(__name__)
    CORS(app)

    # Initialize SocketIO with app
    socketio.init_app(app)

    # Initialize Firebase Admin SDK
    cred_path = os.environ.get('FIREBASE_SERVICE_ACCOUNT_KEY', 'serviceAccountKey.json')
    try:
        cred = credentials.Certificate(cred_path)
        firebase_admin.initialize_app(cred)
        logger.info("Firebase Admin initialized successfully.")
        setup_firestore_listener(app)
    except Exception as e:
        logger.warning(f"Firebase initialization failed or key missing: {e}")
        logger.warning("Ensure serviceAccountKey.json is present for Firestore API calls to work.")

    # Register Blueprints for modular routing
    app.register_blueprint(health_bp)
    app.register_blueprint(incident_bp)
    app.register_blueprint(dispatch_bp)
    app.register_blueprint(helper_bp)
    app.register_blueprint(analytics_bp)
    app.register_blueprint(demo_bp)

    # Request logging middleware
    @app.before_request
    def _before_request():
        g.start_time = time.time()

    @app.after_request
    def _after_request(response):
        latency = (time.time() - g.start_time) * 1000  # ms
        logger.info(
            "%s %s → %d (%.1fms)",
            request.method,
            request.path,
            response.status_code,
            latency,
        )
        return response

    logger.info("Flask Command Center started with SocketIO.")
    return app


if __name__ == '__main__':
    app = create_app()
    socketio.run(app, host='0.0.0.0', port=5000, debug=True, allow_unsafe_werkzeug=True)

