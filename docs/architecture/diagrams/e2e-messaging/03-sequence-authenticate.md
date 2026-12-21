# Sequence diagram — e2e-messaging — key authentication bound to TLS

> **Feature**: issue #61 — [MVP scope](../../../mvp-scope.md)
> **Source specs**: `docs/architecture/specs/security-e2e-threat-model.md` § TLS binding of key authentication
> **Related ADRs**: ADR-0004
> **Realises**: NFR-7, NFR-8, NFR-9, NFR-10, NFR-12 · **See also**: `02-component.md`

## Context

How a device opens an authenticated connection: the challenge answer is bound to the TLS channel
it travels on. Does not cover the unauthenticated sealed-sender connection (no authentication) or
replay protection of messages (#40).

## Diagram

```mermaid
sequenceDiagram
    title sd — Authenticate a device on a TLS connection
    participant NC as Native core (rustls client)
    participant A as Key auth (backend)

    NC->>A: TLS 1.3 handshake, no 0-RTT
    NC->>NC: Check certificate against pins (abort on mismatch)
    A->>A: Read exporter cb on its end of the connection
    NC->>NC: Read exporter cb on its end of the connection
    NC->>A: Request challenge
    A-->>NC: Nonce (single use, short expiry)
    NC->>NC: Sign encoded "huis-clos-auth-v1", nonce, cb with identity key
    NC->>A: Account id, signature
    alt nonce valid and signature verifies with the server's cb
        A->>A: Consume nonce, mark connection authenticated
        A-->>NC: Authenticated
    else expired or reused nonce, bad signature or different cb
        A->>A: Consume nonce
        A-->>NC: Rejected, connection closed
    end
    Note over NC,A: Session ends with the TLS connection — a new connection authenticates again
```

## Notes

- `cb` = `TLS-Exporter("EXPORTER-Channel-Binding", "", 32)` (RFC 9266). A relayed answer carries
  the victim's `cb`, which differs from the one of the attacker's own connection to the server.
- The exporter is read where TLS terminates: the backend process (NFR-9), never a TLS-terminating
  proxy.
- The signed payload uses the length-prefixed encoding of NFR-12.
- The identity key never leaves the device. It signs in the app process (XEdDSA is not offered
  by Android Keystore or the iOS Secure Enclave); Keychain / Keystore protect it at rest.
