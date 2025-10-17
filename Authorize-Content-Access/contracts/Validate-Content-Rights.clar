;; Digital Rights Management Platform Smart Contract
;; A blockchain-based system for registering digital content, managing licensing agreements,
;; distributing royalties to creators, and resolving content disputes with transparent governance

;; Error constants for access control and validation
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u102))
(define-constant ERR-ALREADY-EXISTS (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-INVALID-LICENSE-TYPE (err u106))
(define-constant ERR-CONTENT-NOT-ACTIVE (err u107))
(define-constant ERR-LICENSE-EXPIRED (err u108))
(define-constant ERR-INVALID-DISPUTE-STATUS (err u109))
(define-constant ERR-INVALID-PERCENTAGE (err u110))
(define-constant ERR-INVALID-DURATION (err u111))
(define-constant ERR-TRANSFER-FAILED (err u112))
(define-constant ERR-INVALID-INPUT (err u113))

;; Contract owner for administrative operations
(define-constant contract-owner tx-sender)

;; Auto-incrementing identifiers for content, licenses, and disputes
(define-data-var next-content-identifier uint u1)
(define-data-var next-license-identifier uint u1)
(define-data-var next-dispute-identifier uint u1)

;; Platform configuration settings
(define-data-var platform-fee-basis-points uint u250)
(define-data-var minimum-license-blocks uint u86400)
(define-data-var maximum-license-blocks uint u52560)

;; Registry of all digital content items with metadata and revenue tracking
(define-map digital-content-registry
  { content-identifier: uint }
  {
    content-creator: principal,
    content-title: (string-ascii 256),
    content-description: (string-utf8 1024),
    cryptographic-hash: (string-ascii 64),
    base-license-price: uint,
    creator-royalty-basis-points: uint,
    content-is-active: bool,
    registration-block-height: uint,
    issued-licenses-count: uint,
    cumulative-revenue: uint
  }
)

;; Active and historical license agreements for content access
(define-map issued-content-licenses
  { license-identifier: uint }
  {
    licensed-content-id: uint,
    license-holder: principal,
    agreement-type: (string-ascii 32),
    license-start-block: uint,
    license-end-block: uint,
    payment-amount: uint,
    license-is-active: bool
  }
)

;; User account information including verification status and earnings
(define-map registered-user-profiles
  { account-address: principal }
  {
    user-display-name: (string-utf8 64),
    email-verification-hash: (string-ascii 64),
    account-is-verified: bool,
    published-content-count: uint,
    accumulated-earnings: uint,
    user-reputation-score: uint
  }
)

;; Dispute resolution system for copyright and usage conflicts
(define-map content-dispute-records
  { dispute-identifier: uint }
  {
    disputed-content-id: uint,
    dispute-complainant: principal,
    dispute-respondent: principal,
    dispute-category: (string-ascii 32),
    dispute-description: (string-utf8 512),
    dispute-current-status: (string-ascii 16),
    dispute-filed-block: uint,
    dispute-resolved-block: (optional uint),
    dispute-resolver: (optional principal)
  }
)

;; Revenue sharing configuration for collaborative content
(define-map content-revenue-splits
  { content-identifier: uint, split-recipient: principal }
  { split-percentage-basis-points: uint }
)

;; Platform moderators authorized to resolve disputes
(define-map authorized-platform-moderators
  { moderator-address: principal }
  { moderator-is-active: bool, moderator-added-block: uint }
)

;; Quick lookup for user's active licenses on specific content
(define-map user-active-content-licenses
  { license-owner: principal, licensed-content: uint }
  { active-license-id: uint, license-expiry-block: uint }
)

;; Validates that a principal address is not the null/burn address
(define-private (is-valid-principal-address (address principal))
  (not (is-eq address 'ST000000000000000000002AMW42H)))

;; Validates recipient is valid and not sending to self
(define-private (is-valid-transfer-recipient (recipient principal))
  (and (not (is-eq recipient 'ST000000000000000000002AMW42H))
       (not (is-eq recipient tx-sender))))

;; Validates moderator address is valid and not the contract owner
(define-private (is-valid-moderator-address (moderator principal))
  (and (not (is-eq moderator 'ST000000000000000000002AMW42H))
       (not (is-eq moderator contract-owner))))

;; Validates email hash length requirements
(define-private (is-valid-email-hash-format (email-hash (string-ascii 64)))
  (and (> (len email-hash) u0) (<= (len email-hash) u64)))

;; Validates description text length
(define-private (is-valid-description-text (description (string-utf8 1024)))
  (and (> (len description) u0) (<= (len description) u1024)))

;; Validates content identifier is within valid range
(define-private (is-valid-content-identifier (content-id uint))
  (and (> content-id u0) (< content-id (var-get next-content-identifier))))

;; Validates license identifier is within valid range
(define-private (is-valid-license-identifier (license-id uint))
  (and (> license-id u0) (< license-id (var-get next-license-identifier))))

;; Validates dispute identifier is within valid range
(define-private (is-valid-dispute-identifier (dispute-id uint))
  (and (> dispute-id u0) (< dispute-id (var-get next-dispute-identifier))))

;; Validates license type matches allowed categories
(define-private (is-valid-license-category (license-type (string-ascii 32)))
  (or (is-eq license-type "commercial") 
      (is-eq license-type "personal") 
      (is-eq license-type "educational")))

;; Validates dispute type matches allowed categories
(define-private (is-valid-dispute-category (dispute-type (string-ascii 32)))
  (or (is-eq dispute-type "copyright") 
      (is-eq dispute-type "plagiarism") 
      (is-eq dispute-type "misuse")))

;; Validates dispute resolution status
(define-private (is-valid-resolution-status (resolution (string-ascii 16)))
  (or (is-eq resolution "resolved") 
      (is-eq resolution "dismissed")))

;; Checks if a principal has active moderator privileges
(define-private (has-active-moderator-privileges (moderator principal))
  (match (map-get? authorized-platform-moderators { moderator-address: moderator })
    moderator-record (get moderator-is-active moderator-record)
    false))

;; Distributes payment between platform and content creator
(define-private (execute-royalty-distribution (content-id uint) (total-payment uint))
  (match (retrieve-content-details content-id)
    content-record
    (let ((creator-address (get content-creator content-record))
          (platform-fee-amount (/ (* total-payment (var-get platform-fee-basis-points)) u10000))
          (creator-payment-amount (- total-payment platform-fee-amount)))
      (asserts! (>= total-payment platform-fee-amount) ERR-INVALID-AMOUNT)
      (try! (stx-transfer? platform-fee-amount tx-sender contract-owner))
      (try! (stx-transfer? creator-payment-amount tx-sender creator-address))
      (ok true))
    ERR-NOT-FOUND))

;; Updates user profile with new earnings
(define-private (increment-user-total-earnings (user-address principal) (earnings-amount uint))
  (match (retrieve-user-profile-data user-address)
    existing-profile
    (map-set registered-user-profiles
      { account-address: user-address }
      (merge existing-profile { accumulated-earnings: (+ (get accumulated-earnings existing-profile) earnings-amount) }))
    (map-set registered-user-profiles
      { account-address: user-address }
      {
        user-display-name: u"Default User",
        email-verification-hash: "default-hash",
        account-is-verified: false,
        published-content-count: u0,
        accumulated-earnings: earnings-amount,
        user-reputation-score: u100
      })))

;; Retrieves complete content information by identifier
(define-read-only (retrieve-content-details (content-id uint))
  (map-get? digital-content-registry { content-identifier: content-id }))

;; Retrieves license agreement details by identifier
(define-read-only (retrieve-license-agreement-details (license-id uint))
  (map-get? issued-content-licenses { license-identifier: license-id }))

;; Retrieves user profile information by address
(define-read-only (retrieve-user-profile-data (user-address principal))
  (map-get? registered-user-profiles { account-address: user-address }))

;; Retrieves dispute record details by identifier
(define-read-only (retrieve-dispute-record-details (dispute-id uint))
  (map-get? content-dispute-records { dispute-identifier: dispute-id }))

;; Retrieves royalty split configuration for content and recipient
(define-read-only (retrieve-royalty-split-configuration (content-id uint) (recipient principal))
  (map-get? content-revenue-splits { content-identifier: content-id, split-recipient: recipient }))

;; Checks if user has valid active license for content
(define-read-only (check-user-has-active-content-license (content-id uint) (user-address principal))
  (let ((current-block-height block-height))
    (match (map-get? user-active-content-licenses { license-owner: user-address, licensed-content: content-id })
      user-license-record
      (let ((license-id (get active-license-id user-license-record)))
        (match (retrieve-license-agreement-details license-id)
          license-agreement
          (and 
            (get license-is-active license-agreement)
            (<= (get license-start-block license-agreement) current-block-height)
            (>= (get license-end-block license-agreement) current-block-height))
          false))
      false)))

;; Returns current platform fee percentage in basis points
(define-read-only (get-current-platform-fee-percentage)
  (var-get platform-fee-basis-points))

;; Calculates license fee based on content and license type
(define-read-only (calculate-total-license-fee (content-id uint) (license-category (string-ascii 32)))
  (match (retrieve-content-details content-id)
    content-record
    (let ((base-price (get base-license-price content-record)))
      (if (is-eq license-category "commercial")
        (ok (* base-price u2))
        (if (is-eq license-category "educational") 
          (ok (/ base-price u2))
          (if (is-eq license-category "personal")
            (ok base-price)
            ERR-INVALID-LICENSE-TYPE))))
    ERR-NOT-FOUND))

;; Returns the contract owner address
(define-read-only (get-contract-owner-address)
  contract-owner)

;; Creates a new user profile with display name and email hash
(define-public (register-new-user-profile (display-name (string-utf8 64)) (email-hash (string-ascii 64)))
  (let ((registering-user tx-sender))
    (asserts! (is-none (retrieve-user-profile-data registering-user)) ERR-ALREADY-EXISTS)
    (asserts! (> (len display-name) u0) ERR-INVALID-INPUT)
    (asserts! (is-valid-email-hash-format email-hash) ERR-INVALID-INPUT)
    (map-set registered-user-profiles
      { account-address: registering-user }
      {
        user-display-name: display-name,
        email-verification-hash: email-hash,
        account-is-verified: false,
        published-content-count: u0,
        accumulated-earnings: u0,
        user-reputation-score: u100
      })
    (ok true)))

;; Updates existing user profile information
(define-public (modify-user-profile-information (display-name (string-utf8 64)) (email-hash (string-ascii 64)))
  (let ((updating-user tx-sender))
    (match (retrieve-user-profile-data updating-user)
      existing-profile 
      (begin
        (asserts! (> (len display-name) u0) ERR-INVALID-INPUT)
        (asserts! (is-valid-email-hash-format email-hash) ERR-INVALID-INPUT)
        (map-set registered-user-profiles
          { account-address: updating-user }
          (merge existing-profile { user-display-name: display-name, email-verification-hash: email-hash }))
        (ok true))
      ERR-NOT-FOUND)))

;; Registers new digital content with licensing parameters
(define-public (publish-digital-content 
    (title (string-ascii 256)) 
    (description (string-utf8 1024)) 
    (content-hash (string-ascii 64))
    (license-price uint)
    (royalty-percentage uint))
  (let ((new-content-id (var-get next-content-identifier))
        (publishing-creator tx-sender)
        (current-block-height block-height))
    (asserts! (<= royalty-percentage u10000) ERR-INVALID-PERCENTAGE)
    (asserts! (> license-price u0) ERR-INVALID-AMOUNT)
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    (asserts! (> (len content-hash) u0) ERR-INVALID-INPUT)
    (asserts! (is-valid-description-text description) ERR-INVALID-INPUT)
    (map-set digital-content-registry
      { content-identifier: new-content-id }
      {
        content-creator: publishing-creator,
        content-title: title,
        content-description: description,
        cryptographic-hash: content-hash,
        base-license-price: license-price,
        creator-royalty-basis-points: royalty-percentage,
        content-is-active: true,
        registration-block-height: current-block-height,
        issued-licenses-count: u0,
        cumulative-revenue: u0
      })
    (match (retrieve-user-profile-data publishing-creator)
      existing-profile 
      (map-set registered-user-profiles
        { account-address: publishing-creator }
        (merge existing-profile { published-content-count: (+ (get published-content-count existing-profile) u1) }))
      (map-set registered-user-profiles
        { account-address: publishing-creator }
        {
          user-display-name: u"Default User",
          email-verification-hash: "default-hash",
          account-is-verified: false,
          published-content-count: u1,
          accumulated-earnings: u0,
          user-reputation-score: u100
        }))
    (var-set next-content-identifier (+ new-content-id u1))
    (ok new-content-id)))

;; Activates or deactivates content for licensing
(define-public (toggle-content-availability-status (content-id uint) (new-active-status bool))
  (begin
    (asserts! (is-valid-content-identifier content-id) ERR-INVALID-INPUT)
    (match (retrieve-content-details content-id)
      content-record
      (begin
        (asserts! (is-eq (get content-creator content-record) tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (map-set digital-content-registry
          { content-identifier: content-id }
          (merge content-record { content-is-active: new-active-status }))
        (ok true))
      ERR-NOT-FOUND)))

;; Updates the base license price for content
(define-public (modify-content-license-price (content-id uint) (updated-price uint))
  (begin
    (asserts! (is-valid-content-identifier content-id) ERR-INVALID-INPUT)
    (asserts! (> updated-price u0) ERR-INVALID-AMOUNT)
    (match (retrieve-content-details content-id)
      content-record
      (begin
        (asserts! (is-eq (get content-creator content-record) tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (map-set digital-content-registry
          { content-identifier: content-id }
          (merge content-record { base-license-price: updated-price }))
        (ok true))
      ERR-NOT-FOUND)))

;; Purchases a license for content with specified duration and type
(define-public (acquire-content-license 
    (content-id uint) 
    (license-category (string-ascii 32))
    (license-duration-blocks uint))
  (let ((content-record (unwrap! (retrieve-content-details content-id) ERR-NOT-FOUND))
        (new-license-id (var-get next-license-identifier))
        (current-block-height block-height)
        (calculated-license-fee (unwrap! (calculate-total-license-fee content-id license-category) ERR-INVALID-LICENSE-TYPE)))
    (asserts! (is-valid-content-identifier content-id) ERR-INVALID-INPUT)
    (asserts! (get content-is-active content-record) ERR-CONTENT-NOT-ACTIVE)
    (asserts! (>= license-duration-blocks (var-get minimum-license-blocks)) ERR-INVALID-DURATION)
    (asserts! (<= license-duration-blocks (var-get maximum-license-blocks)) ERR-INVALID-DURATION)
    (asserts! (is-valid-license-category license-category) ERR-INVALID-LICENSE-TYPE)
    (asserts! (not (is-eq (get content-creator content-record) tx-sender)) ERR-UNAUTHORIZED-ACCESS)
    (map-set issued-content-licenses
      { license-identifier: new-license-id }
      {
        licensed-content-id: content-id,
        license-holder: tx-sender,
        agreement-type: license-category,
        license-start-block: current-block-height,
        license-end-block: (+ current-block-height license-duration-blocks),
        payment-amount: calculated-license-fee,
        license-is-active: true
      })
    (map-set user-active-content-licenses
      { license-owner: tx-sender, licensed-content: content-id }
      { active-license-id: new-license-id, license-expiry-block: (+ current-block-height license-duration-blocks) })
    (map-set digital-content-registry
      { content-identifier: content-id }
      (merge content-record {
        issued-licenses-count: (+ (get issued-licenses-count content-record) u1),
        cumulative-revenue: (+ (get cumulative-revenue content-record) calculated-license-fee)
      }))
    (try! (execute-royalty-distribution content-id calculated-license-fee))
    (increment-user-total-earnings (get content-creator content-record) calculated-license-fee)
    (var-set next-license-identifier (+ new-license-id u1))
    (ok new-license-id)))

;; Revokes an active license by creator or licensee
(define-public (terminate-content-license (license-id uint))
  (begin
    (asserts! (is-valid-license-identifier license-id) ERR-INVALID-INPUT)
    (match (retrieve-license-agreement-details license-id)
      license-agreement
      (let ((content-record (unwrap! (retrieve-content-details (get licensed-content-id license-agreement)) ERR-NOT-FOUND)))
        (asserts! (or (is-eq (get content-creator content-record) tx-sender) 
                      (is-eq (get license-holder license-agreement) tx-sender)) ERR-UNAUTHORIZED-ACCESS)
        (map-set issued-content-licenses
          { license-identifier: license-id }
          (merge license-agreement { license-is-active: false }))
        (ok true))
      ERR-NOT-FOUND)))

;; Files a new dispute against content or user
(define-public (submit-content-dispute 
    (content-id uint) 
    (respondent-address principal)
    (dispute-category (string-ascii 32))
    (dispute-details (string-utf8 512)))
  (let ((new-dispute-id (var-get next-dispute-identifier))
        (current-block-height block-height))
    (asserts! (is-valid-content-identifier content-id) ERR-INVALID-INPUT)
    (asserts! (is-some (retrieve-content-details content-id)) ERR-NOT-FOUND)
    (asserts! (is-valid-dispute-category dispute-category) ERR-INVALID-DISPUTE-STATUS)
    (asserts! (is-valid-description-text dispute-details) ERR-INVALID-INPUT)
    (asserts! (not (is-eq tx-sender respondent-address)) ERR-INVALID-INPUT)
    (map-set content-dispute-records
      { dispute-identifier: new-dispute-id }
      {
        disputed-content-id: content-id,
        dispute-complainant: tx-sender,
        dispute-respondent: respondent-address,
        dispute-category: dispute-category,
        dispute-description: dispute-details,
        dispute-current-status: "open",
        dispute-filed-block: current-block-height,
        dispute-resolved-block: none,
        dispute-resolver: none
      })
    (var-set next-dispute-identifier (+ new-dispute-id u1))
    (ok new-dispute-id)))

;; Resolves an open dispute with final decision
(define-public (finalize-dispute-resolution (dispute-id uint) (resolution-decision (string-ascii 16)))
  (begin
    (asserts! (is-valid-dispute-identifier dispute-id) ERR-INVALID-INPUT)
    (match (retrieve-dispute-record-details dispute-id)
      dispute-record
      (let ((current-block-height block-height))
        (asserts! (or (is-eq tx-sender contract-owner) (has-active-moderator-privileges tx-sender)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get dispute-current-status dispute-record) "open") ERR-INVALID-DISPUTE-STATUS)
        (asserts! (is-valid-resolution-status resolution-decision) ERR-INVALID-DISPUTE-STATUS)
        (map-set content-dispute-records
          { dispute-identifier: dispute-id }
          (merge dispute-record {
            dispute-current-status: resolution-decision,
            dispute-resolved-block: (some current-block-height),
            dispute-resolver: (some tx-sender)
          }))
        (ok true))
      ERR-NOT-FOUND)))

;; Adds revenue sharing recipient for content
(define-public (configure-royalty-recipient (content-id uint) (recipient-address principal) (split-percentage uint))
  (begin
    (asserts! (is-valid-content-identifier content-id) ERR-INVALID-INPUT)
    (asserts! (is-valid-transfer-recipient recipient-address) ERR-INVALID-INPUT)
    (match (retrieve-content-details content-id)
      content-record
      (begin
        (asserts! (is-eq (get content-creator content-record) tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (<= split-percentage u10000) ERR-INVALID-PERCENTAGE)
        (asserts! (> split-percentage u0) ERR-INVALID-PERCENTAGE)
        (map-set content-revenue-splits
          { content-identifier: content-id, split-recipient: recipient-address }
          { split-percentage-basis-points: split-percentage })
        (ok true))
      ERR-NOT-FOUND)))

;; Removes revenue sharing configuration for recipient
(define-public (remove-royalty-recipient (content-id uint) (recipient-address principal))
  (begin
    (asserts! (is-valid-content-identifier content-id) ERR-INVALID-INPUT)
    (asserts! (is-valid-principal-address recipient-address) ERR-INVALID-INPUT)
    (match (retrieve-content-details content-id)
      content-record
      (begin
        (asserts! (is-eq (get content-creator content-record) tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (map-delete content-revenue-splits { content-identifier: content-id, split-recipient: recipient-address })
        (ok true))
      ERR-NOT-FOUND)))

;; Grants moderator privileges to address
(define-public (grant-moderator-privileges (moderator-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-OWNER-ONLY)
    (asserts! (not (is-eq moderator-address contract-owner)) ERR-INVALID-INPUT)
    (map-set authorized-platform-moderators
      { moderator-address: moderator-address }
      { moderator-is-active: true, moderator-added-block: block-height })
    (ok true)))

;; Revokes moderator privileges from address
(define-public (revoke-moderator-privileges (moderator-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-OWNER-ONLY)
    (asserts! (is-valid-principal-address moderator-address) ERR-INVALID-INPUT)
    (match (map-get? authorized-platform-moderators { moderator-address: moderator-address })
      moderator-record
      (begin
        (map-set authorized-platform-moderators
          { moderator-address: moderator-address }
          (merge moderator-record { moderator-is-active: false }))
        (ok true))
      ERR-NOT-FOUND)))

;; Updates platform fee percentage charged on transactions
(define-public (adjust-platform-fee-percentage (new-fee-basis-points uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-OWNER-ONLY)
    (asserts! (<= new-fee-basis-points u1000) ERR-INVALID-PERCENTAGE)
    (var-set platform-fee-basis-points new-fee-basis-points)
    (ok true)))

;; Marks user account as verified
(define-public (certify-user-account (user-address principal))
  (begin
    (asserts! (or (is-eq tx-sender contract-owner) (has-active-moderator-privileges tx-sender)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal-address user-address) ERR-INVALID-INPUT)
    (match (retrieve-user-profile-data user-address)
      user-profile
      (begin
        (map-set registered-user-profiles
          { account-address: user-address }
          (merge user-profile { account-is-verified: true }))
        (ok true))
      ERR-NOT-FOUND)))

;; Updates minimum and maximum license duration limits
(define-public (configure-license-duration-constraints (min-blocks uint) (max-blocks uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-OWNER-ONLY)
    (asserts! (< min-blocks max-blocks) ERR-INVALID-DURATION)
    (asserts! (> min-blocks u0) ERR-INVALID-DURATION)
    (var-set minimum-license-blocks min-blocks)
    (var-set maximum-license-blocks max-blocks)
    (ok true)))