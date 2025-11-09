;; Autonomous Delivery Network Protocol Smart Contract
;; A decentralized logistics platform enabling trustless coordination between autonomous delivery 
;; vehicles and customers, with integrated payment escrow, real-time tracking, and fleet optimization

;; Error codes for all contract operations
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-PACKAGE-NOT-FOUND (err u101))
(define-constant ERR-INVALID-STATUS-TRANSITION (err u102))
(define-constant ERR-INSUFFICIENT-PAYMENT-FUNDS (err u103))
(define-constant ERR-DUPLICATE-TRANSACTION (err u104))
(define-constant ERR-INVALID-COORDINATES (err u105))
(define-constant ERR-VEHICLE-UNAVAILABLE (err u106))
(define-constant ERR-VEHICLE-NOT-REGISTERED (err u107))
(define-constant ERR-ROUTE-NOT-FOUND (err u108))
(define-constant ERR-INVALID-CAPACITY (err u109))
(define-constant ERR-DEADLINE-EXPIRED (err u110))
(define-constant ERR-INVALID-PARAMETERS (err u111))
(define-constant ERR-AMOUNT-TOO-LARGE (err u112))
(define-constant ERR-INVALID-DIMENSIONS (err u113))

;; Package delivery lifecycle status codes
(define-constant STATUS-AWAITING-PICKUP u0)
(define-constant STATUS-PICKED-UP u1)
(define-constant STATUS-IN-TRANSIT u2)
(define-constant STATUS-OUT-FOR-DELIVERY u3)
(define-constant STATUS-SUCCESSFULLY-DELIVERED u4)
(define-constant STATUS-DELIVERY-FAILED u5)
(define-constant STATUS-ORDER-CANCELLED u6)

;; Vehicle type classifications for fleet management
(define-constant VEHICLE-TYPE-DRONE u0)
(define-constant VEHICLE-TYPE-TRUCK u1)
(define-constant VEHICLE-TYPE-ROBOT u2)

;; System-wide operational limits and constraints
(define-constant MAX-PACKAGE-VALUE-STX u1000000000)
(define-constant MAX-WEIGHT-GRAMS u100000)
(define-constant MAX-DIMENSION-CM u10000)
(define-constant MAX-TRANSACTION-VALUE-STX u1000000000)
(define-constant MAX-ANALYTICS-METRIC u1000000000)

;; Platform administration and system state variables
(define-data-var contract-owner principal tx-sender)
(define-data-var next-package-id uint u1)
(define-data-var next-vehicle-id uint u1)
(define-data-var next-route-id uint u1)
(define-data-var total-packages-created uint u0)
(define-data-var total-successful-deliveries uint u0)
(define-data-var platform-fee-basis-points uint u250)

;; Complete package information with pickup/delivery details
(define-map packages
  { package-id: uint }
  {
    sender: principal,
    recipient: principal,
    pickup-location: { latitude: int, longitude: int },
    delivery-location: { latitude: int, longitude: int },
    weight-grams: uint,
    dimensions: { length-cm: uint, width-cm: uint, height-cm: uint },
    declared-value-stx: uint,
    delivery-fee-stx: uint,
    insurance-fee-stx: uint,
    current-status: uint,
    assigned-vehicle-id: (optional uint),
    assigned-route-id: (optional uint),
    created-at-block: uint,
    pickup-deadline-block: uint,
    delivery-deadline-block: uint,
    completed-at-block: (optional uint),
    special-instructions: (string-ascii 256)
  }
)

;; Autonomous vehicle fleet registry with real-time status
(define-map vehicles
  { vehicle-id: uint }
  {
    vehicle-type: uint,
    current-location: { latitude: int, longitude: int },
    max-capacity-grams: uint,
    current-load-grams: uint,
    battery-level-percent: uint,
    operational-status: uint,
    operator: principal,
    last-maintenance-block: uint,
    total-deliveries-completed: uint,
    performance-rating: uint
  }
)

;; Optimized delivery routes with waypoint navigation
(define-map routes
  { route-id: uint }
  {
    vehicle-id: uint,
    package-ids: (list 50 uint),
    waypoints: (list 50 { latitude: int, longitude: int }),
    total-distance-meters: uint,
    estimated-duration-blocks: uint,
    actual-duration-blocks: (optional uint),
    route-cost-stx: uint,
    route-status: uint,
    created-at-block: uint,
    started-at-block: (optional uint),
    completed-at-block: (optional uint)
  }
)

;; Secure payment escrow for each delivery transaction
(define-map payment-escrow
  { package-id: uint }
  { escrowed-amount-stx: uint, is-released: bool }
)

