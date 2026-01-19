;; title: DaoVoter
;; version: 1.0.0
;; summary: DAO Contribution Token for governance and participation tracking
;; description: Mints contribution tokens for DAO members, quantifying on-chain
;;              participation and governance power. Members earn tokens through
;;              various contribution activities.

;; traits
;;

;; token definitions
(define-fungible-token dao-contribution-token)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NOT-MEMBER (err u101))
(define-constant ERR-ALREADY-MEMBER (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-MEMBER-NOT-FOUND (err u104))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))
(define-constant ERR-PROPOSAL-CLOSED (err u107))
(define-constant ERR-INSUFFICIENT-TOKENS (err u108))

;; Contribution rewards (in micro-tokens)
(define-constant REWARD-VOTE u100)
(define-constant REWARD-PROPOSAL u500)
(define-constant REWARD-DELEGATION u50)

;; data vars
(define-data-var proposal-counter uint u0)
(define-data-var total-members uint u0)

;; data maps
;; Member registry with their contribution stats
(define-map members
    principal
    {
        joined-at: uint,
        proposals-created: uint,
        votes-cast: uint,
        is-active: bool
    }
)

;; Proposal storage
(define-map proposals
    uint
    {
        creator: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        created-at: uint,
        votes-for: uint,
        votes-against: uint,
        is-active: bool
    }
)

;; Track who voted on which proposal
(define-map proposal-votes
    { proposal-id: uint, voter: principal }
    { vote: bool }
)

;; Delegation map - who delegated to whom
(define-map delegations
    principal
    principal
)

;; Admin list for multi-admin support
(define-map admins principal bool)

;; Initialize contract owner as admin
(map-set admins CONTRACT-OWNER true)

;; private functions

;; Check if caller is an admin
(define-private (is-admin (caller principal))
    (default-to false (map-get? admins caller))
)

;; Check if principal is a member
(define-private (is-member (account principal))
    (is-some (map-get? members account))
)

;; Mint contribution tokens to a member
(define-private (mint-contribution-tokens (recipient principal) (amount uint))
    (ft-mint? dao-contribution-token amount recipient)
)

;; public functions

;; Add a new admin (only contract owner)
(define-public (add-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (ok (map-set admins new-admin true))
    )
)

;; Remove an admin (only contract owner)
(define-public (remove-admin (admin principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq admin CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
        (ok (map-delete admins admin))
    )
)

;; Register as a new DAO member
(define-public (register-member)
    (let
        (
            (caller tx-sender)
        )
        (asserts! (not (is-member caller)) ERR-ALREADY-MEMBER)
        (map-set members caller {
            joined-at: stacks-block-height,
            proposals-created: u0,
            votes-cast: u0,
            is-active: true
        })
        (var-set total-members (+ (var-get total-members) u1))
        ;; Mint initial tokens for joining
        (try! (mint-contribution-tokens caller u100))
        (ok true)
    )
)

;; Admin can add a member directly
(define-public (add-member (new-member principal))
    (begin
        (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-member new-member)) ERR-ALREADY-MEMBER)
        (map-set members new-member {
            joined-at: stacks-block-height,
            proposals-created: u0,
            votes-cast: u0,
            is-active: true
        })
        (var-set total-members (+ (var-get total-members) u1))
        (try! (mint-contribution-tokens new-member u100))
        (ok true)
    )
)

;; Create a new proposal (members only)
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)))
    (let
        (
            (caller tx-sender)
            (proposal-id (+ (var-get proposal-counter) u1))
            (member-data (unwrap! (map-get? members caller) ERR-NOT-MEMBER))
        )
        (asserts! (get is-active member-data) ERR-NOT-MEMBER)

        ;; Create the proposal
        (map-set proposals proposal-id {
            creator: caller,
            title: title,
            description: description,
            created-at: stacks-block-height,
            votes-for: u0,
            votes-against: u0,
            is-active: true
        })

        ;; Update member stats
        (map-set members caller (merge member-data {
            proposals-created: (+ (get proposals-created member-data) u1)
        }))

        ;; Update proposal counter
        (var-set proposal-counter proposal-id)

        ;; Reward member for creating proposal
        (try! (mint-contribution-tokens caller REWARD-PROPOSAL))

        (ok proposal-id)
    )
)

