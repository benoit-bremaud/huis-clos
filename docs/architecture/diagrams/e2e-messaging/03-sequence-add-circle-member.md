# Sequence diagram — e2e-messaging — add a circle member with identity binding

> **Feature**: issue #61 — [MVP scope](../../../mvp-scope.md)
> **Source specs**: `docs/architecture/specs/security-e2e-threat-model.md` § MLS credential bound to the identity key
> **Related ADRs**: ADR-0001, ADR-0002
> **Realises**: UC7, NFR-4, NFR-5 · **See also**: `03-sequence-verify-contact.md`

## Context

Where each device checks that an MLS member's signature key is bound to the identity key it
knows for that account. Does not cover epoch conflicts or member removal.

## Diagram

```mermaid
sequenceDiagram
    title sd — UC7 Invite a member to a circle
    actor Owner as Circle owner
    participant OD as Owner's device
    participant K as Key directory
    participant DS as MLS Delivery Service
    participant MD as Members' devices
    participant ID as Invitee's device

    Owner->>OD: Invite Carol
    OD->>K: GET Carol's KeyPackage
    K-->>OD: KeyPackage with identity binding
    OD->>OD: Verify binding signature, compare Carol's identity key
    alt binding fails
        OD-->>Owner: Rejected, invite aborted
    else identity key differs from contact record
        OD->>OD: Mark Carol KeyChanged
        OD-->>Owner: Carol's key changed, verify first (UC11), invite aborted
    else binding valid, key matches or Carol unknown
        OD->>OD: Record Carol's key as Unverified if unknown
        OD-->>Owner: Carol's trust state, verify prompt if Unverified (UC2)
        OD->>DS: Commit (Add Carol) + Welcome
        DS->>MD: Commit
        MD->>MD: Check Carol's binding (failure: leave circle with error)
        MD->>MD: Record Carol's key on first sight, or mark KeyChanged if different
        DS->>ID: Welcome
        ID->>ID: Check every member's binding (failure: reject Welcome)
        ID->>ID: Record identity keys on first sight
    end
```

## Notes

- Binding = XEdDSA signature by the identity key over the length-prefixed encoding of
  `huis-clos-mls-binding-v1`, the account id, the MLS signature public key and the ciphersuite
  (NFR-4, NFR-12).
- A failed binding rejects the message. A valid binding with a different identity key is
  accepted into the group state and moves that contact to *KeyChanged*, which blocks posting to
  the circle until verified (NFR-3, NFR-5). Members never diverge on the group state.
- The Delivery Service cannot add a member: only a member's signed Commit can, and every device
  checks the binding of the added leaf.