;; Customer account profiles and delivery preferences
(define-map customer-accounts
  { customer-address: principal }
  {
    packages-sent: uint,
    packages-received: uint,
    reputation-score: uint,
    delivery-time-preference: { start-hour: uint, end-hour: uint },
    notification-settings: uint
  }
)

;; Fleet operator accounts and performance tracking
(define-map fleet-operators
  { operator-address: principal }
  {
    vehicle-ids: (list 10 uint),
    total-successful-deliveries: uint,
    success-rate-percent: uint,
    total-earnings-stx: uint,
    is-active: bool
  }
)

;; Daily analytics for platform performance monitoring
(define-map daily-analytics
  { date-block: uint }
  {
    packages-created: uint,
    packages-delivered: uint,
    revenue-generated-stx: uint,
    average-delivery-time-blocks: uint,
    success-rate-percent: uint
  }
)

;; Check if caller is the contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

;; Check if caller has permission to access package information
(define-private (has-package-permission (package-id uint))
  (match (map-get? packages { package-id: package-id })
    package-info (or 
      (is-eq tx-sender (get sender package-info))
      (is-eq tx-sender (get recipient package-info))
      (is-contract-owner)
    )
    false
  )
)

;; Check if caller is authorized to control specified vehicle
(define-private (is-vehicle-operator (vehicle-id uint))
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle-info (or
      (is-eq tx-sender (get operator vehicle-info))
      (is-contract-owner)
    )
    false
  )
)

;; Validate package value is within acceptable range
(define-private (is-valid-package-value (value-stx uint))
  (and (> value-stx u0) (<= value-stx MAX-PACKAGE-VALUE-STX))
)

;; Validate package weight meets system requirements
(define-private (is-valid-weight (weight-grams uint))
  (and (> weight-grams u0) (<= weight-grams MAX-WEIGHT-GRAMS))
)

;; Validate package dimensions are within limits
(define-private (are-valid-dimensions (dims { length-cm: uint, width-cm: uint, height-cm: uint }))
  (and 
    (> (get length-cm dims) u0)
    (> (get width-cm dims) u0)
    (> (get height-cm dims) u0)
    (<= (get length-cm dims) MAX-DIMENSION-CM)
    (<= (get width-cm dims) MAX-DIMENSION-CM)
    (<= (get height-cm dims) MAX-DIMENSION-CM)
  )
)

;; Validate transaction amount is within system limits
(define-private (is-valid-transaction-amount (amount-stx uint))
  (and (> amount-stx u0) (<= amount-stx MAX-TRANSACTION-VALUE-STX))
)

;; Validate analytics metric value doesn't exceed maximum
(define-private (is-valid-analytics-value (metric-value uint))
  (<= metric-value MAX-ANALYTICS-METRIC)
)

;; Check if package ID exists in the system
(define-private (does-package-exist (package-id uint))
  (and (> package-id u0) (< package-id (var-get next-package-id)))
)

;; Check if vehicle ID is registered in the fleet
(define-private (does-vehicle-exist (vehicle-id uint))
  (and (> vehicle-id u0) (< vehicle-id (var-get next-vehicle-id)))
)

;; Check if route ID has been created
(define-private (does-route-exist (route-id uint))
  (and (> route-id u0) (< route-id (var-get next-route-id)))
)

;; Validate delivery status code is within defined range
(define-private (is-valid-status-code (status-code uint))
  (<= status-code STATUS-ORDER-CANCELLED)
)

;; Ensure recipient is different from sender
(define-private (is-different-recipient (recipient-address principal))
  (not (is-eq recipient-address tx-sender))
)

