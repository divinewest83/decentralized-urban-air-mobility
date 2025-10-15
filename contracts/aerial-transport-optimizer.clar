;; Aerial Transport Optimizer Contract
;; Optimizes aerial transportation routes and scheduling
;; Manages fleet utilization, passenger satisfaction, and economic efficiency

;; Constants
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_INVALID_INPUT (err u400))
(define-constant ERR_CAPACITY_EXCEEDED (err u429))
(define-constant ERR_ROUTE_UNAVAILABLE (err u503))
(define-constant ERR_INSUFFICIENT_DEMAND (err u422))

(define-constant CONTRACT_OWNER tx-sender)
(define-constant MAX_ROUTE_DISTANCE u50000) ;; Maximum route distance in meters
(define-constant MIN_FLIGHT_TIME u300) ;; Minimum flight time in seconds (5 minutes)
(define-constant MAX_PASSENGERS_PER_FLIGHT u8) ;; Maximum passengers per eVTOL flight
(define-constant OPTIMAL_UTILIZATION_RATE u80) ;; Target fleet utilization percentage
(define-constant BASE_FARE_PER_KM u100) ;; Base fare per kilometer

;; Data Variables
(define-data-var total-routes uint u0)
(define-data-var active-bookings uint u0)
(define-data-var total-fleet-aircraft uint u0)
(define-data-var completed-flights uint u0)
(define-data-var system-efficiency-score uint u85)

;; Data Maps
(define-map transport-routes
  { route-id: uint }
  {
    route-name: (string-ascii 50),
    origin-latitude: int,
    origin-longitude: int,
    destination-latitude: int,
    destination-longitude: int,
    distance-meters: uint,
    estimated-flight-time: uint,
    base-fare: uint,
    demand-level: uint,
    route-status: (string-ascii 20)
  }
)

(define-map passenger-bookings
  { booking-id: uint }
  {
    passenger-id: principal,
    route-id: uint,
    flight-id: uint,
    booking-timestamp: uint,
    preferred-departure: uint,
    passenger-count: uint,
    total-fare: uint,
    booking-status: (string-ascii 20),
    special-requirements: (string-ascii 100)
  }
)

(define-map fleet-management
  { aircraft-id: uint }
  {
    aircraft-type: (string-ascii 30),
    home-base-latitude: int,
    home-base-longitude: int,
    current-location-lat: int,
    current-location-lon: int,
    passenger-capacity: uint,
    operational-hours: uint,
    maintenance-due: uint,
    utilization-rate: uint,
    aircraft-status: (string-ascii 20)
  }
)

(define-map route-optimization
  { optimization-id: uint }
  {
    route-id: uint,
    optimization-timestamp: uint,
    original-flight-time: uint,
    optimized-flight-time: uint,
    fuel-efficiency-gain: uint,
    passenger-satisfaction: uint,
    weather-factor: uint,
    traffic-factor: uint,
    optimization-score: uint
  }
)

(define-map demand-forecasting
  { forecast-id: uint }
  {
    route-id: uint,
    forecast-period: uint,
    historical-demand: uint,
    predicted-demand: uint,
    seasonal-adjustment: uint,
    event-impact: uint,
    demand-confidence: uint,
    pricing-recommendation: uint
  }
)

(define-map service-quality
  { quality-id: uint }
  {
    flight-id: uint,
    passenger-id: principal,
    punctuality-score: uint,
    comfort-rating: uint,
    safety-perception: uint,
    overall-satisfaction: uint,
    feedback-timestamp: uint,
    improvement-suggestions: (string-ascii 150)
  }
)

(define-map dynamic-pricing
  { pricing-id: uint }
  {
    route-id: uint,
    base-price: uint,
    demand-multiplier: uint,
    time-of-day-factor: uint,
    weather-adjustment: uint,
    competition-factor: uint,
    final-price: uint,
    pricing-timestamp: uint
  }
)

;; Authorization Functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-valid-passenger (passenger principal))
  ;; In production, this would check passenger registration/verification
  true
)

(define-private (is-route-active (route-id uint))
  (match (map-get? transport-routes { route-id: route-id })
    route (is-eq (get route-status route) "active")
    false
  )
)

