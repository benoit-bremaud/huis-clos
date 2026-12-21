# State diagram — e2e-messaging — contact trust

> **Feature**: issue #61 — [MVP scope](../../../mvp-scope.md)
> **Source specs**: `docs/architecture/specs/security-e2e-threat-model.md` § Trust on first use
> **Related ADRs**: ADR-0001
> **Realises**: NFR-1, NFR-2, NFR-3, NFR-13 · **See also**: `03-sequence-verify-contact.md`

## Context

Trust state of one contact record on one device: the identity key pinned for an account id and
how far the user checked it. Does not cover account deletion or multi-device (post-MVP).

## Diagram

```mermaid
---
title: stm — Contact trust
---
stateDiagram-v2
    [*] --> Unverified: key learned from the server
    [*] --> Verified: contact-card QR scanned in person
    Unverified --> Verified: safety number matches
    Verified --> KeyChanged: server presents a different key / wasVerified = true
    Unverified --> KeyChanged: server presents a different key / wasVerified = false
    KeyChanged --> KeyChanged: another different key
    KeyChanged --> Verified: new safety number matches / pin new key
    Verified --> [*]: contact deleted
    Unverified --> [*]: contact deleted
    KeyChanged --> [*]: contact deleted

    note right of KeyChanged
        Sending blocked in 1-1 and in every shared circle.
        Incoming messages kept, not displayed.
        Stronger warning when wasVerified.
    end note
```

## Notes

- The record is created by the event that first gives the device the account's identity key;
  the two initial transitions carry that event, a deliberate deviation from UML 2.5, where the
  initial transition has no trigger, to keep the creation sources visible.
- *Server presents a different key* comes from a pre-key bundle, an incoming message (NFR-13) or
  a circle LeafNode with a valid binding (NFR-5). A contact-card QR with a different key is
  rejected and changes nothing.
- A safety-number mismatch, in any state, warns the user and changes nothing.
- There is no *acknowledge* transition: in the MVP an account id never legitimately changes key
  (ADR-0001 decision 2).
