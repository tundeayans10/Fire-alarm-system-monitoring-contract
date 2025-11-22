;; title: fire-alarm-monitoring-coordinator
;; version: 1.0.0
;; summary: Coordinate monitoring services, verify signal transmission, test communications, maintain contracts, and ensure emergency notification
;; description: A life safety platform that coordinates fire alarm monitoring services by tracking systems,
;;              verifying signal transmission heartbeats, testing communication channels, managing subscription
;;              contracts, and ensuring emergency response notifications are properly coordinated.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-subscription-expired (err u105))
(define-constant err-transmission-failed (err u106))

;; System status constants
(define-constant status-active u1)
(define-constant status-inactive u2)
(define-constant status-suspended u3)
(define-constant status-testing u4)

;; Signal type constants
(define-constant signal-heartbeat u1)
(define-constant signal-alarm u2)
(define-constant signal-trouble u3)
(define-constant signal-supervisory u4)
(define-constant signal-test u5)

;; Data Variables
(define-data-var system-counter uint u0)
(define-data-var subscription-counter uint u0)
(define-data-var signal-counter uint u0)
(define-data-var test-counter uint u0)

;; Data Maps

;; Map: Monitored Fire Alarm Systems
(define-map fire-alarm-systems
  { system-id: uint }
  {
    owner: principal,
    location: (string-ascii 256),
    installed-at: uint,
    last-heartbeat: uint,
    status: uint,
    emergency-contact: (string-ascii 100),
    emergency-phone: (string-ascii 20)
  }
)

;; Map: Monitoring Subscriptions
(define-map monitoring-subscriptions
  { subscription-id: uint }
  {
    system-id: uint,
    subscriber: principal,
    start-block: uint,
    end-block: uint,
    is-active: bool,
    monthly-fee: uint
  }
)

;; Map: Signal Transmissions
(define-map signal-transmissions
  { signal-id: uint }
  {
    system-id: uint,
    signal-type: uint,
    transmitted-at: uint,
    received-at: uint,
    verified: bool,
    response-time: uint
  }
)

;; Map: Communication Tests
(define-map communication-tests
  { test-id: uint }
  {
    system-id: uint,
    scheduled-at: uint,
    completed-at: uint,
    result: bool,
    notes: (string-ascii 256)
  }
)

;; Map: Emergency Notifications
(define-map emergency-notifications
  { system-id: uint, notification-index: uint }
  {
    triggered-at: uint,
    notified-parties: (list 5 principal),
    escalation-level: uint,
    resolved: bool
  }
)

;; Map: System owner lookup
(define-map system-owner-index
  { owner: principal, index: uint }
  { system-id: uint }
)

;; Public Functions

;; Register a new fire alarm system for monitoring
(define-public (register-fire-alarm-system (location (string-ascii 256)) (emergency-contact (string-ascii 100)) (emergency-phone (string-ascii 20)))
  (let
    (
      (new-system-id (+ (var-get system-counter) u1))
      (current-block block-height)
    )
    (asserts! (> (len location) u0) err-invalid-input)
    (asserts! (> (len emergency-contact) u0) err-invalid-input)
    (asserts! (> (len emergency-phone) u0) err-invalid-input)
    
    (map-set fire-alarm-systems
      { system-id: new-system-id }
      {
        owner: tx-sender,
        location: location,
        installed-at: current-block,
        last-heartbeat: current-block,
        status: status-active,
        emergency-contact: emergency-contact,
        emergency-phone: emergency-phone
      }
    )
    (var-set system-counter new-system-id)
    (ok new-system-id)
  )
)

;; Create a monitoring subscription for a fire alarm system
(define-public (create-monitoring-subscription (system-id uint) (duration-blocks uint) (monthly-fee uint))
  (let
    (
      (system (unwrap! (map-get? fire-alarm-systems { system-id: system-id }) err-not-found))
      (new-subscription-id (+ (var-get subscription-counter) u1))
      (current-block block-height)
      (end-block (+ current-block duration-blocks))
    )
    (asserts! (is-eq (get owner system) tx-sender) err-unauthorized)
    (asserts! (> duration-blocks u0) err-invalid-input)
    
    (map-set monitoring-subscriptions
      { subscription-id: new-subscription-id }
      {
        system-id: system-id,
        subscriber: tx-sender,
        start-block: current-block,
        end-block: end-block,
        is-active: true,
        monthly-fee: monthly-fee
      }
    )
    (var-set subscription-counter new-subscription-id)
    (ok new-subscription-id)
  )
)

;; Record a signal transmission (heartbeat, alarm, trouble, supervisory, or test)
(define-public (record-signal-transmission (system-id uint) (signal-type uint))
  (let
    (
      (system (unwrap! (map-get? fire-alarm-systems { system-id: system-id }) err-not-found))
      (new-signal-id (+ (var-get signal-counter) u1))
      (transmitted-at block-height)
    )
    (asserts! (or (is-eq signal-type signal-heartbeat)
                  (is-eq signal-type signal-alarm)
                  (is-eq signal-type signal-trouble)
                  (is-eq signal-type signal-supervisory)
                  (is-eq signal-type signal-test)) err-invalid-input)
    
    ;; Record the transmission
    (map-set signal-transmissions
      { signal-id: new-signal-id }
      {
        system-id: system-id,
        signal-type: signal-type,
        transmitted-at: transmitted-at,
        received-at: transmitted-at,
        verified: false,
        response-time: u0
      }
    )
    
    ;; Update last heartbeat if this is a heartbeat signal
    (if (is-eq signal-type signal-heartbeat)
      (map-set fire-alarm-systems
        { system-id: system-id }
        (merge system { last-heartbeat: transmitted-at })
      )
      true
    )
    
    (var-set signal-counter new-signal-id)
    (ok new-signal-id)
  )
)

