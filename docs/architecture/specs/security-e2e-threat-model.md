# Security spec — E2E threat model: key verification, metadata, TLS binding

How Huis Clos verifies keys, what the server can still learn, and how key authentication is bound
to the TLS channel. Closes the three gaps of the 2026-12-18 audit (#61); replay protection is #40.

> **Scope**: [MVP scope](../../mvp-scope.md) § Threat model, § Transport security
> **Related ADRs**: ADR-0001, ADR-0002, ADR-0003, ADR-0004, ADR-0005
> **Diagrams**: `diagrams/e2e-messaging/` — `01-use-case.md`, `02-component.md`, `03-sequence.md`,
> `03-sequence-authenticate.md`, `03-sequence-verify-contact.md`,
> `03-sequence-add-circle-member.md`, `05-state-contact-trust.md`

## Attacker

The threat model of `mvp-scope.md` applies: the server operator, the network and the hosting
providers are untrusted; the user's devices are trusted. This spec focuses on two attackers:

- **Malicious directory**: the server substitutes a public key (identity key, pre-key bundle,
  MLS KeyPackage) to read or inject messages.
- **Curious relay**: the server runs the protocol honestly but records everything it sees to
  learn who talks to whom.

## Accounts and signed payloads

- **NFR-11** (ADR-0005) — An account id is 16 random bytes assigned by the server at registration and never
  changed. The directory maps it to exactly one identity key for the life of the account. In the
  MVP no legitimate event gives an existing account id a new identity key: losing or reinstalling
  the device loses the account, and a new registration gets a new account id. The random handle
  is for display and lookup only.
- **NFR-12** — Every payload Huis Clos signs (key-auth answer, MLS identity binding, sender
  certificate) is encoded
  in the TLS presentation language as in RFC 9420 §2.1.2: the label and variable-length fields
  as `opaque<V>` vectors, the account id as 16 fixed bytes, the ciphersuite as `uint16`, the TLS
  channel binding as 32 fixed bytes. No field boundary is left ambiguous.
- The identity key signs in the app process (XEdDSA over Curve25519 is not offered by Android
  Keystore or the iOS Secure Enclave); Keychain / Keystore keys protect it at rest.

## Key verification

### Safety number and QR codes

- **NFR-1** — Each pair of contacts has a safety number: the libsignal displayable fingerprint
  (60 digits) computed from both identity keys and both account ids, and its scannable QR form.
  Scanning the other device's safety-number QR code, or comparing the 60 digits over a separate
  channel, marks the contact *Verified*. A mismatch warns the user and changes nothing.
- A **contact-card QR code** (UC3) carries an account id and its identity key. Scanning it in
  person adds the contact as *Verified* (UC3 includes UC2). If the account is already an
  *Unverified* or *KeyChanged* contact with a different pinned key, the card replaces the pin,
  the contact becomes *Verified*, and the app warns that the server had served another key (the
  recovery when RISK-1 happened). A card that differs from a *Verified* pin is rejected with a
  warning.
- The safety number changes only when one of the two identity keys changes.

### Trust on first use (ADR-0001)

- **NFR-2** — The first identity key the device learns for an account from a server-attested
  source (pre-key bundle, KeyPackage, sender certificate of a first message, directory answer
  for a circle member) is pinned in the local contact record as *Unverified*. A first message
  from an unknown account is displayed with that state. The app shows the trust state in the
  conversation and in every circle member list, and prompts the user to verify at first contact
  and when they invite someone to a circle.
- **NFR-14** — Only the server attests which identity key belongs to an account id (ADR-0001
  decision 4): the key directory, or a sender certificate. A sender certificate is signed by the
  server's certificate key (pinned in the app, with a backup key for rotation like the TLS
  pins), binds the account id to its identity key with a short expiry, and travels inside the
  sealed envelope, so the recipient checks it without asking the server anything. The sender
  fetches its own certificate over the authenticated connection, caches it and renews it before
  expiry, never once per send. The recipient checks the expiry against the envelope's relay
  timestamp (hour-rounded, one hour of slack), not the time of receipt, so messages queued while
  the recipient was offline stay valid. A message whose certificate fails, or whose certificate
  key differs from the sender identity key of the decrypted Signal message, is dropped.