;; Route Management Functions
(define-public (create-transport-route
  (route-name (string-ascii 50))
  (origin-lat int)
  (origin-lon int)
  (dest-lat int)
  (dest-lon int)
  (estimated-time uint))
  (let ((route-id (+ (var-get total-routes) u1))
        (distance (calculate-route-distance origin-lat origin-lon dest-lat dest-lon))
        (base-fare (calculate-base-fare distance)))
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (<= distance MAX_ROUTE_DISTANCE) ERR_INVALID_INPUT)
    (asserts! (>= estimated-time MIN_FLIGHT_TIME) ERR_INVALID_INPUT)
    
    (map-set transport-routes
      { route-id: route-id }
      {
        route-name: route-name,
        origin-latitude: origin-lat,
        origin-longitude: origin-lon,
        destination-latitude: dest-lat,
        destination-longitude: dest-lon,
        distance-meters: distance,
        estimated-flight-time: estimated-time,
        base-fare: base-fare,
        demand-level: u50, ;; Initial moderate demand
        route-status: "active"
      }
    )
    
    (var-set total-routes route-id)
    (ok route-id)
  )
)

;; Fleet Management Functions
(define-public (register-fleet-aircraft
  (aircraft-type (string-ascii 30))
  (home-base-lat int)
  (home-base-lon int)
  (passenger-capacity uint))
  (let ((aircraft-id (+ (var-get total-fleet-aircraft) u1)))
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (<= passenger-capacity MAX_PASSENGERS_PER_FLIGHT) ERR_INVALID_INPUT)
    
    (map-set fleet-management
      { aircraft-id: aircraft-id }
      {
        aircraft-type: aircraft-type,
        home-base-latitude: home-base-lat,
        home-base-longitude: home-base-lon,
        current-location-lat: home-base-lat,
        current-location-lon: home-base-lon,
        passenger-capacity: passenger-capacity,
        operational-hours: u0,
        maintenance-due: (+ block-height u4320), ;; ~30 days
        utilization-rate: u0,
        aircraft-status: "available"
      }
    )
    
    (var-set total-fleet-aircraft aircraft-id)
    (ok aircraft-id)
  )
)

;; Passenger Booking Functions
(define-public (create-passenger-booking
  (route-id uint)
  (preferred-departure uint)
  (passenger-count uint)
  (special-requirements (string-ascii 100)))
  (let ((booking-id (+ (var-get active-bookings) u1))
        (route-fare (get-route-fare route-id))
        (total-fare (* route-fare passenger-count)))
    (asserts! (is-valid-passenger tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-route-active route-id) ERR_ROUTE_UNAVAILABLE)
    (asserts! (<= passenger-count MAX_PASSENGERS_PER_FLIGHT) ERR_CAPACITY_EXCEEDED)
    
    (map-set passenger-bookings
      { booking-id: booking-id }
      {
        passenger-id: tx-sender,
        route-id: route-id,
        flight-id: u0, ;; Will be assigned when flight is scheduled
        booking-timestamp: block-height,
        preferred-departure: preferred-departure,
        passenger-count: passenger-count,
        total-fare: total-fare,
        booking-status: "confirmed",
        special-requirements: special-requirements
      }
    )
    
    ;; Update route demand
    (update-route-demand route-id passenger-count)
    
    (var-set active-bookings booking-id)
    (ok booking-id)
  )
)

;; Route Optimization Functions
(define-public (optimize-route
  (route-id uint)
  (weather-conditions uint)
  (traffic-density uint))
  (let ((optimization-id (+ (var-get completed-flights) u1000)))
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (is-route-active route-id) ERR_NOT_FOUND)
    
    (match (map-get? transport-routes { route-id: route-id })
      route
      (let ((original-time (get estimated-flight-time route))
            (optimized-time (calculate-optimized-time original-time weather-conditions traffic-density))
            (efficiency-gain (calculate-efficiency-gain original-time optimized-time))
            (optimization-score (calculate-optimization-score efficiency-gain weather-conditions traffic-density)))
        
        (map-set route-optimization
          { optimization-id: optimization-id }
          {
            route-id: route-id,
            optimization-timestamp: block-height,
            original-flight-time: original-time,
            optimized-flight-time: optimized-time,
            fuel-efficiency-gain: efficiency-gain,
            passenger-satisfaction: u85, ;; Base satisfaction
            weather-factor: weather-conditions,
            traffic-factor: traffic-density,
            optimization-score: optimization-score
          }
        )
        
        ;; Update route with optimized flight time
        (map-set transport-routes
          { route-id: route-id }
          (merge route { estimated-flight-time: optimized-time })
        )
        
        (ok optimization-id)
      )
      ERR_NOT_FOUND
    )
  )
)

