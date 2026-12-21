# MVP Scope — Huis Clos

## MVP goal

Ship an **end-to-end encrypted social network**: people identified by keys (not phone numbers),
private 1-1 conversations, and *circles* (small groups) sharing encrypted text posts.
The server is a **blind relay**: it stores and forwards ciphertext and must learn as little
metadata as possible.

## Threat model (summary)

- **Trusted**: the user's own devices.
- **Untrusted**: the server operator, the network, hosting providers. A full server
  compromise must not reveal message or post content, and should reveal as little as
  possible about who talks to whom.
- **Out of scope for the MVP**: compromised devices, traffic-analysis resistance at the
  network level (Tor-style mixing), coercion, lost-device recovery (losing the only device
  loses the account until encrypted backup ships).
- **Known metadata leaks (accepted for the MVP)**: the server sees each circle's membership
  (needed by the MLS Delivery Service to fan out), group ids and epochs, who posts to a circle
  (posts are sent over an authenticated connection, no sealed sender for circles), recipient
  ids, who fetches whose key bundle, client IPs, and exact times of live traffic (hour rounding
  only protects stored timestamps). The relay can link a sealed-sender send to its sender by IP
  and timing. Hidden group membership is a post-MVP study.
- **Security spec**: key verification, the full metadata-leak table, TLS binding and the list of
  accepted risks (RISK-1 to RISK-5) are in
  [`security-e2e-threat-model.md`](architecture/specs/security-e2e-threat-model.md)
  (ADR-0001 to ADR-0005 in [`decisions/`](architecture/decisions/)).

## Phases (in order)

### Phase 1 — Key-based identity (Must)

- On-device generation of a long-term identity key pair; no phone number or email required.
- Account = public identity key + random handle; the private key never leaves the device. The
  server assigns each account a random 16-byte account id that never changes and maps to one
  identity key for the life of the account (ADR-0005).
- Contact verification by QR code / safety number (libsignal fingerprint comparison); the app
  prompts it at first contact and when inviting to a circle, without making it mandatory
  (ADR-0001). A contact-card QR code scanned in person adds the contact as verified.
- Upload of the Signal key bundle: signed EC pre-key, signed post-quantum (Kyber) pre-key,
  one-time pre-keys and a last-resort pre-key. Clients refill below a threshold; bundle
  fetches are rate-limited so an attacker cannot drain one-time pre-keys.
- Trust on first use: a contact's identity key change blocks sending, in 1-1 and in shared
  circles, and hides that contact's incoming messages until the user compares safety numbers
  in person or over a separate channel (matching the new key pins it, matching the old one
  discards the false key) or scans the contact's card. There is no "acknowledge" shortcut,
  since an account id never legitimately changes key in the MVP. Only the server attests a key
  change (key directory or server-signed sender certificate), so a message sender or circle
  member cannot lock a contact out (ADR-0001). A substitution at first contact is an accepted
  risk (RISK-1); key transparency is a post-MVP study.
- Private keys and the local store key live in iOS Keychain / Android Keystore; uninstalling
  the app destroys them.
- The legacy email/password + JWT auth (`apps/backend` auth, users and profile modules, the
  mobile auth screens and the matching `packages/shared` types) was removed in #57. Key-based
  authentication replaces it: the server issues a single-use random nonce with a
  short expiry, the device signs `huis-clos-auth-v1 || nonce || tls-exporter`, where
  `tls-exporter` is the RFC 9266 channel binding of the TLS connection, and the server
  consumes the nonce on verification (no replay). The session lasts as long as that TLS
  connection (ADR-0004).

### Phase 2 — 1-1 E2E chat (Must)

- Signal protocol via **libsignal**: PQXDH session setup + Double Ratchet
  (forward secrecy and post-compromise security).
- **Sealed sender**: the server delivers to a recipient without learning the sender. Sends to
  the relay are unauthenticated and carry a delivery token derived from the recipient's
  profile key, shared only with contacts and revoked by rotating that key. The envelope carries
  a short-lived sender certificate signed by the server, which the recipient checks offline
  against the relay timestamp (spec NFR-14). Sends travel over a TLS connection separate from
  the authenticated one, with no shared session resumption (ADR-0003); IP and timing
  correlation remains an accepted risk (RISK-3).
- Relay retention: envelopes deleted on acknowledgement, at most 30 days otherwise;
  timestamps rounded to the hour.
- **Size padding**: ciphertexts are padded to fixed buckets to hide message length.
- Text messages only, offline delivery (store-and-forward).