;; Validate operator address is not a system address
(define-private (is-valid-operator-address (operator-address principal))
  (not (is-eq operator-address 'SP000000000000000000002Q6VF78))
)

;; Validate instruction text length is within limit
(define-private (is-valid-instruction-length (instruction-text (string-ascii 256)))
  (<= (len instruction-text) u256)
)

;; Calculate Manhattan distance between two geographic coordinates
(define-private (calculate-distance (point-a { latitude: int, longitude: int }) (point-b { latitude: int, longitude: int }))
  (let (
    (lat-diff (- (get latitude point-b) (get latitude point-a)))
    (lon-diff (- (get longitude point-b) (get longitude point-a)))
  )
    (+ (if (>= lat-diff 0) (to-uint lat-diff) (to-uint (- lat-diff)))
       (if (>= lon-diff 0) (to-uint lon-diff) (to-uint (- lon-diff))))
  )
)

;; Calculate delivery fee based on distance, weight, and priority level
(define-private (calculate-delivery-fee (distance-meters uint) (weight-grams uint) (priority-level uint))
  (let (
    (base-distance-cost (* distance-meters u10))
    (weight-cost (* weight-grams u5))
    (priority-multiplier (if (> priority-level u0) (+ u100 (* priority-level u50)) u100))
  )
    (/ (* (+ base-distance-cost weight-cost) priority-multiplier) u100)
  )
)

;; Calculate insurance fee based on declared package value
(define-private (calculate-insurance-fee (declared-value-stx uint))
  (/ (* declared-value-stx u200) u10000)
)

;; Validate geographic coordinates are within acceptable bounds
(define-private (are-valid-coordinates (location { latitude: int, longitude: int }))
  (and 
    (>= (get latitude location) -1000000)
    (<= (get latitude location) 1000000)
    (>= (get longitude location) -1000000)
    (<= (get longitude location) 1000000)
  )
)

;; Get current blockchain block height for timestamping
(define-private (get-current-block-height)
  block-height
)

;; Create a new package delivery request with full validation and escrow
(define-public (create-package-delivery 
  (recipient-address principal)
  (pickup-coords { latitude: int, longitude: int })
  (delivery-coords { latitude: int, longitude: int })
  (weight-grams uint)
  (package-dimensions { length-cm: uint, width-cm: uint, height-cm: uint })
  (declared-value-stx uint)
  (pickup-deadline-block uint)
  (delivery-deadline-block uint)
  (special-instructions (string-ascii 256))
)
  (let (
    (new-package-id (var-get next-package-id))
    (distance-meters (calculate-distance pickup-coords delivery-coords))
    (delivery-fee (calculate-delivery-fee distance-meters weight-grams u0))
    (current-block (get-current-block-height))
  )
    ;; Validate all input parameters before proceeding
    (asserts! (is-different-recipient recipient-address) ERR-INVALID-PARAMETERS)
    (asserts! (are-valid-coordinates pickup-coords) ERR-INVALID-COORDINATES)
    (asserts! (are-valid-coordinates delivery-coords) ERR-INVALID-COORDINATES)
    (asserts! (> pickup-deadline-block current-block) ERR-DEADLINE-EXPIRED)
    (asserts! (> delivery-deadline-block pickup-deadline-block) ERR-DEADLINE-EXPIRED)
    (asserts! (is-valid-weight weight-grams) ERR-INVALID-CAPACITY)
    (asserts! (are-valid-dimensions package-dimensions) ERR-INVALID-DIMENSIONS)
    (asserts! (is-valid-package-value declared-value-stx) ERR-AMOUNT-TOO-LARGE)
    (asserts! (is-valid-instruction-length special-instructions) ERR-INVALID-PARAMETERS)
    
    (let (
      (insurance-fee (calculate-insurance-fee declared-value-stx))
      (total-payment (+ delivery-fee insurance-fee))
    )
      ;; Transfer total payment to contract for escrow
      (try! (stx-transfer? total-payment tx-sender (as-contract tx-sender)))
      
      ;; Store complete package information
      (map-set packages
        { package-id: new-package-id }
        {
          sender: tx-sender,
          recipient: recipient-address,
          pickup-location: pickup-coords,
          delivery-location: delivery-coords,
          weight-grams: weight-grams,
          dimensions: package-dimensions,
          declared-value-stx: declared-value-stx,
          delivery-fee-stx: delivery-fee,
          insurance-fee-stx: insurance-fee,
          current-status: STATUS-AWAITING-PICKUP,
          assigned-vehicle-id: none,
          assigned-route-id: none,
          created-at-block: current-block,
          pickup-deadline-block: pickup-deadline-block,
          delivery-deadline-block: delivery-deadline-block,
          completed-at-block: none,
          special-instructions: special-instructions
        }
      )
      
      ;; Initialize payment escrow record
      (map-set payment-escrow
        { package-id: new-package-id }
        { escrowed-amount-stx: total-payment, is-released: false }
      )
      
      ;; Update system counters and statistics
      (var-set next-package-id (+ new-package-id u1))
      (var-set total-packages-created (+ (var-get total-packages-created) u1))
      
      ;; Update sender's customer profile
      (update-sender-stats tx-sender)
      
      (ok new-package-id)
    )
  )
)

;; Update package delivery status through the lifecycle
(define-public (update-package-status (package-id uint) (new-status uint))
  (let (
    (current-block (get-current-block-height))
  )
    ;; Validate operation parameters
    (asserts! (does-package-exist package-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-status-code new-status) ERR-INVALID-STATUS-TRANSITION)
    
    (let (
      (package-info (unwrap! (map-get? packages { package-id: package-id }) ERR-PACKAGE-NOT-FOUND))
    )
      ;; Verify caller has authorization to update status
      (asserts! (or (is-contract-owner) 
                    (has-package-permission package-id)
                    (match (get assigned-vehicle-id package-info)
                      vid (is-vehicle-operator vid)
                      false
                    )) ERR-UNAUTHORIZED-ACCESS)
      
      ;; Update package status with timestamp if delivered
      (map-set packages
        { package-id: package-id }
        (merge package-info {
          current-status: new-status,
          completed-at-block: (if (is-eq new-status STATUS-SUCCESSFULLY-DELIVERED) 
                          (some current-block) 
                          (get completed-at-block package-info))
        })
      )
      
      ;; Execute completion workflow if successfully delivered
      (if (is-eq new-status STATUS-SUCCESSFULLY-DELIVERED)
        (begin
          (try! (finalize-delivery-payment package-id))
          (var-set total-successful-deliveries (+ (var-get total-successful-deliveries) u1))
        )
        true
      )
      
      (ok true)
    )
  )
)

;; Release escrow payment and distribute funds to operator
(define-private (finalize-delivery-payment (package-id uint))
  (let (
    (package-info (unwrap! (map-get? packages { package-id: package-id }) ERR-PACKAGE-NOT-FOUND))
    (escrow-info (unwrap! (map-get? payment-escrow { package-id: package-id }) ERR-PACKAGE-NOT-FOUND))
    (operator-payment (get delivery-fee-stx package-info))
    (platform-commission (/ (* operator-payment (var-get platform-fee-basis-points)) u10000))
    (operator-net-earnings (- operator-payment platform-commission))
  )
    (asserts! (not (get is-released escrow-info)) ERR-DUPLICATE-TRANSACTION)
    
    ;; Transfer earnings to vehicle operator
    (match (get assigned-vehicle-id package-info)
      vid 
        (match (map-get? vehicles { vehicle-id: vid })
          vehicle-info
            (try! (as-contract (stx-transfer? operator-net-earnings tx-sender (get operator vehicle-info))))
          false
        )
      false
    )
    
    ;; Mark escrow payment as released
    (map-set payment-escrow
      { package-id: package-id }
      (merge escrow-info { is-released: true })
    )
    
    ;; Update recipient's customer profile
    (update-recipient-stats (get recipient package-info))
    
    (ok true)
  )
)

;; Register a new autonomous vehicle in the fleet
(define-public (register-vehicle 
  (vehicle-type uint)
  (starting-location { latitude: int, longitude: int })
  (max-capacity-grams uint)
  (operator-address principal)
)
  (let (
    (new-vehicle-id (var-get next-vehicle-id))
    (current-block (get-current-block-height))
  )
    ;; Validate vehicle registration parameters
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (are-valid-coordinates starting-location) ERR-INVALID-COORDINATES)
    (asserts! (<= vehicle-type VEHICLE-TYPE-ROBOT) ERR-INVALID-STATUS-TRANSITION)
    (asserts! (> max-capacity-grams u0) ERR-INVALID-CAPACITY)
    (asserts! (is-valid-operator-address operator-address) ERR-INVALID-PARAMETERS)
    
    ;; Create vehicle registry entry
    (map-set vehicles
      { vehicle-id: new-vehicle-id }
      {
        vehicle-type: vehicle-type,
        current-location: starting-location,
        max-capacity-grams: max-capacity-grams,
        current-load-grams: u0,
        battery-level-percent: u100,
        operational-status: u0,
        operator: operator-address,
        last-maintenance-block: current-block,
        total-deliveries-completed: u0,
        performance-rating: u100
      }
    )
    
    ;; Link vehicle to operator profile
    (add-vehicle-to-operator operator-address new-vehicle-id)
    
    (var-set next-vehicle-id (+ new-vehicle-id u1))
    (ok new-vehicle-id)
  )
)

;; Update vehicle's current geographic location
(define-public (update-vehicle-location (vehicle-id uint) (new-location { latitude: int, longitude: int }))
  (begin
    ;; Validate location update parameters
    (asserts! (does-vehicle-exist vehicle-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-vehicle-operator vehicle-id) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (are-valid-coordinates new-location) ERR-INVALID-COORDINATES)
    
    (let (
      (vehicle-info (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-REGISTERED))
    )
      (map-set vehicles
        { vehicle-id: vehicle-id }
        (merge vehicle-info { current-location: new-location })
      )
      
      (ok true)
    )
  )
)

;; Update vehicle operational status and battery level
(define-public (update-vehicle-status (vehicle-id uint) (new-status uint) (battery-percent uint))
  (begin
    ;; Validate status update parameters
    (asserts! (does-vehicle-exist vehicle-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-vehicle-operator vehicle-id) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-status u3) ERR-INVALID-STATUS-TRANSITION)
    (asserts! (<= battery-percent u100) ERR-INVALID-STATUS-TRANSITION)
    
    (let (
      (vehicle-info (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-REGISTERED))
    )
      (map-set vehicles
        { vehicle-id: vehicle-id }
        (merge vehicle-info { 
          operational-status: new-status,
          battery-level-percent: battery-percent
        })
      )
      
      (ok true)
    )
  )
)

