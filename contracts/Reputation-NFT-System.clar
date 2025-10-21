(define-non-fungible-token reputation-nft uint)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-rating (err u104))
(define-constant err-job-not-completed (err u105))
(define-constant err-already-rated (err u106))
(define-constant err-invalid-freelancer (err u107))
(define-constant err-badge-expired (err u108))
(define-constant err-insufficient-rating (err u109))
(define-constant err-badge-exists (err u110))
(define-constant err-dispute-not-found (err u111))
(define-constant err-dispute-already-resolved (err u112))
(define-constant err-dispute-timeout (err u113))
(define-constant err-invalid-dispute-reason (err u114))
(define-constant err-dispute-already-exists (err u115))
(define-constant err-portfolio-not-found (err u116))
(define-constant err-portfolio-already-exists (err u117))
(define-constant err-portfolio-unauthorized (err u118))
(define-constant err-invalid-portfolio-data (err u119))
(define-constant err-portfolio-already-endorsed (err u120))
(define-constant err-portfolio-job-mismatch (err u121))

(define-data-var next-nft-id uint u1)
(define-data-var next-job-id uint u1)
(define-data-var badge-validity-duration uint u144)
(define-data-var next-dispute-id uint u1)
(define-data-var dispute-resolution-timeout uint u144)
(define-data-var next-portfolio-id uint u1)

(define-map jobs
    uint
    {
        client: principal,
        freelancer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        skill-category: (string-ascii 50),
        payment-amount: uint,
        created-at: uint,
        completed-at: (optional uint),
        status: (string-ascii 20),
        client-confirmed: bool,
        freelancer-confirmed: bool,
    }
)

(define-map job-ratings
    uint
    {
        job-id: uint,
        rating: uint,
        feedback: (string-ascii 500),
        rated-by: principal,
        rated-at: uint,
    }
)

(define-map reputation-nfts
    uint
    {
        job-id: uint,
        freelancer: principal,
        skill-category: (string-ascii 50),
        rating: uint,
        payment-amount: uint,
        minted-at: uint,
        client: principal,
    }
)

(define-map freelancer-stats
    principal
    {
        total-jobs: uint,
        total-earnings: uint,
        average-rating: uint,
        rating-sum: uint,
        completed-jobs: uint,
    }
)

(define-map client-stats
    principal
    {
        total-jobs-posted: uint,
        total-spent: uint,
        jobs-completed: uint,
    }
)

(define-map skill-reputation
    principal
    {
        skill: (string-ascii 50),
        jobs-count: uint,
        rating-sum: uint,
        average-rating: uint,
    }
)

(define-map reputation-badges
    {
        freelancer: principal,
        skill: (string-ascii 50),
    }
    {
        badge-level: (string-ascii 20),
        minimum-rating: uint,
        jobs-required: uint,
        issued-at: uint,
        expires-at: uint,
        is-active: bool,
    }
)

(define-map disputes
    uint
    {
        job-id: uint,
        complainant: principal,
        respondent: principal,
        dispute-reason: (string-ascii 20),
        evidence: (string-ascii 500),
        created-at: uint,
        status: (string-ascii 20),
        resolution: (optional (string-ascii 500)),
        resolved-at: (optional uint),
        resolver: (optional principal),
        compensation-amount: uint,
    }
)

(define-map job-disputes
    uint
    uint
)

(define-map portfolio-entries
    uint
    {
        portfolio-id: uint,
        freelancer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        work-samples: (string-ascii 500),
        skill-category: (string-ascii 50),
        linked-job-id: (optional uint),
        created-at: uint,
        updated-at: uint,
        is-active: bool,
        verification-status: (string-ascii 20),
        endorsement-count: uint,
    }
)

(define-map portfolio-endorsements
    {
        portfolio-id: uint,
        endorser: principal,
    }
    {
        endorsed-at: uint,
        endorsement-note: (string-ascii 200),
        verified-work: bool,
    }
)

