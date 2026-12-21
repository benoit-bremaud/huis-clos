# Component diagram — e2e-messaging — blind-relay architecture

> **Feature**: issue #37 — [MVP scope](../../../mvp-scope.md)
> **Source specs**: `docs/architecture/specs/security-e2e-threat-model.md` (issue #61)
> **Related ADRs**: ADR-0002, ADR-0003, ADR-0004

## Context

Where encryption happens (device only) and what the server can see (ciphertext plus minimal
routing data). Does not cover media or backup (post-MVP).

## Diagram

```mermaid
flowchart TB
    subgraph Mobile["apps/mobile (Expo)"]
        UI[Feature UI: identity / chat / circles]
        Crypto["Native core (Rust)<br/>libsignal + OpenMLS + identity binding"]
        Store[("Encrypted local store<br/>keys, sessions, group state, contact trust")]
        Net["Network client (Rust, rustls)<br/>TLS 1.3 only, pins, tls-exporter"]
        UI --> Crypto
        Crypto --> Store
        Crypto --> Net
    end

    subgraph Backend["apps/backend (NestJS) — blind relay, terminates TLS"]
        Auth["Key auth<br/>nonce challenge signed with tls-exporter"]
        Keys["Key directory<br/>public bundles, pre-keys, KeyPackages,<br/>sender certificates"]
        Relay[Sealed-sender relay<br/>store-and-forward queues]
        DS["MLS Delivery Service<br/>leaf validation, ordering + fan-out"]
        DS --> Keys
        DB[("PostgreSQL<br/>ciphertext only")]
        Keys --> DB
        Relay --> DB
        DS --> DB
    end

    Net -- "authenticated connection: challenge / signed response" --> Auth
    Net -- "authenticated connection: key bundles, KeyPackages, own sender certificate (cached)" --> Keys
    Net -- "separate unauthenticated connection: padded sealed envelopes + delivery token" --> Relay
    Relay -- "authenticated connection: queued envelopes (WebSocket)" --> Net
    Net -- "authenticated connection: MLS handshake / application messages" --> DS
    DS -- "authenticated connection: fan-out (WebSocket)" --> Net
```

## Notes

- Private keys and plaintext never cross the Mobile boundary; `Net` only carries ciphertext.
- Every client-server connection runs through the Rust network client (ADR-0004), which enforces
  TLS 1.3, the certificate pins and the `tls-exporter` channel binding of key authentication.
- TLS terminates in the backend process (only a TCP pass-through load balancer in front), so the
  server reads the same exporter as the device.
- Sealed-sender sends use their own TLS connection, with no authentication and no TLS session
  resumption shared with the authenticated connection (ADR-0003). The relay can still correlate
  it with the authenticated connection by IP and timing (accepted, RISK-3).
- The key directory is the only authority on which identity key belongs to an account id: it
  serves bundles and KeyPackages and signs the sender certificates the client caches and puts
  inside sealed envelopes (ADR-0001 decision 4, spec NFR-14).
- The Delivery Service checks every added or updated MLS leaf against the directory before
  ordering a Commit (ADR-0002, spec NFR-15).
- The Delivery Service knows circle membership (accepted leak, see `mvp-scope.md`).
- The relay stores recipient id, timestamp and padded ciphertext — not the sender (sealed sender).
- The native core checks the identity binding of every MLS LeafNode (ADR-0002) and keeps the
  contact trust state (`05-state-contact-trust.md`).
- `packages/shared` holds only wire types (envelopes, DTOs), no crypto.
