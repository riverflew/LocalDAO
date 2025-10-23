;; title: LocalDAO
;; version: 1.0.0
;; summary: Hyperlocal coordination protocol for residential communities
;; description: A decentralized autonomous organization contract for managing
;; residential communities, enabling proposal creation, voting, and treasury management.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_PARAMS (err u103))
(define-constant ERR_NOT_MEMBER (err u104))
(define-constant ERR_ALREADY_VOTED (err u105))
(define-constant ERR_PROPOSAL_ENDED (err u106))
(define-constant ERR_PROPOSAL_ACTIVE (err u107))
(define-constant ERR_INSUFFICIENT_VOTES (err u108))

;; data vars
;;
(define-data-var community-count uint u0)
(define-data-var proposal-count uint u0)

;; data maps
;;

;; Communities map - stores community information
(define-map communities
    { community-id: uint }
    {
        name: (string-ascii 100),
        description: (string-utf8 500),
        admin: principal,
        member-count: uint,
        treasury: uint,
        created-at: uint
    }
)

;; Community members map
(define-map community-members
    { community-id: uint, member: principal }
    {
        joined-at: uint,
        is-active: bool,
        reputation: uint
    }
)

;; Proposals map
(define-map proposals
    { proposal-id: uint }
    {
        community-id: uint,
        proposer: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        amount: uint,
        recipient: (optional principal),
        votes-for: uint,
        votes-against: uint,
        start-block: uint,
        end-block: uint,
        executed: bool,
        cancelled: bool
    }
)

;; Votes map - tracks individual votes
(define-map votes
    { proposal-id: uint, voter: principal }
    {
        vote: bool,
        block-height: uint
    }
)

;; public functions
;;

;; Create a new community
(define-public (create-community (name (string-ascii 100)) (description (string-utf8 500)))
    (let
        (
            (new-community-id (+ (var-get community-count) u1))
        )
        (asserts! (> (len name) u0) ERR_INVALID_PARAMS)

        ;; Create the community
        (map-set communities
            { community-id: new-community-id }
            {
                name: name,
                description: description,
                admin: tx-sender,
                member-count: u1,
                treasury: u0,
                created-at: stacks-block-height
            }
        )

        ;; Add creator as first member
        (map-set community-members
            { community-id: new-community-id, member: tx-sender }
            {
                joined-at: stacks-block-height,
                is-active: true,
                reputation: u10
            }
        )

        (var-set community-count new-community-id)
        (ok new-community-id)
    )
)

;; Join a community
(define-public (join-community (community-id uint))
    (let
        (
            (community (unwrap! (map-get? communities { community-id: community-id }) ERR_NOT_FOUND))
            (existing-member (map-get? community-members { community-id: community-id, member: tx-sender }))
        )
        ;; Check if already a member
        (asserts! (is-none existing-member) ERR_ALREADY_EXISTS)

        ;; Add new member
        (map-set community-members
            { community-id: community-id, member: tx-sender }
            {
                joined-at: stacks-block-height,
                is-active: true,
                reputation: u1
            }
        )

        ;; Update member count
        (map-set communities
            { community-id: community-id }
            (merge community { member-count: (+ (get member-count community) u1) })
        )

        (ok true)
    )
)

;; Leave a community
(define-public (leave-community (community-id uint))
    (let
        (
            (community (unwrap! (map-get? communities { community-id: community-id }) ERR_NOT_FOUND))
            (member-data (unwrap! (map-get? community-members { community-id: community-id, member: tx-sender }) ERR_NOT_MEMBER))
        )
        ;; Can't leave if you're the admin
        (asserts! (not (is-eq tx-sender (get admin community))) ERR_UNAUTHORIZED)

        ;; Mark member as inactive
        (map-set community-members
            { community-id: community-id, member: tx-sender }
            (merge member-data { is-active: false })
        )

        ;; Update member count
        (map-set communities
            { community-id: community-id }
            (merge community { member-count: (- (get member-count community) u1) })
        )

        (ok true)
    )
)