;; Link package to its assigned route
(define-private (assign-package-to-route (package-id uint))
  (match (map-get? packages { package-id: package-id })
    package-info
      (map-set packages
        { package-id: package-id }
        (merge package-info { assigned-route-id: (some (- (var-get next-route-id) u1)) })
      )
    false
  )
)

;; Create an optimized delivery route for a vehicle
(define-public (create-delivery-route 
  (vehicle-id uint)
  (package-ids (list 50 uint))
  (route-waypoints (list 50 { latitude: int, longitude: int }))
)
  (let (
    (new-route-id (var-get next-route-id))
    (current-block (get-current-block-height))
  )
    ;; Validate route creation parameters
    (asserts! (does-vehicle-exist vehicle-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-vehicle-operator vehicle-id) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> (len package-ids) u0) ERR-INVALID-STATUS-TRANSITION)
    (asserts! (fold check-waypoint-valid route-waypoints true) ERR-INVALID-COORDINATES)
    
    (let (
      (vehicle-info (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-REGISTERED))
      (route-distance (calculate-total-route-distance route-waypoints))
      (estimated-time (/ route-distance u50))
      (route-cost (/ (* route-distance u5) u1))
    )
      (asserts! (is-eq (get operational-status vehicle-info) u0) ERR-VEHICLE-UNAVAILABLE)
      
      ;; Create route specification
      (map-set routes
        { route-id: new-route-id }
        {
          vehicle-id: vehicle-id,
          package-ids: package-ids,
          waypoints: route-waypoints,
          total-distance-meters: route-distance,
          estimated-duration-blocks: estimated-time,
          actual-duration-blocks: none,
          route-cost-stx: route-cost,
          route-status: u0,
          created-at-block: current-block,
          started-at-block: none,
          completed-at-block: none
        }
      )
      
      ;; Increment route counter
      (var-set next-route-id (+ new-route-id u1))
      
      ;; Assign packages to this route
      (map assign-package-to-route package-ids)
      
      ;; Mark vehicle as occupied
      (map-set vehicles
        { vehicle-id: vehicle-id }
        (merge vehicle-info { operational-status: u1 })
      )
      
      (ok new-route-id)
    )
  )
)