;; Demand Forecasting Functions
(define-public (generate-demand-forecast
  (route-id uint)
  (historical-demand uint)
  (seasonal-factor uint))
  (let ((forecast-id (+ (var-get total-routes) u2000)))
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    
    (let ((predicted-demand (calculate-demand-prediction historical-demand seasonal-factor))
          (confidence-level (calculate-forecast-confidence historical-demand predicted-demand))
          (pricing-recommendation (calculate-pricing-recommendation predicted-demand)))
      
      (map-set demand-forecasting
        { forecast-id: forecast-id }
        {
          route-id: route-id,
          forecast-period: u7, ;; 7 days forecast
          historical-demand: historical-demand,
          predicted-demand: predicted-demand,
          seasonal-adjustment: seasonal-factor,
          event-impact: u100, ;; No special events
          demand-confidence: confidence-level,
          pricing-recommendation: pricing-recommendation
        }
      )
      
      (ok forecast-id)
    )
  )
)

;; Service Quality Management
(define-public (record-service-feedback
  (flight-id uint)
  (punctuality-score uint)
  (comfort-rating uint)
  (overall-satisfaction uint)
  (suggestions (string-ascii 150)))
  (let ((quality-id (+ (var-get completed-flights) u2000)))
    (asserts! (<= punctuality-score u100) ERR_INVALID_INPUT)
    (asserts! (<= comfort-rating u100) ERR_INVALID_INPUT)
    (asserts! (<= overall-satisfaction u100) ERR_INVALID_INPUT)
    
    (map-set service-quality
      { quality-id: quality-id }
      {
        flight-id: flight-id,
        passenger-id: tx-sender,
        punctuality-score: punctuality-score,
        comfort-rating: comfort-rating,
        safety-perception: u95, ;; High safety default
        overall-satisfaction: overall-satisfaction,
        feedback-timestamp: block-height,
        improvement-suggestions: suggestions
      }
    )
    
    ;; Update system efficiency based on feedback
    (update-system-efficiency overall-satisfaction)
    
    (ok quality-id)
  )
)

;; Dynamic Pricing Functions
(define-public (calculate-dynamic-pricing
  (route-id uint)
  (current-demand uint)
  (time-factor uint)
  (weather-impact uint))
  (let ((pricing-id (+ (var-get active-bookings) u3000)))
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    
    (match (map-get? transport-routes { route-id: route-id })
      route
      (let ((base-price (get base-fare route))
            (demand-multiplier (calculate-demand-multiplier current-demand))
            (final-price (calculate-final-price base-price demand-multiplier time-factor weather-impact)))
        
        (map-set dynamic-pricing
          { pricing-id: pricing-id }
          {
            route-id: route-id,
            base-price: base-price,
            demand-multiplier: demand-multiplier,
            time-of-day-factor: time-factor,
            weather-adjustment: weather-impact,
            competition-factor: u100, ;; No competition adjustment
            final-price: final-price,
            pricing-timestamp: block-height
          }
        )
        
        (ok final-price)
      )
      ERR_NOT_FOUND
    )
  )
)

;; Helper Functions
(define-private (calculate-route-distance (lat1 int) (lon1 int) (lat2 int) (lon2 int))
  ;; Simplified distance calculation - would use haversine formula in production
  (let ((lat-diff (if (> lat1 lat2) (- lat1 lat2) (- lat2 lat1)))
        (lon-diff (if (> lon1 lon2) (- lon1 lon2) (- lon2 lon1))))
    (+ (to-uint lat-diff) (to-uint lon-diff))
  )
)