- **NFR-3** — When a server-attested identity key differs from the pinned one for the same
  account id, the contact moves to *KeyChanged*, remembering whether it was *Verified* (a
  stronger warning if so). The device refuses to send to that contact, in 1-1 and in every
  circle where the contact is a member. Only a safety-number verification leaves *KeyChanged*:
  matching the presented key pins it as *Verified*; matching the pinned key discards the
  presented key (the server lied) and marks the contact *Verified*, since the user has just
  compared that key. A contact card (NFR-1) or
  deleting the contact are the other ways out. Messages written while blocked are never sent
  without a new user action.
- **NFR-13** — An incoming message with a valid sender certificate whose identity key differs
  from the pinned one moves the contact to *KeyChanged*. The message is decrypted and kept on the
  device but not displayed until the contact leaves *KeyChanged*; it is deleted if the presented
  key is discarded or the contact is deleted.
- A server that actively substitutes a key keeps serving it: after the user discards it, the
  next presentation moves the contact to *KeyChanged* again. That is the intended signal.
- Trust states and transitions: `05-state-contact-trust.md`.
- Verification is not mandatory at first contact: it stays exposed to a malicious directory
  (RISK-1). Key transparency, which would let clients detect a substitution without meeting, is a
  post-MVP study. When multi-device or encrypted backup ships, legitimate key changes appear and
  NFR-3 must be revisited.

### MLS credential bound to the identity key (ADR-0002)

The Signal identity key (Curve25519, XEdDSA signatures) is not usable as an MLS signature key,
so each device has a separate MLS signature key pair (Ed25519, ciphersuite
`MLS_128_DHKEMX25519_AES128GCM_SHA256_Ed25519`). The two are bound by a signature.

- **NFR-4** — Every MLS LeafNode carries:
  - a `BasicCredential` whose identity is the member's account id;
  - an identity-binding extension (RFC 9420 private-use range) holding the member's identity
    public key and an XEdDSA signature by that identity key over the NFR-12 encoding of
    `huis-clos-mls-binding-v1`, the account id, the MLS signature public key and the ciphersuite.
- **NFR-5** — A LeafNode is valid only if its binding signature verifies and its identity key is
  the one the key directory serves for that account id (NFR-14): the binding alone proves
  possession of a key, not that it belongs to the account. An invalid LeafNode is rejected: the
  inviter aborts the Add; the invitee rejects a Welcome containing one, and the circle owner
  then removes the leaf of the member who never joined (UC8). A valid
  LeafNode whose identity key differs from the contact record is accepted into the group state
  and moves that contact to *KeyChanged* (NFR-3), which blocks posting to the circle. An unknown
  account is recorded on first sight (NFR-2). The directory lookup reveals nothing new: the
  Delivery Service already sees circle membership (RISK-5).
- **NFR-15** (ADR-0002) — Handshake messages (Commits, proposals) are sent as MLS
  `PublicMessage`, and the Delivery Service checks every added or updated LeafNode against
  NFR-5 before ordering a Commit; it refuses an invalid one, so the group never moves to an
  invalid epoch. Members check again. A member that still receives an ordered Commit with an
  invalid leaf (only a faulty or malicious server can cause it) leaves the circle with an error.
  Members stay consistent as long as the directory gives every member the same answer; a server
  that answers members differently can split a circle, which it could already do by withholding
  messages (denial of service is out of scope).
- The inviter checks the invitee's KeyPackage before sending the Add; every other member checks
  it when processing the Commit; the invitee checks every leaf of the Welcome. Flow:
  `03-sequence-add-circle-member.md`.

## Metadata leaks

What each server component sees once the MVP ships. *Kept* = mitigation in the MVP; *deferred* =
post-MVP; *accepted* = listed as a risk below.