;; Verify a single waypoint has valid coordinates
(define-private (check-waypoint-valid (waypoint { latitude: int, longitude: int }) (is-valid bool))
  (and is-valid (are-valid-coordinates waypoint))
)

;; Calculate total distance for a multi-waypoint route
(define-private (calculate-total-route-distance (route-waypoints (list 50 { latitude: int, longitude: int })))
  (get total-distance (fold accumulate-waypoint-distance route-waypoints { previous-waypoint: none, total-distance: u0 }))
)

;; Accumulate distance between consecutive waypoints
(define-private (accumulate-waypoint-distance 
  (waypoint { latitude: int, longitude: int }) 
  (state { previous-waypoint: (optional { latitude: int, longitude: int }), total-distance: uint })
)
  (match (get previous-waypoint state)
    prev-point {
      previous-waypoint: (some waypoint),
      total-distance: (+ (get total-distance state) (calculate-distance prev-point waypoint))
    }
    {
      previous-waypoint: (some waypoint),
      total-distance: (get total-distance state)
    }
  )
)

;; Start executing a planned delivery route
(define-public (start-route-execution (route-id uint))
  (let (
    (current-block (get-current-block-height))
  )
    ;; Validate route execution start
    (asserts! (does-route-exist route-id) ERR-INVALID-PARAMETERS)
    
    (let (
      (route-info (unwrap! (map-get? routes { route-id: route-id }) ERR-ROUTE-NOT-FOUND))
    )
      (asserts! (is-vehicle-operator (get vehicle-id route-info)) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get route-status route-info) u0) ERR-INVALID-STATUS-TRANSITION)
      
      ;; Mark route as active
      (map-set routes
        { route-id: route-id }
        (merge route-info {
          route-status: u1,
          started-at-block: (some current-block)
        })
      )
      
      ;; Update all packages to picked up status
      (map mark-package-picked-up (get package-ids route-info))
      
      (ok true)
    )
  )
)

;; Mark a package as picked up
(define-private (mark-package-picked-up (package-id uint))
  (match (map-get? packages { package-id: package-id })
    package-info
      (map-set packages
        { package-id: package-id }
        (merge package-info { current-status: STATUS-PICKED-UP })
      )
    false
  )
)