(define-private (calculate-base-fare (distance uint))
  (/ (* distance BASE_FARE_PER_KM) u1000) ;; Convert to base fare
)

(define-private (get-route-fare (route-id uint))
  (match (map-get? transport-routes { route-id: route-id })
    route (get base-fare route)
    u0
  )
)

(define-private (update-route-demand (route-id uint) (additional-demand uint))
  (match (map-get? transport-routes { route-id: route-id })
    route
    (let ((current-demand (get demand-level route))
          (new-demand (+ current-demand additional-demand)))
      (map-set transport-routes
        { route-id: route-id }
        (merge route { demand-level: new-demand })
      )
    )
    false
  )
)

(define-private (calculate-optimized-time (original-time uint) (weather uint) (traffic uint))
  ;; Calculate optimized flight time based on conditions
  (let ((weather-adjustment (if (< weather u50) u90 u100))
        (traffic-adjustment (if (< traffic u50) u95 u105)))
    (/ (* original-time weather-adjustment traffic-adjustment) u10000)
  )
)

(define-private (calculate-efficiency-gain (original uint) (optimized uint))
  (if (< optimized original)
    (/ (* (- original optimized) u100) original)
    u0
  )
)

(define-private (calculate-optimization-score (efficiency-gain uint) (weather uint) (traffic uint))
  (+ efficiency-gain (/ (+ weather traffic) u2))
)

(define-private (calculate-demand-prediction (historical uint) (seasonal uint))
  (/ (* historical seasonal) u100)
)

(define-private (calculate-forecast-confidence (historical uint) (predicted uint))
  (let ((variance (if (> predicted historical) 
                    (- predicted historical) 
                    (- historical predicted))))
    (if (< variance u20) u90 u70) ;; High confidence if variance is low
  )
)

(define-private (calculate-pricing-recommendation (demand uint))
  (if (> demand u80) u120 ;; 20% increase for high demand
      (if (< demand u40) u80 ;; 20% decrease for low demand
          u100)) ;; No change for moderate demand
)

(define-private (calculate-demand-multiplier (demand uint))
  (if (> demand u80) u130 ;; 30% premium for high demand
      (if (< demand u40) u80 ;; 20% discount for low demand
          u100)) ;; Base price for moderate demand
)

(define-private (calculate-final-price (base-price uint) (demand-mult uint) (time-factor uint) (weather-impact uint))
  (/ (* (* (* base-price demand-mult) time-factor) weather-impact) u1000000)
)

(define-private (update-system-efficiency (satisfaction uint))
  (let ((current-efficiency (var-get system-efficiency-score))
        (adjustment (if (> satisfaction u80) u1 (- u0 u1)))
        (new-efficiency (+ current-efficiency adjustment)))
    (var-set system-efficiency-score (if (> new-efficiency u100) u100 new-efficiency))
  )
)

;; Read-only Functions
(define-read-only (get-transport-route (route-id uint))
  (map-get? transport-routes { route-id: route-id })
)

(define-read-only (get-passenger-booking (booking-id uint))
  (map-get? passenger-bookings { booking-id: booking-id })
)

(define-read-only (get-fleet-aircraft (aircraft-id uint))
  (map-get? fleet-management { aircraft-id: aircraft-id })
)

(define-read-only (get-route-optimization (optimization-id uint))
  (map-get? route-optimization { optimization-id: optimization-id })
)

(define-read-only (get-demand-forecast (forecast-id uint))
  (map-get? demand-forecasting { forecast-id: forecast-id })
)

(define-read-only (get-service-quality (quality-id uint))
  (map-get? service-quality { quality-id: quality-id })
)

(define-read-only (get-pricing-info (pricing-id uint))
  (map-get? dynamic-pricing { pricing-id: pricing-id })
)

(define-read-only (get-system-metrics)
  {
    total-routes: (var-get total-routes),
    active-bookings: (var-get active-bookings),
    total-fleet-aircraft: (var-get total-fleet-aircraft),
    completed-flights: (var-get completed-flights),
    system-efficiency-score: (var-get system-efficiency-score)
  }
)
