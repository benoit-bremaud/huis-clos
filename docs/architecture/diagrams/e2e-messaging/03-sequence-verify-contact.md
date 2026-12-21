# Sequence diagram — e2e-messaging — verify a contact and handle a key change

> **Feature**: issue #61 — [MVP scope](../../../mvp-scope.md)
> **Source specs**: `docs/architecture/specs/security-e2e-threat-model.md` § Key verification
> **Related ADRs**: ADR-0001
> **Realises**: UC2, UC11, NFR-1, NFR-2, NFR-3 · **See also**: `05-state-contact-trust.md`

## Context

Two scenarios of the contact trust lifecycle: in-person verification by QR code, and a send
blocked by an identity key change. Does not cover first contact (pinning on first use) beyond
the state it leaves.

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
    Bob->>BD: Show my QR code
    BD-->>Alice: QR code on screen
    Alice->>AD: Scan Bob's QR code
    AD->>AD: Compare scanned fingerprint with the local one
    alt fingerprints match
        AD->>AD: Mark Bob Verified
        AD-->>Alice: Verified
    else mismatch
        AD-->>Alice: Warning, contact stays as before
    end
```

## Diagram — send blocked by a key change

```mermaid
sequenceDiagram
    title sd — UC11 Review a contact's key change
    actor Alice
    participant AD as Alice's device
    participant K as Key directory

    AD->>K: GET Bob's pre-key bundle (new session needed)
    K-->>AD: Bundle with an identity key different from the pinned one
    AD->>AD: Mark Bob KeyChanged, block sending to Bob in 1-1 and circles
    Alice->>AD: Send message to Bob
    AD-->>Alice: Blocked, Bob's safety number changed
    alt Alice verifies the new safety number
        AD->>AD: Pin new key, mark Bob Verified
    else Alice acknowledges the change
        AD->>AD: Pin new key, mark Bob Unverified
    end
    AD-->>Alice: Message can be sent
```

## Notes

- The key change is also detected from a circle LeafNode (`03-sequence-add-circle-member.md`);
  the review path is the same.
- A blocked message is never sent without the user's action (NFR-3).
- The safety number is a libsignal displayable fingerprint (60 digits) with a scannable QR form;
  reading the 60 digits over a separate channel is the alternative to scanning.
