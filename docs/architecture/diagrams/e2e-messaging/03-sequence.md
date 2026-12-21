# Sequence diagram — e2e-messaging — 1-1 message and circle post

> **Feature**: issue #37 — [MVP scope](../../../mvp-scope.md)

## Context

Happy paths for *Send an encrypted message* (Signal, sealed sender) and *Publish an encrypted
post* (MLS). Error paths (exhausted pre-keys, MLS epoch conflicts) are left to later diagrams.

## Diagram — 1-1 message

```mermaid
sequenceDiagram
    actor Alice
    participant AD as Alice's device
    participant K as Key directory
    participant R as Sealed-sender relay
    participant BD as Bob's device
    actor Bob

    Alice->>AD: Write message to Bob
    alt no session yet
        AD->>K: GET Bob's pre-key bundle
        K-->>AD: identity key, signed EC pre-key, signed Kyber pre-key, one-time pre-key
        AD->>AD: Verify pre-key signatures (abort on failure)
        AD->>AD: Compare identity key with the pinned one (key change blocks, see 03-sequence-verify-contact)
        AD->>AD: PQXDH → session
    end
    AD->>AD: Double Ratchet encrypt + pad to bucket
    AD->>AD: Seal sender identity and cached sender certificate inside envelope
    AD->>R: POST envelope (recipient = Bob, delivery token) over the unauthenticated connection
    R-->>AD: 202 Accepted
    BD->>R: Fetch queued envelopes
    R-->>BD: envelope
    BD->>BD: Unseal sender, check sender certificate against relay timestamp, decrypt, unpad
    BD->>R: ACK (relay deletes envelope)
    Bob->>BD: Read conversation
```

## Diagram — circle post

```mermaid
sequenceDiagram
    actor Alice
    participant AD as Alice's device
    participant DS as MLS Delivery Service
    participant MD as Members' devices

    Alice->>AD: Publish post to circle
    AD->>AD: MLS encrypt (current epoch) + pad
    AD->>DS: POST application message (group id, epoch)
    DS->>DS: Check epoch ordering (Commits: validate added or updated leaves first)
    DS->>MD: Fan-out to current members (WebSocket)
    MD->>MD: MLS decrypt with epoch secret
```

## Notes

- The delivery token authorises the send without revealing the sender (Signal-style
  unidentified delivery).
- Removing a member creates a new MLS epoch: removed members cannot decrypt later posts.
- The sealed-sender POST uses a TLS connection separate from the authenticated one (ADR-0003);
  fetching envelopes and posting to a circle use the authenticated connection
  (`03-sequence-authenticate.md`, #61).
- The sender certificate is fetched over the authenticated connection, cached and renewed before
  expiry; a certificate that fails, or whose key differs from the sender's identity key, drops
  the message (spec NFR-14).