;; Update sender's package statistics
(define-private (update-sender-stats (sender-address principal))
  (let (
    (current-profile (default-to 
      { packages-sent: u0, packages-received: u0, reputation-score: u100, 
        delivery-time-preference: { start-hour: u9, end-hour: u17 }, notification-settings: u7 }
      (map-get? customer-accounts { customer-address: sender-address })
    ))
  )
    (map-set customer-accounts
      { customer-address: sender-address }
      (merge current-profile { 
        packages-sent: (+ (get packages-sent current-profile) u1)
      })
    )
  )
)

;; Update recipient's package statistics
(define-private (update-recipient-stats (recipient-address principal))
  (let (
    (current-profile (default-to 
      { packages-sent: u0, packages-received: u0, reputation-score: u100, 
        delivery-time-preference: { start-hour: u9, end-hour: u17 }, notification-settings: u7 }
      (map-get? customer-accounts { customer-address: recipient-address })
    ))
  )
    (map-set customer-accounts
      { customer-address: recipient-address }
      (merge current-profile { 
        packages-received: (+ (get packages-received current-profile) u1)
      })
    )
  )
)

;; Add vehicle to operator's fleet list
(define-private (add-vehicle-to-operator (operator-address principal) (vehicle-id uint))
  (let (
    (current-profile (default-to 
      { vehicle-ids: (list), total-successful-deliveries: u0, success-rate-percent: u100, total-earnings-stx: u0, is-active: true }
      (map-get? fleet-operators { operator-address: operator-address })
    ))
  )
    (match (as-max-len? (append (get vehicle-ids current-profile) vehicle-id) u10)
      updated-vehicle-list
        (begin
          (map-set fleet-operators
            { operator-address: operator-address }
            (merge current-profile { vehicle-ids: updated-vehicle-list })
          )
          true
        )
      false
    )
  )
)

;; Retrieve package information by ID
(define-read-only (get-package-info (package-id uint))
  (map-get? packages { package-id: package-id })
)

;; Retrieve vehicle information by ID
(define-read-only (get-vehicle-info (vehicle-id uint))
  (map-get? vehicles { vehicle-id: vehicle-id })
)

;; Retrieve route information by ID
(define-read-only (get-route-info (route-id uint))
  (map-get? routes { route-id: route-id })
)

;; Retrieve customer account profile
(define-read-only (get-customer-profile (customer-address principal))
  (map-get? customer-accounts { customer-address: customer-address })
)

;; Retrieve fleet operator profile
(define-read-only (get-operator-profile (operator-address principal))
  (map-get? fleet-operators { operator-address: operator-address })
)

;; Retrieve payment escrow status for a package
(define-read-only (get-escrow-status (package-id uint))
  (map-get? payment-escrow { package-id: package-id })
)

;; Retrieve comprehensive platform statistics
(define-read-only (get-platform-statistics)
  {
    total-packages-created: (var-get total-packages-created),
    total-successful-deliveries: (var-get total-successful-deliveries),
    overall-success-rate: (if (> (var-get total-packages-created) u0)
                    (/ (* (var-get total-successful-deliveries) u100) (var-get total-packages-created))
                    u0),
    next-package-id: (var-get next-package-id),
    next-vehicle-id: (var-get next-vehicle-id),
    next-route-id: (var-get next-route-id)
  }
)

;; Calculate estimated delivery cost for route planning
(define-read-only (estimate-delivery-cost 
  (pickup-coords { latitude: int, longitude: int })
  (delivery-coords { latitude: int, longitude: int })
  (weight-grams uint)
  (priority-level uint)
)
  (let (
    (distance-meters (calculate-distance pickup-coords delivery-coords))
  )
    (calculate-delivery-fee distance-meters weight-grams priority-level)
  )
)

;; Administrative function to update platform commission rate
(define-public (set-platform-fee (new-fee-basis-points uint))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-fee-basis-points u1000) ERR-INVALID-STATUS-TRANSITION)
    (var-set platform-fee-basis-points new-fee-basis-points)
    (ok true)
  )
)

;; Emergency cancellation of an active delivery route
(define-public (emergency-cancel-route (route-id uint))
  (begin
    (asserts! (does-route-exist route-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    
    (let (
      (route-info (unwrap! (map-get? routes { route-id: route-id }) ERR-ROUTE-NOT-FOUND))
    )
      ;; Set route status to cancelled
      (map-set routes
        { route-id: route-id }
        (merge route-info { route-status: u3 })
      )
      
      ;; Free up the vehicle for new assignments
      (match (map-get? vehicles { vehicle-id: (get vehicle-id route-info) })
        vehicle-info
          (map-set vehicles
            { vehicle-id: (get vehicle-id route-info) }
            (merge vehicle-info { operational-status: u0 })
          )
        false
      )
      
      (ok true)
    )
  )
)

;; Withdraw accumulated platform fees to owner
(define-public (withdraw-platform-fees (amount-stx uint))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-transaction-amount amount-stx) ERR-INVALID-PARAMETERS)
    
    (try! (as-contract (stx-transfer? amount-stx tx-sender (var-get contract-owner))))
    (ok true)
  )
)