(define-map portfolio-statistics
    uint
    {
        view-count: uint,
        endorsement-count: uint,
        verification-count: uint,
        last-updated: uint,
    }
)

(define-map freelancer-portfolio-count
    principal
    uint
)

(define-read-only (get-last-token-id)
    (- (var-get next-nft-id) u1)
)

(define-read-only (get-token-uri (token-id uint))
    (ok (some "https://reputation-nft.com/metadata/"))
)

(define-read-only (get-owner (token-id uint))
    (ok (nft-get-owner? reputation-nft token-id))
)

(define-public (transfer
        (token-id uint)
        (sender principal)
        (recipient principal)
    )
    (begin
        (asserts! (is-eq tx-sender sender) err-unauthorized)
        (nft-transfer? reputation-nft token-id sender recipient)
    )
)

(define-public (create-job
        (freelancer principal)
        (title (string-ascii 100))
        (description (string-ascii 500))
        (skill-category (string-ascii 50))
        (payment-amount uint)
    )
    (let ((job-id (var-get next-job-id)))
        (asserts! (not (is-eq tx-sender freelancer)) err-invalid-freelancer)
        (map-set jobs job-id {
            client: tx-sender,
            freelancer: freelancer,
            title: title,
            description: description,
            skill-category: skill-category,
            payment-amount: payment-amount,
            created-at: stacks-block-height,
            completed-at: none,
            status: "active",
            client-confirmed: false,
            freelancer-confirmed: false,
        })
        (var-set next-job-id (+ job-id u1))
        (update-client-stats tx-sender u1 u0 u0)
        (ok job-id)
    )
)

(define-public (complete-job (job-id uint))
    (let ((job (unwrap! (map-get? jobs job-id) err-not-found)))
        (asserts! (is-eq tx-sender (get freelancer job)) err-unauthorized)
        (asserts! (is-eq (get status job) "active") err-job-not-completed)
        (map-set jobs job-id
            (merge job {
                status: "pending-confirmation",
                completed-at: (some stacks-block-height),
                freelancer-confirmed: true,
            })
        )
        (ok true)
    )
)

(define-public (confirm-completion (job-id uint))
    (let ((job (unwrap! (map-get? jobs job-id) err-not-found)))
        (asserts! (is-eq tx-sender (get client job)) err-unauthorized)
        (asserts! (is-eq (get status job) "pending-confirmation")
            err-job-not-completed
        )
        (asserts! (get freelancer-confirmed job) err-job-not-completed)
        (map-set jobs job-id
            (merge job {
                status: "completed",
                client-confirmed: true,
            })
        )
        (update-freelancer-stats (get freelancer job) u1 (get payment-amount job)
            u0 u0 u1
        )
        (update-client-stats (get client job) u0 (get payment-amount job) u1)
        (ok true)
    )
)

