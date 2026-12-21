# ADR-0003 — Send sealed-sender envelopes over a separate unauthenticated connection

- **Status**: accepted
- **Date**: 2026-12-21
- **Issue**: #61
- **Spec**: `docs/architecture/specs/security-e2e-threat-model.md` § Metadata leaks

## Context

Sealed sender hides the sender inside the envelope, but a send made from the same connection,
TLS session or IP and time as the sender's authenticated WebSocket lets the relay link sender
and recipient.

## Decision drivers

- Metadata protection (weight 40)
- Implementation cost (25)
- Battery and network use (20)
- Operational simplicity (15)

## Options considered

| Option | Protection | Cost | Battery | Operations | Total /500 |
|---|---|---|---|---|---|
| A — Accept and document the IP and timing correlation, no transport change | 1 | 5 | 5 | 5 | 340 |
| B — Separate unauthenticated connection, no shared TLS resumption; IP and timing accepted | 3 | 4 | 4 | 4 | **360** |
| C — B plus random send delay and decoy traffic | 4 | 2 | 2 | 2 | 280 |

- B removes the deterministic link, not the statistical one (same IP, close timing).
- C adds latency, battery drain and server load for a partial gain without network-level hiding.
- Sensitivity: with protection 30, cost 30, battery 20, operations 20, A edges ahead (380
  against B 370): the choice is close.

## Decision

Option B, chosen by the owner on 2026-12-21. Sealed-sender sends use their own TLS connection:
no account authentication, no connection identifier, no TLS session resumption state shared with
the authenticated connection.

## Consequences

- RISK-3 (IP and timing correlation, and linking of sends made over one unauthenticated
  connection) stays accepted and listed in the spec.
- The native TLS client keeps a separate resumption store per connection kind.
- The relay can link sends made over the same unauthenticated connection to each other, but not
  through the connection to an account.