;; Create a proposal
(define-public (create-proposal
    (community-id uint)
    (title (string-ascii 100))
    (description (string-utf8 500))
    (amount uint)
    (recipient (optional principal))
    (voting-period uint))
    (let
        (
            (new-proposal-id (+ (var-get proposal-count) u1))
            (member-data (unwrap! (map-get? community-members { community-id: community-id, member: tx-sender }) ERR_NOT_MEMBER))
            (community (unwrap! (map-get? communities { community-id: community-id }) ERR_NOT_FOUND))
        )
        ;; Verify member is active
        (asserts! (get is-active member-data) ERR_NOT_MEMBER)
        (asserts! (> (len title) u0) ERR_INVALID_PARAMS)
        (asserts! (> voting-period u0) ERR_INVALID_PARAMS)

        ;; Create the proposal
        (map-set proposals
            { proposal-id: new-proposal-id }
            {
                community-id: community-id,
                proposer: tx-sender,
                title: title,
                description: description,
                amount: amount,
                recipient: recipient,
                votes-for: u0,
                votes-against: u0,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height voting-period),
                executed: false,
                cancelled: false
            }
        )

        (var-set proposal-count new-proposal-id)
        (ok new-proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_NOT_FOUND))
            (member-data (unwrap! (map-get? community-members
                { community-id: (get community-id proposal), member: tx-sender }) ERR_NOT_MEMBER))
            (existing-vote (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
        )
        ;; Verify member is active
        (asserts! (get is-active member-data) ERR_NOT_MEMBER)

        ;; Check if already voted
        (asserts! (is-none existing-vote) ERR_ALREADY_VOTED)

        ;; Check if proposal is still active
        (asserts! (< stacks-block-height (get end-block proposal)) ERR_PROPOSAL_ENDED)
        (asserts! (not (get cancelled proposal)) ERR_PROPOSAL_ENDED)

        ;; Record the vote
        (map-set votes
            { proposal-id: proposal-id, voter: tx-sender }
            {
                vote: vote-for,
                block-height: stacks-block-height
            }
        )

        ;; Update proposal vote counts (weighted by reputation)
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal
                (if vote-for
                    { votes-for: (+ (get votes-for proposal) (get reputation member-data)), votes-against: (get votes-against proposal) }
                    { votes-for: (get votes-for proposal), votes-against: (+ (get votes-against proposal) (get reputation member-data)) }
                )
            )
        )

        (ok true)
    )
)

;; Execute a proposal (can be called by anyone once voting ends)
(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_NOT_FOUND))
            (community (unwrap! (map-get? communities { community-id: (get community-id proposal) }) ERR_NOT_FOUND))
        )
        ;; Check if proposal voting has ended
        (asserts! (>= stacks-block-height (get end-block proposal)) ERR_PROPOSAL_ACTIVE)

        ;; Check if already executed or cancelled
        (asserts! (not (get executed proposal)) ERR_INVALID_PARAMS)
        (asserts! (not (get cancelled proposal)) ERR_INVALID_PARAMS)

        ;; Check if proposal passed (more votes for than against)
        (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR_INSUFFICIENT_VOTES)

        ;; Mark as executed
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal { executed: true })
        )

        (ok true)
    )
)

;; Cancel a proposal (only by proposer or admin before voting ends)
(define-public (cancel-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_NOT_FOUND))
            (community (unwrap! (map-get? communities { community-id: (get community-id proposal) }) ERR_NOT_FOUND))
        )
        ;; Only proposer or community admin can cancel
        (asserts! (or
            (is-eq tx-sender (get proposer proposal))
            (is-eq tx-sender (get admin community))
        ) ERR_UNAUTHORIZED)

        ;; Can only cancel if not ended and not executed
        (asserts! (< stacks-block-height (get end-block proposal)) ERR_PROPOSAL_ENDED)
        (asserts! (not (get executed proposal)) ERR_INVALID_PARAMS)

        ;; Mark as cancelled
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal { cancelled: true })
        )

        (ok true)
    )
)

;; Contribute to community treasury
(define-public (contribute-to-treasury (community-id uint) (amount uint))
    (let
        (
            (community (unwrap! (map-get? communities { community-id: community-id }) ERR_NOT_FOUND))
            (member-data (unwrap! (map-get? community-members { community-id: community-id, member: tx-sender }) ERR_NOT_MEMBER))
        )
        (asserts! (get is-active member-data) ERR_NOT_MEMBER)
        (asserts! (> amount u0) ERR_INVALID_PARAMS)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update treasury
        (map-set communities
            { community-id: community-id }
            (merge community { treasury: (+ (get treasury community) amount) })
        )

        ;; Increase member reputation
        (map-set community-members
            { community-id: community-id, member: tx-sender }
            (merge member-data { reputation: (+ (get reputation member-data) u1) })
        )

        (ok true)
    )
)

;; read only functions
;;

;; Get community details
(define-read-only (get-community (community-id uint))
    (map-get? communities { community-id: community-id })
)

;; Get member details
(define-read-only (get-member (community-id uint) (member principal))
    (map-get? community-members { community-id: community-id, member: member })
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get total community count
(define-read-only (get-community-count)
    (ok (var-get community-count))
)

;; Get total proposal count
(define-read-only (get-proposal-count)
    (ok (var-get proposal-count))
)

;; Check if user is a member of a community
(define-read-only (is-community-member (community-id uint) (member principal))
    (match (map-get? community-members { community-id: community-id, member: member })
        member-data (ok (get is-active member-data))
        (ok false)
    )
)

;; Check if proposal is active
(define-read-only (is-proposal-active (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal (ok (and
            (< stacks-block-height (get end-block proposal))
            (not (get executed proposal))
            (not (get cancelled proposal))
        ))
        ERR_NOT_FOUND
    )
)

;; private functions
;;
