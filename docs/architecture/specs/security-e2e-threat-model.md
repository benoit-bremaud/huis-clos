# Security spec — E2E threat model: key verification, metadata, TLS binding

How Huis Clos verifies keys, what the server can still learn, and how key authentication is bound
to the TLS channel. Closes the three gaps of the 2026-12-18 audit (#61); replay protection is #40.

> **Scope**: [MVP scope](../../mvp-scope.md) § Threat model, § Transport security
> **Related ADRs**: ADR-0001, ADR-0002, ADR-0003, ADR-0004
> **Diagrams**: `diagrams/e2e-messaging/` — `01-use-case.md`, `02-component.md`,
> `03-sequence-authenticate.md`, `03-sequence-verify-contact.md`,
> `03-sequence-add-circle-member.md`, `05-state-contact-trust.md`

## Attacker

The threat model of `mvp-scope.md` applies: the server operator, the network and the hosting
providers are untrusted; the user's devices are trusted. This spec focuses on two attackers:

- **Malicious directory**: the server substitutes a public key (identity key, pre-key bundle,
  MLS KeyPackage) to read or inject messages.
- **Curious relay**: the server runs the protocol honestly but records everything it sees to
  learn who talks to whom.

## Key verification

### Safety number and QR code

- **NFR-1** — Each pair of contacts has a safety number: the libsignal displayable fingerprint
  (60 digits) computed from both identity keys and both account ids, and the matching scannable
  QR code. Scanning the other device's QR code, or comparing the 60 digits over a separate
  channel, marks the contact *Verified*.
- The safety number changes only when one of the two identity keys changes.

### Trust on first use (ADR-0001)

- **NFR-2** — The first identity key the device learns for an account (pre-key bundle, QR code
  or circle member list) is pinned in the local contact record as *Unverified*. The app shows
  the trust state in the conversation and in every circle member list, and prompts the user to
  verify at first contact and when they invite someone to a circle.
- **NFR-3** — When a contact's identity key differs from the pinned one, the contact moves to
  *KeyChanged* and the device refuses to send to that contact, in 1-1 and in every circle where
  that contact is a member, until the user either acknowledges the change (back to *Unverified*
  with the new key) or verifies the new safety number (*Verified*). A contact that was
  *Verified* gets the stronger warning. Messages written while blocked are never sent silently.
- Trust states and transitions: `05-state-contact-trust.md`.
- Verification is not mandatory: the first contact stays exposed to a malicious directory
  (RISK-1). Key transparency, which would let clients detect a substitution without meeting, is a
  post-MVP study.

### MLS credential bound to the identity key (ADR-0002)

The Signal identity key (Curve25519, XEdDSA signatures) is not usable as an MLS signature key,
so each device has a separate MLS signature key pair (Ed25519, ciphersuite
`MLS_128_DHKEMX25519_AES128GCM_SHA256_Ed25519`). The two are bound by a signature.

- **NFR-4** — Every MLS LeafNode carries:
  - a `BasicCredential` whose identity is the member's account id;
  - an identity-binding extension holding the member's identity public key and an XEdDSA
    signature by that identity key over
    `huis-clos-mls-binding-v1 || account id || MLS signature public key || ciphersuite`.
- **NFR-5** — A device accepts a LeafNode (KeyPackage before an Add, Add or Update in a Commit,
  the ratchet tree of a Welcome) only if the binding signature verifies and the identity key in
  it matches the device's contact record for that account. An unknown account is recorded on
  first sight (NFR-2) and a mismatch is a key change (NFR-3). A failed binding signature rejects
  the message.
- The inviter checks the invitee's KeyPackage before sending the Add; every other member checks
  it when processing the Commit; the invitee checks every leaf of the Welcome. Flow:
  `03-sequence-add-circle-member.md`.

## Metadata leaks

What each server component sees once the MVP ships. *Kept* = mitigation in the MVP; *deferred* =
post-MVP; *accepted* = listed as a risk below.

| Component | Sees | Mitigation |
|---|---|---|
| Key auth | Account id, client IP and connection times of every authenticated connection | Accepted (RISK-4) |
| Key directory | Which account fetches whose pre-key bundle or KeyPackage, and when: the first contact and every circle invite | Accepted (RISK-2); private contact discovery deferred |
| Sealed-sender relay | Recipient id, delivery token, padded size bucket, exact arrival time and IP of the sending connection; at rest: recipient id, hour-rounded timestamp, padded ciphertext | Kept: sealed sender over a separate unauthenticated connection (ADR-0003), size padding, deletion on acknowledgement, 30-day cap. Accepted: IP and timing correlation (RISK-3) |
| MLS Delivery Service | Circle membership, group ids, epochs, which member posts or commits, exact time and size bucket of every message, fan-out targets | Kept: padding. Accepted: membership and authenticated posting (RISK-5); hidden membership deferred |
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
an attacker who terminates the client's TLS (for example with a mis-issued certificate on an
unpinned client) could relay the signed answer over its own connection.

- **NFR-7** — The key-auth signature covers the TLS channel binding `tls-exporter` (RFC 9266):
  `cb = TLS-Exporter("EXPORTER-Channel-Binding", "", 32)`, and the device signs
  `huis-clos-auth-v1 || nonce || cb` with its identity key. The server computes `cb` on its own
  end of the same TLS connection and rejects the answer when the values differ. The nonce stays
  single-use with a short expiry and is consumed on verification. Flow:
  `03-sequence-authenticate.md`.
- **NFR-8** — An authenticated session lives only as long as its TLS connection; a new connection
  authenticates again. Authentication never uses TLS 1.3 early data (0-RTT).
- **NFR-9** — TLS terminates in the backend process, which reads the exporter. A load balancer in
  front may only pass TCP through; a TLS-terminating proxy breaks the binding and is not allowed.
- **NFR-10** — Every client-server connection (REST and WebSocket, authenticated or not) runs
  through the TLS client of the Rust native core (rustls, `export_keying_material`), which also
  enforces TLS 1.3 only and the certificate pins with a backup pin. One code path on iOS and
  Android, independent of the platform TLS stack (Android exposes the exporter only from API 31).
- The Android floor stays at API 29 (`mvp-scope.md` § Transport security). With TLS in the Rust
  core, the platform stack no longer drives that floor; revisiting it is out of scope here.
- To check during implementation: the rustls client must use a resumption store per connection
  kind (NFR-6); the iOS platform API is not used, so its exporter support is irrelevant.

## Accepted risks (MVP)

| ID | Risk | Why accepted | Reduced by |
|---|---|---|---|
| RISK-1 | A malicious directory substitutes an identity key at first contact (TOFU) | Mandatory in-person verification would block adoption (ADR-0001) | NFR-1 to NFR-3; key transparency post-MVP |
| RISK-2 | The key directory learns who starts a conversation with whom and who invites whom | Fetching a bundle without an account needs private contact discovery, out of MVP scope | Rate limiting of bundle fetches |
| RISK-3 | The relay links a sealed-sender send to the sender's account by IP and timing | Hiding the IP needs network-level mixing, out of scope | NFR-6 removes the deterministic link |
| RISK-4 | Every component sees client IPs, connection times and traffic volume | Same as RISK-3 | Padding, hour rounding at rest |
| RISK-5 | The Delivery Service sees circle membership and who posts, at exact times | Fan-out needs membership; hidden membership is a post-MVP study | Padding |
