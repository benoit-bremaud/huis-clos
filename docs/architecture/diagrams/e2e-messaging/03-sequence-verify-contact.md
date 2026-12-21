# Sequence diagram — e2e-messaging — verify a contact and handle a key change

> **Feature**: issue #61 — [MVP scope](../../../mvp-scope.md)
> **Source specs**: `docs/architecture/specs/security-e2e-threat-model.md` § Key verification
> **Related ADRs**: ADR-0001
> **Realises**: UC2, UC11, NFR-1, NFR-3, NFR-13 · **See also**: `05-state-contact-trust.md`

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
        S-->>AD: Envelope whose sender identity key differs from the pinned one
        AD->>AD: Decrypt and keep the message hidden
    end
    AD->>AD: Mark Bob KeyChanged, block sending to Bob in 1-1 and circles
    Alice->>AD: Send message to Bob
    AD-->>Alice: Blocked, Bob's safety number changed, verify to continue
    Alice->>AD: Verify Bob's new safety number (UC2)
    alt fingerprints match
        AD->>AD: Pin new key, mark Bob Verified, show kept messages
        AD-->>Alice: Bob verified, send the held message?
        Alice->>AD: Send
    else mismatch or Alice deletes Bob
        AD-->>Alice: Bob stays KeyChanged, or is deleted with his kept messages
    end
```

## Notes

- The key change is also detected from a circle LeafNode (`03-sequence-add-circle-member.md`);
  the review path is the same.
- There is no "acknowledge" path: only verification leaves *KeyChanged* (ADR-0001 decision 2).
- A held message goes out only after a new user action (NFR-3).
- The safety number is a libsignal displayable fingerprint (60 digits) with a scannable QR form;
  reading the 60 digits over a separate channel is the alternative to scanning.