;; Verify a signal transmission and record response time
(define-public (verify-signal-transmission (signal-id uint) (response-time uint))
  (let
    (
      (signal (unwrap! (map-get? signal-transmissions { signal-id: signal-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set signal-transmissions
      { signal-id: signal-id }
      (merge signal {
        verified: true,
        response-time: response-time,
        received-at: block-height
      })
    )
    (ok true)
  )
)

;; Schedule and record a communication test
(define-public (schedule-communication-test (system-id uint) (scheduled-at uint))
  (let
    (
      (system (unwrap! (map-get? fire-alarm-systems { system-id: system-id }) err-not-found))
      (new-test-id (+ (var-get test-counter) u1))
    )
    (asserts! (is-eq (get owner system) tx-sender) err-unauthorized)
    (asserts! (>= scheduled-at block-height) err-invalid-input)
    
    (map-set communication-tests
      { test-id: new-test-id }
      {
        system-id: system-id,
        scheduled-at: scheduled-at,
        completed-at: u0,
        result: false,
        notes: ""
      }
    )
    (var-set test-counter new-test-id)
    (ok new-test-id)
  )
)

;; Complete a communication test and record results
(define-public (complete-communication-test (test-id uint) (result bool) (notes (string-ascii 256)))
  (let
    (
      (test (unwrap! (map-get? communication-tests { test-id: test-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get completed-at test) u0) err-already-exists)
    
    (map-set communication-tests
      { test-id: test-id }
      (merge test {
        completed-at: block-height,
        result: result,
        notes: notes
      })
    )
    (ok true)
  )
)

;; Trigger an emergency notification
(define-public (trigger-emergency-notification (system-id uint) (notified-parties (list 5 principal)) (escalation-level uint))
  (let
    (
      (system (unwrap! (map-get? fire-alarm-systems { system-id: system-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set emergency-notifications
      { system-id: system-id, notification-index: u0 }
      {
        triggered-at: block-height,
        notified-parties: notified-parties,
        escalation-level: escalation-level,
        resolved: false
      }
    )
    (ok true)
  )
)

;; Resolve an emergency notification
(define-public (resolve-emergency-notification (system-id uint) (notification-index uint))
  (let
    (
      (notification (unwrap! (map-get? emergency-notifications { system-id: system-id, notification-index: notification-index }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set emergency-notifications
      { system-id: system-id, notification-index: notification-index }
      (merge notification { resolved: true })
    )
    (ok true)
  )
)

;; Update system status
(define-public (update-system-status (system-id uint) (new-status uint))
  (let
    (
      (system (unwrap! (map-get? fire-alarm-systems { system-id: system-id }) err-not-found))
    )
    (asserts! (is-eq (get owner system) tx-sender) err-unauthorized)
    (asserts! (or (is-eq new-status status-active)
                  (is-eq new-status status-inactive)
                  (is-eq new-status status-suspended)
                  (is-eq new-status status-testing)) err-invalid-input)
    
    (map-set fire-alarm-systems
      { system-id: system-id }
      (merge system { status: new-status })
    )
    (ok true)
  )
)

;; Deactivate a monitoring subscription
(define-public (deactivate-subscription (subscription-id uint))
  (let
    (
      (subscription (unwrap! (map-get? monitoring-subscriptions { subscription-id: subscription-id }) err-not-found))
    )
    (asserts! (is-eq (get subscriber subscription) tx-sender) err-unauthorized)
    
    (map-set monitoring-subscriptions
      { subscription-id: subscription-id }
      (merge subscription { is-active: false })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get fire alarm system details
(define-read-only (get-fire-alarm-system (system-id uint))
  (map-get? fire-alarm-systems { system-id: system-id })
)

;; Get monitoring subscription details
(define-read-only (get-monitoring-subscription (subscription-id uint))
  (map-get? monitoring-subscriptions { subscription-id: subscription-id })
)

;; Get signal transmission details
(define-read-only (get-signal-transmission (signal-id uint))
  (map-get? signal-transmissions { signal-id: signal-id })
)

;; Get communication test details
(define-read-only (get-communication-test (test-id uint))
  (map-get? communication-tests { test-id: test-id })
)

;; Get emergency notification details
(define-read-only (get-emergency-notification (system-id uint) (notification-index uint))
  (map-get? emergency-notifications { system-id: system-id, notification-index: notification-index })
)

;; Check if a subscription is currently active and valid
(define-read-only (is-subscription-valid (subscription-id uint))
  (match (map-get? monitoring-subscriptions { subscription-id: subscription-id })
    subscription
      (and (get is-active subscription)
           (>= (get end-block subscription) block-height))
    false
  )
)

;; Check if a system needs a heartbeat (no signal in last 1000 blocks)
(define-read-only (needs-heartbeat (system-id uint))
  (match (map-get? fire-alarm-systems { system-id: system-id })
    system
      (> (- block-height (get last-heartbeat system)) u1000)
    false
  )
)

;; Get system counter
(define-read-only (get-system-counter)
  (ok (var-get system-counter))
)

;; Get subscription counter
(define-read-only (get-subscription-counter)
  (ok (var-get subscription-counter))
)

;; Get signal counter
(define-read-only (get-signal-counter)
  (ok (var-get signal-counter))
)

;; Get test counter
(define-read-only (get-test-counter)
  (ok (var-get test-counter))
)

