;; Air Traffic Coordinator Contract
;; Coordinates urban air traffic and eVTOL flight paths
;; Manages flight routing, collision avoidance, and safety protocols

;; Constants
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_INVALID_INPUT (err u400))
(define-constant ERR_AIRSPACE_RESTRICTED (err u403))
(define-constant ERR_COLLISION_RISK (err u409))
(define-constant ERR_WEATHER_UNSAFE (err u503))

(define-constant CONTRACT_OWNER tx-sender)
(define-constant MAX_ALTITUDE_METERS u500) ;; Maximum urban air mobility altitude
(define-constant MIN_SEPARATION_DISTANCE u100) ;; Minimum separation between aircraft in meters
(define-constant MAX_AIRCRAFT_IN_CORRIDOR u10) ;; Maximum aircraft per air corridor
(define-constant EMERGENCY_LANDING_ALTITUDE u50) ;; Emergency landing altitude
(define-constant WEATHER_SAFE_THRESHOLD u80) ;; Weather safety threshold percentage

;; Data Variables
(define-data-var total-aircraft uint u0)
(define-data-var active-flights-count uint u0)
(define-data-var air-corridors-count uint u0)
(define-data-var emergency-alerts-count uint u0)
(define-data-var system-safety-level uint u100)

;; Data Maps
(define-map aircraft-registry
  { aircraft-id: uint }
  {
    aircraft-type: (string-ascii 30),
    operator-id: principal,
    max-altitude: uint,
    passenger-capacity: uint,
    cargo-capacity: uint,
    registration-number: (string-ascii 20),
    certification-level: uint,
    last-maintenance: uint,
    operational-status: (string-ascii 20)
  }
)

(define-map active-flights
  { flight-id: uint }
  {
    aircraft-id: uint,
    pilot-id: principal,
    origin-latitude: int,
    origin-longitude: int,
    destination-latitude: int,
    destination-longitude: int,
    current-altitude: uint,
    flight-status: (string-ascii 20),
    departure-time: uint,
    estimated-arrival: uint,
    passenger-count: uint
  }
)

(define-map air-corridors
  { corridor-id: uint }
  {
    corridor-name: (string-ascii 50),
    start-latitude: int,
    start-longitude: int,
    end-latitude: int,
    end-longitude: int,
    altitude-min: uint,
    altitude-max: uint,
    max-aircraft-capacity: uint,
    current-aircraft-count: uint,
    corridor-status: (string-ascii 20)
  }
)

(define-map flight-paths
  { path-id: uint }
  {
    flight-id: uint,
    waypoint-sequence: (list 10 uint),
    corridor-assignments: (list 5 uint),
    estimated-flight-time: uint,
    path-complexity: uint,
    safety-rating: uint,
    weather-clearance: bool
  }
)

(define-map collision-avoidance
  { avoidance-id: uint }
  {
    primary-flight-id: uint,
    conflicting-flight-id: uint,
    conflict-type: (string-ascii 30),
    detection-timestamp: uint,
    resolution-action: (string-ascii 50),
    resolution-timestamp: (optional uint),
    safety-margin: uint
  }
)

(define-map weather-conditions
  { weather-id: uint }
  {
    report-timestamp: uint,
    latitude: int,
    longitude: int,
    wind-speed: uint,
    visibility: uint,
    precipitation: uint,
    temperature: int,
    flight-safety-score: uint,
    weather-status: (string-ascii 20)
  }
)

(define-map restricted-zones
  { zone-id: uint }
  {
    zone-name: (string-ascii 50),
    center-latitude: int,
    center-longitude: int,
    radius-meters: uint,
    altitude-restriction: uint,
    restriction-type: (string-ascii 30),
    active-period-start: uint,
    active-period-end: uint,
    zone-status: (string-ascii 20)
  }
)