### Phase 3 — Circles (Must)

- A circle is an **MLS group** (RFC 9420) via **OpenMLS**: add/remove members,
  forward secrecy and post-compromise security at group scale.
- Each device has its own MLS signature key (Ed25519), bound to the account's identity key by
  a signature carried in every LeafNode. A leaf is valid only if that binding verifies and its
  key is the key directory's for the account; the Delivery Service checks it before ordering a
  Commit (handshakes are `PublicMessage`) and every device checks it again on invite, add,
  update and welcome (ADR-0002).
- Encrypted **text posts** published to a circle, readable by current members only.
- The server orders and fans out MLS handshake/application messages (Delivery Service role)
  without access to group secrets.

### After the MVP (Should, in order)

1. Encrypted media (client-side encrypted blobs, key carried in the message).
2. Encrypted backup / multi-device restore (key derived from a user recovery secret).
3. Push notifications without content (wake-up only).

## Out of scope

- Audio/video calls, stories, public feed, discovery by phone number or contacts upload.
- Federation (FUTO Circles relies on Matrix as of 2026-10; we deliberately stay single-provider for the MVP).

## Protocol and library choices (MCDA, 2026-10-16)

| Need | Option chosen | Score | Runner-up |
|------|---------------|-------|-----------|
| 1-1 messaging | libsignal (Signal protocol) | 385/500 | vodozemac / Olm — 340 |
| Circles | OpenMLS (RFC 9420) | 430/500 | mls-rs — 390 |

Weights: security/audits 35, sealed-sender fit 20, React Native integration 20, license 15,
maturity 10 (1-1); RFC/PCS 35, maturity 25, RN integration 20, docs 20 (circles).

**Consequences**:

- libsignal is **AGPL-3.0**: the clients (and any server code linking it) must be distributed
  under AGPL-3.0. The repository is currently MIT — a license change is required before
  shipping libsignal code (update `package.json` and add a `LICENSE` file).
- Both libraries are Rust: React Native needs a native binding (Rust → JSI/Turbo Module via
  `uniffi`/Expo module). This is the main technical risk and is tackled first in Phase 1.

## Transport security

End-to-end encryption protects content; the client-server link must not let a
man-in-the-middle read or tamper with anything else.

- **TLS 1.3 only**, mandatory on every connection (REST and WebSocket). No plaintext
  fallback, no downgrade to older TLS versions. The mobile app requires Android 10 or later
  (`minSdkVersion` 29, to be set in the app config when the transport layer ships). That
  floor was set on 2026-10-24 because Android's platform TLS stack only negotiates TLS 1.3
  from API 29; since ADR-0004 TLS runs in the Rust native core instead, so the platform stack
  no longer sets the floor, and revisiting it is a separate decision.
- **Certificate pinning** in the mobile app, with a backup pin so a certificate can be
  rotated without locking users out. Pins and the rotation procedure are documented.
- **TLS client in the native core**: every client-server connection runs through the Rust
  core's TLS client (rustls), which enforces TLS 1.3, the pins and the `tls-exporter` binding
  of key authentication on iOS and Android alike (ADR-0004). TLS terminates in the backend
  process; only a TCP pass-through load balancer may sit in front.
- **Fail closed**: on a certificate or pin mismatch the app refuses the connection and
  tells the user. It never retries over an unverified channel.
- **First contact**: trust on first use is the weak point against an active attacker.
  The app prompts users to compare safety numbers (or scan the QR code) in person or over
  a separate channel.
- **Residual leaks (accepted)**: the client IP address and the timing and size of traffic.
  Padding and sealed sender reduce what the relay learns; network-level hiding stays out
  of scope (see the threat model).

## Architecture

UML diagrams: [`docs/architecture/diagrams/e2e-messaging/`](architecture/diagrams/e2e-messaging/)
(use cases, components, sequences, contact trust state). Decisions:
[`docs/architecture/decisions/`](architecture/decisions/). Terms:
[`glossary.md`](architecture/glossary.md).

## Definition of Done

- UML diagrams updated before implementation of each phase.
- Code review passed, unit tests ≥ 80% coverage.
- No plaintext content or private key ever reaches the server (asserted by tests).
- No client-server connection works without TLS 1.3 and a valid pin (asserted by tests).
- Key authentication fails when the signed channel binding differs from the server's, and an
  MLS LeafNode with a failed identity binding is rejected (asserted by tests).
- Documentation updated; test deployment validated.
