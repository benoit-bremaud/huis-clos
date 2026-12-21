# ADR-0004 — Bind key authentication to the TLS exporter

- **Status**: accepted
- **Date**: 2026-12-21
- **Issue**: #61
- **Spec**: `docs/architecture/specs/security-e2e-threat-model.md` § TLS binding of key authentication

## Context

Key authentication signed `huis-clos-auth-v1 || nonce || connection id`, where the connection id
is issued by the server and not bound to the TLS channel. An attacker who terminates the
client's TLS could relay the signed answer over its own connection.

## Decision 1 — what the signature binds

Drivers: security (35), feasibility on mobile and in deployment (30), defence in depth beyond
pinning (20), simplicity (15).

| Option | Security | Feasibility | Depth | Simplicity | Total /500 |
|---|---|---|---|---|---|
| A — `tls-exporter` channel binding (RFC 9266) in the signed payload | 5 | 2 | 5 | 2 | **365** |
| B — Keep the signed connection id, rely on TLS 1.3 and pinning | 3 | 5 | 1 | 5 | 350 |
| C — Mutual TLS with a client certificate from the device key | 5 | 1 | 4 | 1 | 300 |

Sensitivity: with feasibility 40, security 30, depth 15, simplicity 15, B wins (380 against
A 335).

## Decision 2 — where the mobile client gets the exporter

Facts checked on 2026-12-21: Android exposes `SSLSockets.exportKeyingMaterial` only from API 31;
rustls exposes `export_keying_material` (RFC 5705); Node.js `tlsSocket.exportKeyingMaterial`
exists since v13.10. iOS platform support was not checked (not needed with option B).

Drivers: security (35), device reach (25), implementation cost (25), iOS / Android consistency (15).

| Option | Security | Reach | Cost | Consistency | Total /500 |
|---|---|---|---|---|---|
| A — Raise the floor to API 31, platform TLS on each OS | 5 | 3 | 4 | 3 | 395 |
| B — TLS client in the Rust native core (rustls), API 29 floor kept | 5 | 5 | 2 | 5 | **425** |
| C — Bind only where the platform supports it, connection id otherwise | 2 | 5 | 3 | 2 | 300 |

- A is scored on Android facts; its iOS half (Network.framework exporter) was not checked.
- C cannot be enforced by the server and invites a downgrade.
- Sensitivity: with cost 40, security 30, reach 15, consistency 15, A wins (400 against 380).
- The 2026-10-24 transport decision (`PROJECT_LOG.md`) rejected embedding Conscrypt (native
  dependency, extra attack surface) to reach TLS 1.3 on Android 6–9. That objection does not
  carry over: rustls is compiled into the native core the app already ships (libsignal,
  OpenMLS), so it adds no separate native library; its protocol logic is memory-safe Rust,
  though its crypto provider (aws-lc-rs or ring) contains C and assembly. It is also the only
  way here to read the exporter on API 29–30.

## Decision

Decision 1 option A and decision 2 option B, chosen by the owner on 2026-12-21. The device
signs the length-prefixed encoding (spec NFR-12) of `huis-clos-auth-v1`, the nonce and `cb`,
where `cb = TLS-Exporter("EXPORTER-Channel-Binding", "", 32)`; the server computes `cb` on its
end and rejects a mismatch. Every client-server connection runs
through the rustls client of the native core, which also enforces TLS 1.3 only and the pins.

## Consequences

- TLS terminates in the backend process; only a TCP pass-through load balancer is allowed.
- An authenticated session is tied to one TLS connection; reconnecting re-authenticates.
  Authentication never uses 0-RTT early data.
- The native core gains a network stack (rustls, HTTP and WebSocket client): more work in the
  Rust binding, already the main Phase 1 risk. The client ignores the system proxy and
  user-installed CAs, so the app does not work behind an intercepting corporate proxy.
- WebSocket traffic runs over this client too; the protocol on top of it (plain WebSocket or a
  framework such as Socket.io) is chosen when the transport is implemented.
- The API 29 floor no longer comes from the platform TLS stack; it is kept until a separate
  decision revisits it.