(define-map emergency-protocols
  { protocol-id: uint }
  {
    protocol-type: (string-ascii 30),
    trigger-conditions: (string-ascii 100),
    response-actions: (string-ascii 150),
    affected-aircraft: (list 20 uint),
    activation-timestamp: uint,
    resolution-timestamp: (optional uint),
    protocol-status: (string-ascii 20)
  }
)

;; Authorization Functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-authorized-operator (aircraft-id uint))
  (match (map-get? aircraft-registry { aircraft-id: aircraft-id })
    aircraft (is-eq (get operator-id aircraft) tx-sender)
    false
  )
)

(define-private (is-flight-operational (flight-id uint))
  (match (map-get? active-flights { flight-id: flight-id })
    flight (is-eq (get flight-status flight) "active")
    false
  )
)

;; Aircraft Management Functions
(define-public (register-aircraft
  (aircraft-type (string-ascii 30))
  (max-altitude uint)
  (passenger-capacity uint)
  (registration-number (string-ascii 20)))
  (let ((aircraft-id (+ (var-get total-aircraft) u1)))
    (asserts! (<= max-altitude MAX_ALTITUDE_METERS) ERR_INVALID_INPUT)
    (asserts! (> passenger-capacity u0) ERR_INVALID_INPUT)
    
    (map-set aircraft-registry
      { aircraft-id: aircraft-id }
      {
        aircraft-type: aircraft-type,
        operator-id: tx-sender,
        max-altitude: max-altitude,
        passenger-capacity: passenger-capacity,
        cargo-capacity: u0,
        registration-number: registration-number,
        certification-level: u1,
        last-maintenance: block-height,
        operational-status: "certified"
      }
    )
    
    (var-set total-aircraft aircraft-id)
    (ok aircraft-id)
  )
)

(define-public (update-aircraft-status
  (aircraft-id uint)
  (new-status (string-ascii 20)))
  (begin
    (asserts! (is-authorized-operator aircraft-id) ERR_UNAUTHORIZED)
    
    (match (map-get? aircraft-registry { aircraft-id: aircraft-id })
      aircraft
      (ok (map-set aircraft-registry
        { aircraft-id: aircraft-id }
        (merge aircraft { operational-status: new-status })
      ))
      ERR_NOT_FOUND
    )
  )
)

;; Air Corridor Management Functions
(define-public (create-air-corridor
  (corridor-name (string-ascii 50))
  (start-lat int)
  (start-lon int)
  (end-lat int)
  (end-lon int)
  (altitude-min uint)
  (altitude-max uint))
  (let ((corridor-id (+ (var-get air-corridors-count) u1)))
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (< altitude-min altitude-max) ERR_INVALID_INPUT)
    (asserts! (<= altitude-max MAX_ALTITUDE_METERS) ERR_INVALID_INPUT)
    
    (map-set air-corridors
      { corridor-id: corridor-id }
      {
        corridor-name: corridor-name,
        start-latitude: start-lat,
        start-longitude: start-lon,
        end-latitude: end-lat,
        end-longitude: end-lon,
        altitude-min: altitude-min,
        altitude-max: altitude-max,
        max-aircraft-capacity: MAX_AIRCRAFT_IN_CORRIDOR,
        current-aircraft-count: u0,
        corridor-status: "active"
      }
    )
    
    (var-set air-corridors-count corridor-id)
    (ok corridor-id)
  )
)