(define-public (rate-job
        (job-id uint)
        (rating uint)
        (feedback (string-ascii 500))
    )
    (let ((job (unwrap! (map-get? jobs job-id) err-not-found)))
        (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
        (asserts! (is-eq (get status job) "completed") err-job-not-completed)
        (asserts! (is-eq tx-sender (get client job)) err-unauthorized)
        (asserts! (is-none (map-get? job-ratings job-id)) err-already-rated)
        (map-set job-ratings job-id {
            job-id: job-id,
            rating: rating,
            feedback: feedback,
            rated-by: tx-sender,
            rated-at: stacks-block-height,
        })
        (update-freelancer-stats (get freelancer job) u0 u0 rating u1 u0)
        (update-skill-reputation (get freelancer job) (get skill-category job)
            rating
        )
        (ok true)
    )
)

(define-public (mint-reputation-nft (job-id uint))
    (let (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (rating-data (unwrap! (map-get? job-ratings job-id) err-not-found))
            (nft-id (var-get next-nft-id))
        )
        (asserts! (is-eq (get status job) "completed") err-job-not-completed)
        (asserts! (is-eq tx-sender (get freelancer job)) err-unauthorized)
        (try! (nft-mint? reputation-nft nft-id tx-sender))
        (map-set reputation-nfts nft-id {
            job-id: job-id,
            freelancer: (get freelancer job),
            skill-category: (get skill-category job),
            rating: (get rating rating-data),
            payment-amount: (get payment-amount job),
            minted-at: stacks-block-height,
            client: (get client job),
        })
        (var-set next-nft-id (+ nft-id u1))
        (ok nft-id)
    )
)

(define-public (create-dispute
        (job-id uint)
        (dispute-reason (string-ascii 20))
        (evidence (string-ascii 500))
    )
    (let (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (dispute-id (var-get next-dispute-id))
            (complainant tx-sender)
            (respondent (if (is-eq tx-sender (get client job))
                (get freelancer job)
                (get client job)
            ))
        )
        (asserts!
            (or
                (is-eq tx-sender (get client job))
                (is-eq tx-sender (get freelancer job))
            )
            err-unauthorized
        )
        (asserts!
            (or
                (is-eq dispute-reason "non-payment")
                (is-eq dispute-reason "poor-quality")
                (is-eq dispute-reason "scope-change")
                (is-eq dispute-reason "communication")
                (is-eq dispute-reason "other")
            )
            err-invalid-dispute-reason
        )
        (asserts! (is-none (map-get? job-disputes job-id))
            err-dispute-already-exists
        )
        (map-set disputes dispute-id {
            job-id: job-id,
            complainant: complainant,
            respondent: respondent,
            dispute-reason: dispute-reason,
            evidence: evidence,
            created-at: stacks-block-height,
            status: "open",
            resolution: none,
            resolved-at: none,
            resolver: none,
            compensation-amount: u0,
        })
        (map-set job-disputes job-id dispute-id)
        (var-set next-dispute-id (+ dispute-id u1))
        (ok dispute-id)
    )
)

(define-public (resolve-dispute
        (dispute-id uint)
        (resolution (string-ascii 500))
        (compensation-amount uint)
    )
    (let (
            (dispute (unwrap! (map-get? disputes dispute-id) err-dispute-not-found))
            (job (unwrap! (map-get? jobs (get job-id dispute)) err-not-found))
            (complainant-stats (get-freelancer-stats (get complainant dispute)))
            (respondent-stats (get-freelancer-stats (get respondent dispute)))
        )
        (asserts! (is-eq (get status dispute) "open")
            err-dispute-already-resolved
        )
        (asserts!
            (< (+ (get created-at dispute) (var-get dispute-resolution-timeout))
                stacks-block-height
            )
            err-dispute-timeout
        )
        (let (
                (complainant-score (match complainant-stats
                    some-stats (get average-rating some-stats)
                    u0
                ))
                (respondent-score (match respondent-stats
                    some-stats (get average-rating some-stats)
                    u0
                ))
                (auto-resolution (get-auto-resolution (get dispute-reason dispute)
                    complainant-score respondent-score
                    (get payment-amount job)
                ))
            )
            (map-set disputes dispute-id
                (merge dispute {
                    status: "resolved",
                    resolution: (some resolution),
                    resolved-at: (some stacks-block-height),
                    resolver: (some contract-owner),
                    compensation-amount: compensation-amount,
                })
            )
            (ok auto-resolution)
        )
    )
)

(define-private (get-auto-resolution
        (reason (string-ascii 20))
        (complainant-score uint)
        (respondent-score uint)
        (job-amount uint)
    )
    (if (is-eq reason "non-payment")
        (if (> complainant-score respondent-score)
            (/ job-amount u1)
            (/ job-amount u2)
        )
        (if (is-eq reason "poor-quality")
            (if (> respondent-score complainant-score)
                u0
                (/ job-amount u4)
            )
            (/ job-amount u10)
        )
    )
)

(define-private (update-freelancer-stats
        (freelancer principal)
        (jobs-inc uint)
        (earnings-inc uint)
        (rating uint)
        (rating-count uint)
        (completed-inc uint)
    )
    (let ((current-stats (default-to {
            total-jobs: u0,
            total-earnings: u0,
            average-rating: u0,
            rating-sum: u0,
            completed-jobs: u0,
        }
            (map-get? freelancer-stats freelancer)
        )))
        (let (
                (new-total-jobs (+ (get total-jobs current-stats) jobs-inc))
                (new-total-earnings (+ (get total-earnings current-stats) earnings-inc))
                (new-rating-sum (+ (get rating-sum current-stats) rating))
                (new-completed-jobs (+ (get completed-jobs current-stats) completed-inc))
                (total-ratings (if (> rating-count u0)
                    (+ rating-count
                        (if (> (get rating-sum current-stats) u0)
                            u1
                            u0
                        ))
                    u0
                ))
            )
            (map-set freelancer-stats freelancer {
                total-jobs: new-total-jobs,
                total-earnings: new-total-earnings,
                average-rating: (if (> total-ratings u0)
                    (/ new-rating-sum total-ratings)
                    u0
                ),
                rating-sum: new-rating-sum,
                completed-jobs: new-completed-jobs,
            })
        )
    )
)

(define-private (update-client-stats
        (client principal)
        (jobs-inc uint)
        (spent-inc uint)
        (completed-inc uint)
    )
    (let ((current-stats (default-to {
            total-jobs-posted: u0,
            total-spent: u0,
            jobs-completed: u0,
        }
            (map-get? client-stats client)
        )))
        (map-set client-stats client {
            total-jobs-posted: (+ (get total-jobs-posted current-stats) jobs-inc),
            total-spent: (+ (get total-spent current-stats) spent-inc),
            jobs-completed: (+ (get jobs-completed current-stats) completed-inc),
        })
    )
)

(define-private (update-skill-reputation
        (freelancer principal)
        (skill (string-ascii 50))
        (rating uint)
    )
    (let ((current-rep (default-to {
            skill: skill,
            jobs-count: u0,
            rating-sum: u0,
            average-rating: u0,
        }
            (map-get? skill-reputation freelancer)
        )))
        (let (
                (new-jobs-count (+ (get jobs-count current-rep) u1))
                (new-rating-sum (+ (get rating-sum current-rep) rating))
            )
            (map-set skill-reputation freelancer {
                skill: skill,
                jobs-count: new-jobs-count,
                rating-sum: new-rating-sum,
                average-rating: (/ new-rating-sum new-jobs-count),
            })
        )
    )
)

(define-read-only (get-job (job-id uint))
    (map-get? jobs job-id)
)

(define-read-only (get-job-rating (job-id uint))
    (map-get? job-ratings job-id)
)

(define-read-only (get-reputation-nft (nft-id uint))
    (map-get? reputation-nfts nft-id)
)

(define-read-only (get-freelancer-stats (freelancer principal))
    (map-get? freelancer-stats freelancer)
)

(define-read-only (get-client-stats (client principal))
    (map-get? client-stats client)
)

(define-read-only (get-skill-reputation (freelancer principal))
    (map-get? skill-reputation freelancer)
)

(define-read-only (get-freelancer-reputation-score (freelancer principal))
    (let ((stats (get-freelancer-stats freelancer)))
        (match stats
            some-stats (get average-rating some-stats)
            u0
        )
    )
)

(define-read-only (get-freelancer-nft-count (freelancer principal))
    (let ((stats (get-freelancer-stats freelancer)))
        (match stats
            some-stats (get completed-jobs some-stats)
            u0
        )
    )
)

(define-read-only (uint-to-ascii (value uint))
    "metadata"
)

(define-public (create-reputation-badge
        (skill (string-ascii 50))
        (minimum-rating uint)
        (jobs-required uint)
    )
    (let (
            (freelancer tx-sender)
            (skill-data (unwrap! (map-get? skill-reputation freelancer) err-not-found))
            (badge-key {
                freelancer: freelancer,
                skill: skill,
            })
            (current-badge (map-get? reputation-badges badge-key))
        )
        (asserts! (is-eq (get skill skill-data) skill) err-not-found)
        (asserts! (>= (get average-rating skill-data) minimum-rating)
            err-insufficient-rating
        )
        (asserts! (>= (get jobs-count skill-data) jobs-required)
            err-insufficient-rating
        )
        (asserts! (is-none current-badge) err-badge-exists)
        (let (
                (badge-level (get-badge-level (get average-rating skill-data)
                    (get jobs-count skill-data)
                ))
                (expires-at (+ stacks-block-height (var-get badge-validity-duration)))
            )
            (map-set reputation-badges badge-key {
                badge-level: badge-level,
                minimum-rating: minimum-rating,
                jobs-required: jobs-required,
                issued-at: stacks-block-height,
                expires-at: expires-at,
                is-active: true,
            })
            (ok badge-level)
        )
    )
)

(define-public (renew-reputation-badge (skill (string-ascii 50)))
    (let (
            (freelancer tx-sender)
            (skill-data (unwrap! (map-get? skill-reputation freelancer) err-not-found))
            (badge-key {
                freelancer: freelancer,
                skill: skill,
            })
            (current-badge (unwrap! (map-get? reputation-badges badge-key) err-not-found))
        )
        (asserts! (is-eq (get skill skill-data) skill) err-not-found)
        (asserts!
            (>= (get average-rating skill-data)
                (get minimum-rating current-badge)
            )
            err-insufficient-rating
        )
        (asserts!
            (>= (get jobs-count skill-data) (get jobs-required current-badge))
            err-insufficient-rating
        )
        (let (
                (new-badge-level (get-badge-level (get average-rating skill-data)
                    (get jobs-count skill-data)
                ))
                (new-expires-at (+ stacks-block-height (var-get badge-validity-duration)))
            )
            (map-set reputation-badges badge-key
                (merge current-badge {
                    badge-level: new-badge-level,
                    issued-at: stacks-block-height,
                    expires-at: new-expires-at,
                    is-active: true,
                })
            )
            (ok new-badge-level)
        )
    )
)

(define-read-only (is-badge-valid
        (freelancer principal)
        (skill (string-ascii 50))
    )
    (let (
            (badge-key {
                freelancer: freelancer,
                skill: skill,
            })
            (badge-data (map-get? reputation-badges badge-key))
        )
        (match badge-data
            some-badge (and
                (get is-active some-badge)
                (<= stacks-block-height (get expires-at some-badge))
            )
            false
        )
    )
)

(define-read-only (get-reputation-badge
        (freelancer principal)
        (skill (string-ascii 50))
    )
    (map-get? reputation-badges {
        freelancer: freelancer,
        skill: skill,
    })
)

(define-read-only (get-dispute (dispute-id uint))
    (map-get? disputes dispute-id)
)

(define-read-only (get-dispute-status (dispute-id uint))
    (let ((dispute-data (map-get? disputes dispute-id)))
        (match dispute-data
            some-dispute (get status some-dispute)
            "not-found"
        )
    )
)

(define-read-only (is-dispute-expired (dispute-id uint))
    (let ((dispute-data (map-get? disputes dispute-id)))
        (match dispute-data
            some-dispute (> stacks-block-height
                (+ (get created-at some-dispute)
                    (var-get dispute-resolution-timeout)
                ))
            true
        )
    )
)

(define-read-only (get-job-dispute (job-id uint))
    (let ((dispute-id (map-get? job-disputes job-id)))
        (match dispute-id
            some-id (map-get? disputes some-id)
            none
        )
    )
)

(define-private (get-badge-level
        (rating uint)
        (jobs-count uint)
    )
    (if (and (>= rating u45) (>= jobs-count u20))
        "expert"
        (if (and (>= rating u40) (>= jobs-count u10))
            "advanced"
            (if (and (>= rating u35) (>= jobs-count u5))
                "intermediate"
                "beginner"
            )
        )
    )
)

;; =================================
;; PORTFOLIO MANAGEMENT SYSTEM
;; =================================

(define-public (create-portfolio-entry
        (title (string-ascii 100))
        (description (string-ascii 500))
        (work-samples (string-ascii 500))
        (skill-category (string-ascii 50))
    )
    (let ((portfolio-id (var-get next-portfolio-id)))
        (asserts! (> (len title) u0) err-invalid-portfolio-data)
        (asserts! (> (len description) u0) err-invalid-portfolio-data)
        (asserts! (> (len skill-category) u0) err-invalid-portfolio-data)
        (map-set portfolio-entries portfolio-id {
            portfolio-id: portfolio-id,
            freelancer: tx-sender,
            title: title,
            description: description,
            work-samples: work-samples,
            skill-category: skill-category,
            linked-job-id: none,
            created-at: stacks-block-height,
            updated-at: stacks-block-height,
            is-active: true,
            verification-status: "unverified",
            endorsement-count: u0,
        })
        (map-set portfolio-statistics portfolio-id {
            view-count: u0,
            endorsement-count: u0,
            verification-count: u0,
            last-updated: stacks-block-height,
        })
        (let ((current-count (default-to u0 (map-get? freelancer-portfolio-count tx-sender))))
            (map-set freelancer-portfolio-count tx-sender (+ current-count u1))
        )
        (var-set next-portfolio-id (+ portfolio-id u1))
        (ok portfolio-id)
    )
)

(define-public (update-portfolio-entry
        (portfolio-id uint)
        (title (string-ascii 100))
        (description (string-ascii 500))
        (work-samples (string-ascii 500))
        (skill-category (string-ascii 50))
    )
    (let ((portfolio (unwrap! (map-get? portfolio-entries portfolio-id) err-portfolio-not-found)))
        (asserts! (is-eq tx-sender (get freelancer portfolio)) err-portfolio-unauthorized)
        (asserts! (get is-active portfolio) err-portfolio-not-found)
        (asserts! (> (len title) u0) err-invalid-portfolio-data)
        (asserts! (> (len description) u0) err-invalid-portfolio-data)
        (asserts! (> (len skill-category) u0) err-invalid-portfolio-data)
        (map-set portfolio-entries portfolio-id
            (merge portfolio {
                title: title,
                description: description,
                work-samples: work-samples,
                skill-category: skill-category,
                updated-at: stacks-block-height,
            })
        )
        (update-portfolio-stats portfolio-id u0 u0 u0)
        (ok true)
    )
)

(define-public (link-portfolio-to-job
        (portfolio-id uint)
        (job-id uint)
    )
    (let (
            (portfolio (unwrap! (map-get? portfolio-entries portfolio-id) err-portfolio-not-found))
            (job (unwrap! (map-get? jobs job-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get freelancer portfolio)) err-portfolio-unauthorized)
        (asserts! (is-eq tx-sender (get freelancer job)) err-portfolio-job-mismatch)
        (asserts! (is-eq (get status job) "completed") err-job-not-completed)
        (asserts! (get is-active portfolio) err-portfolio-not-found)
        (map-set portfolio-entries portfolio-id
            (merge portfolio {
                linked-job-id: (some job-id),
                verification-status: "job-linked",
                updated-at: stacks-block-height,
            })
        )
        (update-portfolio-stats portfolio-id u0 u0 u1)
        (ok true)
    )
)

(define-public (endorse-portfolio-item
        (portfolio-id uint)
        (endorsement-note (string-ascii 200))
        (verified-work bool)
    )
    (let (
            (portfolio (unwrap! (map-get? portfolio-entries portfolio-id) err-portfolio-not-found))
            (endorsement-key {
                portfolio-id: portfolio-id,
                endorser: tx-sender,
            })
            (existing-endorsement (map-get? portfolio-endorsements endorsement-key))
        )
        (asserts! (get is-active portfolio) err-portfolio-not-found)
        (asserts! (not (is-eq tx-sender (get freelancer portfolio))) err-portfolio-unauthorized)
        (asserts! (is-none existing-endorsement) err-portfolio-already-endorsed)
        (map-set portfolio-endorsements endorsement-key {
            endorsed-at: stacks-block-height,
            endorsement-note: endorsement-note,
            verified-work: verified-work,
        })
        (let ((current-count (get endorsement-count portfolio)))
            (map-set portfolio-entries portfolio-id
                (merge portfolio {
                    endorsement-count: (+ current-count u1),
                    updated-at: stacks-block-height,
                })
            )
        )
        (update-portfolio-stats portfolio-id u0 u1 (if verified-work u1 u0))
        (ok true)
    )
)

(define-public (delete-portfolio-entry (portfolio-id uint))
    (let ((portfolio (unwrap! (map-get? portfolio-entries portfolio-id) err-portfolio-not-found)))
        (asserts! (is-eq tx-sender (get freelancer portfolio)) err-portfolio-unauthorized)
        (asserts! (get is-active portfolio) err-portfolio-not-found)
        (map-set portfolio-entries portfolio-id
            (merge portfolio {
                is-active: false,
                updated-at: stacks-block-height,
            })
        )
        (let ((current-count (default-to u0 (map-get? freelancer-portfolio-count tx-sender))))
            (map-set freelancer-portfolio-count tx-sender 
                (if (> current-count u0) (- current-count u1) u0)
            )
        )
        (ok true)
    )
)

;; =================================
;; PORTFOLIO READ-ONLY FUNCTIONS
;; =================================

(define-read-only (get-portfolio-entry (portfolio-id uint))
    (map-get? portfolio-entries portfolio-id)
)

(define-read-only (get-portfolio-statistics (portfolio-id uint))
    (map-get? portfolio-statistics portfolio-id)
)

(define-read-only (get-portfolio-endorsement
        (portfolio-id uint)
        (endorser principal)
    )
    (map-get? portfolio-endorsements {
        portfolio-id: portfolio-id,
        endorser: endorser,
    })
)

(define-read-only (get-freelancer-portfolio-count (freelancer principal))
    (default-to u0 (map-get? freelancer-portfolio-count freelancer))
)

(define-read-only (is-portfolio-active (portfolio-id uint))
    (let ((portfolio (map-get? portfolio-entries portfolio-id)))
        (match portfolio
            some-portfolio (get is-active some-portfolio)
            false
        )
    )
)

(define-read-only (is-portfolio-verified (portfolio-id uint))
    (let ((portfolio (map-get? portfolio-entries portfolio-id)))
        (match portfolio
            some-portfolio (or 
                (is-eq (get verification-status some-portfolio) "job-linked")
                (is-eq (get verification-status some-portfolio) "client-verified")
            )
            false
        )
    )
)

(define-read-only (get-next-portfolio-id)
    (var-get next-portfolio-id)
)

;; =================================
;; PORTFOLIO HELPER FUNCTIONS
;; =================================

(define-private (update-portfolio-stats
        (portfolio-id uint)
        (view-increment uint)
        (endorsement-increment uint)
        (verification-increment uint)
    )
    (let ((current-stats (default-to {
            view-count: u0,
            endorsement-count: u0,
            verification-count: u0,
            last-updated: u0,
        }
            (map-get? portfolio-statistics portfolio-id)
        )))
        (map-set portfolio-statistics portfolio-id {
            view-count: (+ (get view-count current-stats) view-increment),
            endorsement-count: (+ (get endorsement-count current-stats) endorsement-increment),
            verification-count: (+ (get verification-count current-stats) verification-increment),
            last-updated: stacks-block-height,
        })
    )
)