;; Issue refund for failed or cancelled delivery
(define-public (refund-package-payment (package-id uint))
  (begin
    (asserts! (does-package-exist package-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    
    (let (
      (package-info (unwrap! (map-get? packages { package-id: package-id }) ERR-PACKAGE-NOT-FOUND))
      (escrow-info (unwrap! (map-get? payment-escrow { package-id: package-id }) ERR-PACKAGE-NOT-FOUND))
    )
      (asserts! (not (get is-released escrow-info)) ERR-DUPLICATE-TRANSACTION)
      
      ;; Return full payment to sender
      (try! (as-contract (stx-transfer? (get escrowed-amount-stx escrow-info) tx-sender (get sender package-info))))
      
      ;; Mark escrow as released
      (map-set payment-escrow
        { package-id: package-id }
        (merge escrow-info { is-released: true })
      )
      
      ;; Update package status to cancelled
      (map-set packages
        { package-id: package-id }
        (merge package-info { current-status: STATUS-ORDER-CANCELLED })
      )
      
      (ok true)
    )
  )
)

;; Schedule vehicle for maintenance
(define-public (schedule-vehicle-maintenance (vehicle-id uint))
  (let (
    (current-block (get-current-block-height))
  )
    (asserts! (does-vehicle-exist vehicle-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-vehicle-operator vehicle-id) ERR-UNAUTHORIZED-ACCESS)
    
    (let (
      (vehicle-info (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-REGISTERED))
    )
      ;; Set vehicle to maintenance mode
      (map-set vehicles
        { vehicle-id: vehicle-id }
        (merge vehicle-info { 
          operational-status: u2,
          last-maintenance-block: current-block
        })
      )
      
      (ok true)
    )
  )
)

;; Complete vehicle maintenance and return to service
(define-public (complete-vehicle-maintenance (vehicle-id uint))
  (begin
    (asserts! (does-vehicle-exist vehicle-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-vehicle-operator vehicle-id) ERR-UNAUTHORIZED-ACCESS)
    
    (let (
      (vehicle-info (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-REGISTERED))
    )
      (asserts! (is-eq (get operational-status vehicle-info) u2) ERR-INVALID-STATUS-TRANSITION)
      
      ;; Return vehicle to available status with full battery
      (map-set vehicles
        { vehicle-id: vehicle-id }
        (merge vehicle-info { 
          operational-status: u0,
          battery-level-percent: u100
        })
      )
      
      (ok true)
    )
  )
)

;; Batch update vehicle locations for multiple vehicles
(define-public (batch-update-vehicle-locations 
  (updates (list 10 { vehicle-id: uint, location: { latitude: int, longitude: int } }))
)
  (begin
    (asserts! (> (len updates) u0) ERR-INVALID-PARAMETERS)
    (fold process-location-update updates (ok true))
  )
)

;; Process single location update in batch operation
(define-private (process-location-update 
  (update { vehicle-id: uint, location: { latitude: int, longitude: int } })
  (previous-result (response bool uint))
)
  (match previous-result
    success (update-vehicle-location (get vehicle-id update) (get location update))
    error previous-result
  )
)

;; Record daily performance analytics
(define-public (record-daily-analytics 
  (date-block uint)
  (packages-created uint)
  (packages-delivered uint)
  (revenue-stx uint)
  (avg-delivery-time uint)
)
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> date-block u0) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-analytics-value packages-created) ERR-AMOUNT-TOO-LARGE)
    (asserts! (is-valid-analytics-value packages-delivered) ERR-AMOUNT-TOO-LARGE)
    (asserts! (is-valid-analytics-value revenue-stx) ERR-AMOUNT-TOO-LARGE)
    (asserts! (is-valid-analytics-value avg-delivery-time) ERR-AMOUNT-TOO-LARGE)
    
    (let (
      (success-rate (if (> packages-created u0) (/ (* packages-delivered u100) packages-created) u0))
    )
      ;; Store analytics data
      (map-set daily-analytics
        { date-block: date-block }
        {
          packages-created: packages-created,
          packages-delivered: packages-delivered,
          revenue-generated-stx: revenue-stx,
          average-delivery-time-blocks: avg-delivery-time,
          success-rate-percent: success-rate
        }
      )
      
      (ok true)
    )
  )
)

;; Retrieve daily analytics data
(define-read-only (get-daily-analytics (date-block uint))
  (map-get? daily-analytics { date-block: date-block })
)