;; Flight Management Functions
(define-public (request-flight-clearance
  (aircraft-id uint)
  (origin-lat int)
  (origin-lon int)
  (dest-lat int)
  (dest-lon int)
  (requested-altitude uint)
  (passenger-count uint))
  (let ((flight-id (+ (var-get active-flights-count) u1)))
    (asserts! (is-authorized-operator aircraft-id) ERR_UNAUTHORIZED)
    (asserts! (<= requested-altitude MAX_ALTITUDE_METERS) ERR_INVALID_INPUT)
    
    ;; Check aircraft capacity
    (asserts! (check-aircraft-capacity aircraft-id passenger-count) ERR_INVALID_INPUT)
    
    ;; Check for restricted zones
    (asserts! (not (is-in-restricted-zone origin-lat origin-lon)) ERR_AIRSPACE_RESTRICTED)
    (asserts! (not (is-in-restricted-zone dest-lat dest-lon)) ERR_AIRSPACE_RESTRICTED)
    
    (map-set active-flights
      { flight-id: flight-id }
      {
        aircraft-id: aircraft-id,
        pilot-id: tx-sender,
        origin-latitude: origin-lat,
        origin-longitude: origin-lon,
        destination-latitude: dest-lat,
        destination-longitude: dest-lon,
        current-altitude: u0,
        flight-status: "approved",
        departure-time: block-height,
        estimated-arrival: (+ block-height u100), ;; Estimated blocks for arrival
        passenger-count: passenger-count
      }
    )
    
    (var-set active-flights-count flight-id)
    (ok flight-id)
  )
)