;; Vote on a proposal (members only)
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
    (let
        (
            (caller tx-sender)
            (member-data (unwrap! (map-get? members caller) ERR-NOT-MEMBER))
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (voting-power (get-voting-power caller))
        )
        ;; Validations
        (asserts! (get is-active member-data) ERR-NOT-MEMBER)
        (asserts! (get is-active proposal) ERR-PROPOSAL-CLOSED)
        (asserts! (is-none (map-get? proposal-votes { proposal-id: proposal-id, voter: caller })) ERR-ALREADY-VOTED)

        ;; Record the vote
        (map-set proposal-votes { proposal-id: proposal-id, voter: caller } { vote: vote-for })

        ;; Update proposal vote counts (weighted by voting power)
        (map-set proposals proposal-id
            (if vote-for
                (merge proposal { votes-for: (+ (get votes-for proposal) voting-power) })
                (merge proposal { votes-against: (+ (get votes-against proposal) voting-power) })
            )
        )

        ;; Update member stats
        (map-set members caller (merge member-data {
            votes-cast: (+ (get votes-cast member-data) u1)
        }))

        ;; Reward member for voting
        (try! (mint-contribution-tokens caller REWARD-VOTE))

        (ok true)
    )
)

;; Close a proposal (only creator or admin)
(define-public (close-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        )
        (asserts! (or (is-eq tx-sender (get creator proposal)) (is-admin tx-sender)) ERR-NOT-AUTHORIZED)
        (ok (map-set proposals proposal-id (merge proposal { is-active: false })))
    )
)

;; Delegate voting power to another member
(define-public (delegate-to (delegate principal))
    (let
        (
            (caller tx-sender)
            (member-data (unwrap! (map-get? members caller) ERR-NOT-MEMBER))
        )
        (asserts! (get is-active member-data) ERR-NOT-MEMBER)
        (asserts! (is-member delegate) ERR-MEMBER-NOT-FOUND)
        (asserts! (not (is-eq caller delegate)) ERR-NOT-AUTHORIZED)

        (map-set delegations caller delegate)

        ;; Reward for delegation
        (try! (mint-contribution-tokens caller REWARD-DELEGATION))

        (ok true)
    )
)

;; Remove delegation
(define-public (remove-delegation)
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-member caller) ERR-NOT-MEMBER)
        (ok (map-delete delegations caller))
    )
)

;; Admin can mint additional contribution tokens to a member
(define-public (admin-mint-tokens (recipient principal) (amount uint))
    (begin
        (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-member recipient) ERR-MEMBER-NOT-FOUND)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (mint-contribution-tokens recipient amount)
    )
)

;; Transfer contribution tokens to another member
(define-public (transfer-tokens (amount uint) (recipient principal))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-member caller) ERR-NOT-MEMBER)
        (asserts! (is-member recipient) ERR-MEMBER-NOT-FOUND)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (ft-transfer? dao-contribution-token amount caller recipient)
    )
)

;; Deactivate a member (admin only)
(define-public (deactivate-member (member principal))
    (let
        (
            (member-data (unwrap! (map-get? members member) ERR-MEMBER-NOT-FOUND))
        )
        (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
        (ok (map-set members member (merge member-data { is-active: false })))
    )
)

;; Reactivate a member (admin only)
(define-public (reactivate-member (member principal))
    (let
        (
            (member-data (unwrap! (map-get? members member) ERR-MEMBER-NOT-FOUND))
        )
        (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
        (ok (map-set members member (merge member-data { is-active: true })))
    )
)

;; read only functions

;; Get token balance for an account
(define-read-only (get-balance (account principal))
    (ok (ft-get-balance dao-contribution-token account))
)

;; Get total token supply
(define-read-only (get-total-supply)
    (ok (ft-get-supply dao-contribution-token))
)

;; Get member information
(define-read-only (get-member-info (account principal))
    (map-get? members account)
)

;; Get proposal information
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Check if an address has voted on a proposal
(define-read-only (has-voted (proposal-id uint) (voter principal))
    (is-some (map-get? proposal-votes { proposal-id: proposal-id, voter: voter }))
)

;; Get vote details for a voter on a proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

;; Get the delegate for a member
(define-read-only (get-delegate (member principal))
    (map-get? delegations member)
)

;; Get voting power (token balance = voting power)
(define-read-only (get-voting-power (account principal))
    (ft-get-balance dao-contribution-token account)
)

;; Get total number of members
(define-read-only (get-total-members)
    (var-get total-members)
)

;; Get total number of proposals
(define-read-only (get-total-proposals)
    (var-get proposal-counter)
)

;; Check if an address is an admin
(define-read-only (is-admin-check (account principal))
    (default-to false (map-get? admins account))
)

;; Check if an address is an active member
(define-read-only (is-active-member (account principal))
    (match (map-get? members account)
        member-data (get is-active member-data)
        false
    )
)

;; Get proposal result (returns votes-for, votes-against, and if passed)
(define-read-only (get-proposal-result (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (ok {
            votes-for: (get votes-for proposal),
            votes-against: (get votes-against proposal),
            passed: (> (get votes-for proposal) (get votes-against proposal)),
            is-active: (get is-active proposal)
        })
        ERR-PROPOSAL-NOT-FOUND
    )
)
