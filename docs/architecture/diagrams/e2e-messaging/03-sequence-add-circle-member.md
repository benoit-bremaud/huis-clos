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
    OD->>OD: Verify binding signature and match Carol's identity key
    alt binding fails
        OD-->>Owner: Rejected, invite aborted
    else identity key differs from contact record
        OD-->>Owner: Carol's key changed, review first (UC11)
    else binding valid, key matches
        OD-->>Owner: Carol's trust state, verify prompt if Unverified
        OD->>DS: Commit (Add Carol) + Welcome
        DS->>MD: Commit
        MD->>MD: Verify Carol's binding, record or compare her identity key
        DS->>ID: Welcome
        ID->>ID: Verify every member's binding, record identity keys on first sight
    end
```

## Notes

- Binding = XEdDSA signature by the identity key over `huis-clos-mls-binding-v1`, the account id,
  the MLS signature public key and the ciphersuite (NFR-4).
- A failed binding rejects the message; a valid binding with a different identity key is a key
  change and blocks posting to the circle until reviewed (NFR-3, NFR-5).
- The Delivery Service cannot add a member: only a member's signed Commit can, and every device
  checks the binding of the added leaf.
