# Sequence diagram — e2e-messaging — verify a contact and handle a key change

> **Feature**: issue #61 — [MVP scope](../../../mvp-scope.md)
> **Source specs**: `docs/architecture/specs/security-e2e-threat-model.md` § Key verification
> **Related ADRs**: ADR-0001
> **Realises**: UC2, UC11, NFR-1, NFR-3, NFR-13, NFR-14 · **See also**: `05-state-contact-trust.md`

## Context

Two scenarios of the contact trust lifecycle: in-person verification with the safety-number QR
code, and a key change detected by the device. Does not cover adding a contact by contact-card
QR (UC3), which pins the key as *Verified* directly.

## Diagram — verify by QR code

```mermaid
sequenceDiagram
    title sd — UC2 Verify a contact's safety number
    actor Alice
    participant AD as Alice's device
    participant BD as Bob's device
    actor Bob

    Alice->>AD: Open Bob's safety number
    AD->>AD: Compute fingerprint from both identity keys and account ids
    Bob->>BD: Show my safety-number QR code
    BD-->>Alice: QR code on screen
    Alice->>AD: Scan Bob's QR code
    AD->>AD: Compare scanned fingerprint with the local one
    alt fingerprints match
        AD->>AD: Mark Bob Verified
        AD-->>Alice: Verified
    else mismatch
        AD-->>Alice: Warning, trust state unchanged
    end
```

## Diagram — key change

```mermaid
sequenceDiagram
    title sd — UC11 Review a contact's key change
    actor Alice
    participant AD as Alice's device
    participant S as Server (key directory or relay)

    alt new session needed
        AD->>S: GET Bob's pre-key bundle
        S-->>AD: Bundle with an identity key different from the pinned one
    else incoming message
        S-->>AD: Sealed envelope
        AD->>AD: Unseal, check sender certificate (invalid: drop the message)
        AD->>AD: Certified key differs from the pinned one: decrypt, keep message hidden
    end
    AD->>AD: Mark Bob KeyChanged, block sending to Bob in 1-1 and circles
    Alice->>AD: Send message to Bob
    AD-->>Alice: Blocked, Bob's safety number changed, verify to continue
    Alice->>AD: Compare safety numbers with Bob in person (UC2)
    alt presented key's safety number matches
        AD->>AD: Pin presented key, mark Bob Verified, show kept messages
        AD-->>Alice: Bob verified, send the held message?
        Alice->>AD: Send
    else pinned key's safety number matches
        AD->>AD: Discard presented key and its kept messages, restore previous state
        AD-->>Alice: The server presented a false key for Bob
    else neither matches
        AD-->>Alice: Bob stays KeyChanged (or Alice deletes him)
    end
```

## Notes

- The key change is also detected from a circle LeafNode (`03-sequence-add-circle-member.md`);
  the review path is the same.
- There is no "acknowledge" path: only verification leaves *KeyChanged* (ADR-0001 decision 2),
  and only a server-attested key can enter it (decision 4, NFR-14).
- Scanning Bob's contact card in person also leaves *KeyChanged* (pins the card key).
- A held message goes out only after a new user action (NFR-3).
- The safety number is a libsignal displayable fingerprint (60 digits) with a scannable QR form;
  reading the 60 digits over a separate channel is the alternative to scanning.