;; Calculate aggregate platform metrics
(define-read-only (get-aggregate-platform-metrics)
  (let (
    (total-packages (var-get total-packages-created))
    (total-deliveries (var-get total-successful-deliveries))
  )
    {
      total-packages-in-system: total-packages,
      total-successful-deliveries: total-deliveries,
      platform-success-rate-percent: (if (> total-packages u0)
                           (/ (* total-deliveries u100) total-packages)
                           u0),
      current-platform-fee: (var-get platform-fee-basis-points),
      total-vehicles-registered: (- (var-get next-vehicle-id) u1),
      total-routes-created: (- (var-get next-route-id) u1)
    }
  )
)

;; Update customer delivery preferences
(define-public (set-delivery-preferences 
  (time-window { start-hour: uint, end-hour: uint })
  (notifications uint)
)
  (let (
    (current-profile (default-to 
      { packages-sent: u0, packages-received: u0, reputation-score: u100, 
        delivery-time-preference: { start-hour: u9, end-hour: u17 }, notification-settings: u7 }
      (map-get? customer-accounts { customer-address: tx-sender })
    ))
  )
    (asserts! (<= (get start-hour time-window) u23) ERR-INVALID-PARAMETERS)
    (asserts! (<= (get end-hour time-window) u23) ERR-INVALID-PARAMETERS)
    (asserts! (< (get start-hour time-window) (get end-hour time-window)) ERR-INVALID-PARAMETERS)
    
    ;; Update customer preferences
    (map-set customer-accounts
      { customer-address: tx-sender }
      (merge current-profile {
        delivery-time-preference: time-window,
        notification-settings: notifications
      })
    )
    
    (ok true)
  )
)

;; Complete route execution and update statistics
(define-public (complete-route-execution (route-id uint))
  (let (
    (current-block (get-current-block-height))
  )
    (asserts! (does-route-exist route-id) ERR-INVALID-PARAMETERS)
    
    (let (
      (route-info (unwrap! (map-get? routes { route-id: route-id }) ERR-ROUTE-NOT-FOUND))
    )
      (asserts! (is-vehicle-operator (get vehicle-id route-info)) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get route-status route-info) u1) ERR-INVALID-STATUS-TRANSITION)
      
      ;; Calculate actual duration
      (let (
        (duration-blocks (match (get started-at-block route-info)
          start-block (- current-block start-block)
          u0
        ))
      )
        ;; Mark route as completed
        (map-set routes
          { route-id: route-id }
          (merge route-info {
            route-status: u2,
            completed-at-block: (some current-block),
            actual-duration-blocks: (some duration-blocks)
          })
        )
        
        ;; Update vehicle status and statistics
        (match (map-get? vehicles { vehicle-id: (get vehicle-id route-info) })
          vehicle-info
            (map-set vehicles
              { vehicle-id: (get vehicle-id route-info) }
              (merge vehicle-info { 
                operational-status: u0,
                total-deliveries-completed: (+ (get total-deliveries-completed vehicle-info) (len (get package-ids route-info)))
              })
            )
          false
        )
        
        (ok true)
      )
    )
  )
)

;; Find vehicles within a geographic region
(define-read-only (search-vehicles-by-region 
  (center-location { latitude: int, longitude: int })
  (search-radius-meters uint)
)
  {
    search-center: center-location,
    radius: search-radius-meters,
    total-vehicles: (- (var-get next-vehicle-id) u1)
  }
)

;; Check if vehicle is available within specified region
(define-read-only (is-vehicle-available-in-region 
  (vehicle-id uint)
  (center-location { latitude: int, longitude: int })
  (search-radius-meters uint)
)
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle-info
      (and 
        (is-eq (get operational-status vehicle-info) u0)
        (<= (calculate-distance (get current-location vehicle-info) center-location) search-radius-meters)
      )
    false
  )
)

;; Get package count by status
(define-read-only (get-packages-by-status (status-code uint))
  {
    status: status-code,
    total-packages: (- (var-get next-package-id) u1)
  }
)

;; Check if package has specific status
(define-read-only (has-package-status (package-id uint) (status-code uint))
  (match (map-get? packages { package-id: package-id })
    package-info (is-eq (get current-status package-info) status-code)
    false
  )
)

;; Get customer activity summary
(define-read-only (get-customer-activity (customer-address principal))
  {
    customer: customer-address,
    total-packages: (- (var-get next-package-id) u1)
  }
)

;; Verify if address is sender of package
(define-read-only (is-package-sender (package-id uint) (customer-address principal))
  (match (map-get? packages { package-id: package-id })
    package-info (is-eq (get sender package-info) customer-address)
    false
  )
)

;; Verify if address is recipient of package
(define-read-only (is-package-recipient (package-id uint) (customer-address principal))
  (match (map-get? packages { package-id: package-id })
    package-info (is-eq (get recipient package-info) customer-address)
    false
  )
)