| Component | Sees | Mitigation |
|---|---|---|
| Key auth | Account id, client IP and connection times of every authenticated connection | Accepted (RISK-4) |
| Key directory | Which account fetches whose pre-key bundle or KeyPackage, and when: the first contact and every circle invite; members' lookups of other members' keys when processing a Commit or Welcome; when each account renews its sender certificate | Accepted (RISK-2); private contact discovery deferred |
| Sealed-sender relay | Recipient id, delivery token, padded size bucket, exact arrival time and IP of the sending connection; at rest: recipient id, hour-rounded timestamp, padded ciphertext | Kept: sealed sender over a separate unauthenticated connection (ADR-0003), size padding, deletion on acknowledgement, 30-day cap. Accepted: IP and timing correlation (RISK-3) |
| MLS Delivery Service | Circle membership, group ids, epochs, which member posts or commits, the LeafNodes of handshake messages (public keys and account ids, NFR-15), exact time and size bucket of every message, fan-out targets | Kept: padding. Accepted: membership and authenticated posting (RISK-5); hidden membership deferred |
| Any server component | Client IP, TLS SNI, traffic volume and timing | Accepted (RISK-4); network-level hiding out of scope |

Notes:

- **Hour rounding protects data at rest only.** Real-time delivery (relay push, Delivery Service
  fan-out) lets a live server observe exact times. Rounding still limits what a later database
  leak or seizure reveals.
- **Unauthenticated connection (ADR-0003)** — NFR-6: sealed-sender sends use a TLS connection
  separate from the authenticated one: no account authentication, no connection identifier, no
  TLS session resumption state shared with the authenticated connection. It removes the
  deterministic link (same connection, same session) between a send and the sender's account.
  It does not hide the client IP: a relay that compares the IP and timing of the unauthenticated
  send with the authenticated connections can still link them (RISK-3).

## TLS binding of key authentication (ADR-0004)

The previous design signed a server-issued connection id, which is not bound to the TLS channel:
an attacker who terminates the client's TLS (for example with a wrongly issued certificate on an
unpinned client) could relay the signed answer over its own connection.

- **NFR-7** — The key-auth signature covers the TLS channel binding `tls-exporter` (RFC 9266):
  `cb = TLS-Exporter("EXPORTER-Channel-Binding", "", 32)` (the TLS 1.3 exporter of RFC 8446
  §7.5), and the device signs the NFR-12 encoding of `huis-clos-auth-v1`, the nonce and `cb`
  with its identity key. The server computes `cb` on its own end of the same TLS connection and
  rejects the answer when the values differ. The nonce stays single-use with a short expiry and
  is consumed on verification. Flow: `03-sequence-authenticate.md`.
- **NFR-8** — An authenticated session lives only as long as its TLS connection; a new connection
  authenticates again. Authentication never uses TLS 1.3 early data (0-RTT).
- **NFR-9** — TLS terminates in the backend process, which reads the exporter. A load balancer in
  front may only pass TCP through; a TLS-terminating proxy breaks the binding and is not allowed.
- **NFR-10** — Every client-server connection (REST and WebSocket, authenticated or not) runs
  through the TLS client of the Rust native core (rustls, `export_keying_material`), which also
  enforces TLS 1.3 only and the certificate pins with a backup pin. One code path on iOS and
  Android, independent of the platform TLS stack (Android exposes the exporter only from API 31).
  This client ignores the system proxy and user-installed CA settings: the app does not work
  behind an intercepting corporate proxy, by design.
- The Android floor stays at API 29 (`mvp-scope.md` § Transport security). With TLS in the Rust
  core, the platform stack no longer sets that floor; revisiting it is a separate decision.
- To check during implementation: the rustls client keeps one resumption store per connection
  kind (NFR-6).

## Accepted risks (MVP)

| ID | Risk | Why accepted | Reduced by |
|---|---|---|---|
| RISK-1 | A malicious server substitutes an identity key at first contact (TOFU), through the directory or a forged sender certificate | Mandatory in-person verification would block adoption (ADR-0001) | NFR-1 to NFR-3, NFR-13, NFR-14; contact-card recovery; key transparency post-MVP |
| RISK-2 | The key directory learns who starts a conversation with whom and who invites whom | Fetching a bundle without an account needs private contact discovery, out of MVP scope | None in the MVP; private contact discovery post-MVP |
| RISK-3 | The relay links a sealed-sender send to the sender's account by IP and timing, and links the sends made over one unauthenticated connection to each other | Hiding the IP needs network-level mixing, out of scope | NFR-6 removes the deterministic link |
| RISK-4 | Every component sees client IPs, connection times and traffic volume | Same as RISK-3 | Padding, hour rounding at rest |
| RISK-5 | The Delivery Service sees circle membership and who posts, at exact times | Fan-out needs membership; hidden membership is a post-MVP study | Padding |