(define-public (update-flight-position
  (flight-id uint)
  (current-lat int)
  (current-lon int)
  (current-altitude uint))
  (begin
    (asserts! (is-flight-pilot flight-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (<= current-altitude MAX_ALTITUDE_METERS) ERR_INVALID_INPUT)
    
    ;; Check for collision risks and create alert if needed
    (if (check-collision-risk flight-id current-lat current-lon current-altitude)
      (unwrap-panic (create-collision-alert flight-id))
      u0
    )
    
    ;; Update flight position (implementation would include position tracking)
    (ok true)
  )
)

;; Collision Avoidance Functions
(define-public (report-collision-risk
  (primary-flight uint)
  (conflicting-flight uint)
  (conflict-type (string-ascii 30)))
  (let ((avoidance-id (+ (var-get emergency-alerts-count) u1)))
    (map-set collision-avoidance
      { avoidance-id: avoidance-id }
      {
        primary-flight-id: primary-flight,
        conflicting-flight-id: conflicting-flight,
        conflict-type: conflict-type,
        detection-timestamp: block-height,
        resolution-action: "altitude-adjustment",
        resolution-timestamp: none,
        safety-margin: MIN_SEPARATION_DISTANCE
      }
    )
    
    (var-set emergency-alerts-count avoidance-id)
    (ok avoidance-id)
  )
)

;; Weather Management Functions
(define-public (update-weather-conditions
  (latitude int)
  (longitude int)
  (wind-speed uint)
  (visibility uint)
  (precipitation uint))
  (let ((weather-id (+ (var-get emergency-alerts-count) u2000)))
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    
    (let ((safety-score (calculate-weather-safety wind-speed visibility precipitation)))
      (map-set weather-conditions
        { weather-id: weather-id }
        {
          report-timestamp: block-height,
          latitude: latitude,
          longitude: longitude,
          wind-speed: wind-speed,
          visibility: visibility,
          precipitation: precipitation,
          temperature: 20, ;; Default temperature
          flight-safety-score: safety-score,
          weather-status: (if (>= safety-score WEATHER_SAFE_THRESHOLD) "safe" "unsafe")
        }
      )
      
      ;; Create weather alert if conditions are unsafe
      (if (< safety-score WEATHER_SAFE_THRESHOLD)
        (create-weather-alert latitude longitude safety-score)
        (ok weather-id)
      )
    )
  )
)

;; Emergency Protocol Functions
(define-public (activate-emergency-protocol
  (protocol-type (string-ascii 30))
  (trigger-conditions (string-ascii 100))
  (affected-flights (list 20 uint)))
  (let ((protocol-id (+ (var-get emergency-alerts-count) u3000)))
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    
    (map-set emergency-protocols
      { protocol-id: protocol-id }
      {
        protocol-type: protocol-type,
        trigger-conditions: trigger-conditions,
        response-actions: "emergency-landing-directive",
        affected-aircraft: affected-flights,
        activation-timestamp: block-height,
        resolution-timestamp: none,
        protocol-status: "active"
      }
    )
    
    ;; Update system safety level
    (var-set system-safety-level u50) ;; Reduce safety level during emergency
    (ok protocol-id)
  )
)

;; Restricted Zone Management
(define-public (create-restricted-zone
  (zone-name (string-ascii 50))
  (center-lat int)
  (center-lon int)
  (radius uint)
  (restriction-type (string-ascii 30)))
  (let ((zone-id (+ (var-get air-corridors-count) u2000)))
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    
    (map-set restricted-zones
      { zone-id: zone-id }
      {
        zone-name: zone-name,
        center-latitude: center-lat,
        center-longitude: center-lon,
        radius-meters: radius,
        altitude-restriction: MAX_ALTITUDE_METERS,
        restriction-type: restriction-type,
        active-period-start: block-height,
        active-period-end: (+ block-height u1440), ;; 24 hours default
        zone-status: "active"
      }
    )
    
    (ok zone-id)
  )
)

;; Helper Functions
(define-private (check-aircraft-capacity (aircraft-id uint) (passengers uint))
  (match (map-get? aircraft-registry { aircraft-id: aircraft-id })
    aircraft (<= passengers (get passenger-capacity aircraft))
    false
  )
)

(define-private (is-flight-pilot (flight-id uint) (pilot principal))
  (match (map-get? active-flights { flight-id: flight-id })
    flight (is-eq (get pilot-id flight) pilot)
    false
  )
)

(define-private (is-in-restricted-zone (lat int) (lon int))
  ;; Simplified check - in production this would use proper distance calculation
  false
)

(define-private (check-collision-risk (flight-id uint) (lat int) (lon int) (altitude uint))
  ;; Simplified collision detection - would use sophisticated algorithms in production
  false
)

(define-private (calculate-weather-safety (wind uint) (visibility uint) (precipitation uint))
  ;; Calculate weather safety score based on conditions
  (let ((wind-score (if (< wind u30) u100 u60))
        (vis-score (if (> visibility u5) u100 u50))
        (precip-score (if (< precipitation u20) u100 u70)))
    (/ (+ wind-score vis-score precip-score) u3)
  )
)

(define-private (create-collision-alert (flight-id uint))
  (let ((alert-id (+ (var-get emergency-alerts-count) u1)))
    (var-set emergency-alerts-count alert-id)
    (ok alert-id)
  )
)

(define-private (create-weather-alert (lat int) (lon int) (safety-score uint))
  (let ((alert-id (+ (var-get emergency-alerts-count) u1)))
    (var-set emergency-alerts-count alert-id)
    (ok alert-id)
  )
)

;; Read-only Functions
(define-read-only (get-aircraft-info (aircraft-id uint))
  (map-get? aircraft-registry { aircraft-id: aircraft-id })
)

(define-read-only (get-flight-details (flight-id uint))
  (map-get? active-flights { flight-id: flight-id })
)

(define-read-only (get-air-corridor (corridor-id uint))
  (map-get? air-corridors { corridor-id: corridor-id })
)

(define-read-only (get-weather-report (weather-id uint))
  (map-get? weather-conditions { weather-id: weather-id })
)

(define-read-only (get-collision-alert (avoidance-id uint))
  (map-get? collision-avoidance { avoidance-id: avoidance-id })
)

(define-read-only (get-restricted-zone (zone-id uint))
  (map-get? restricted-zones { zone-id: zone-id })
)

(define-read-only (get-emergency-protocol (protocol-id uint))
  (map-get? emergency-protocols { protocol-id: protocol-id })
)

(define-read-only (get-system-status)
  {
    total-aircraft: (var-get total-aircraft),
    active-flights: (var-get active-flights-count),
    air-corridors-count: (var-get air-corridors-count),
    emergency-alerts-count: (var-get emergency-alerts-count),
    system-safety-level: (var-get system-safety-level)
  }
)
