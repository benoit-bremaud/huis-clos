# State diagram — e2e-messaging — contact trust

> **Feature**: issue #61 — [MVP scope](../../../mvp-scope.md)
> **Source specs**: `docs/architecture/specs/security-e2e-threat-model.md` § Trust on first use
> **Related ADRs**: ADR-0001
> **Realises**: NFR-1, NFR-2, NFR-3, NFR-13, NFR-14 · **See also**: `03-sequence-verify-contact.md`

## Context

Trust state of one contact record on one device: the identity key pinned for an account id and
how far the user checked it. Does not cover account deletion or multi-device (post-MVP).

## Diagram

```mermaid
---
title: stm — Contact trust
---
stateDiagram-v2
    [*] --> Unverified: server-attested key learned
    [*] --> Verified: contact card scanned in person
    Unverified --> Verified: safety number matches
    Unverified --> Verified: contact card scanned in person / pin card key, warn
    Verified --> KeyChanged: server attests a different key / wasVerified = true
    Unverified --> KeyChanged: server attests a different key / wasVerified = false
    KeyChanged --> KeyChanged: another different key / keep latest presented key
    KeyChanged --> Verified: presented key's safety number matches / pin it
    KeyChanged --> Verified: pinned key's safety number matches [wasVerified] / discard presented key
    KeyChanged --> Unverified: pinned key's safety number matches [not wasVerified] / discard presented key
    KeyChanged --> Verified: contact card scanned in person / pin card key, warn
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
- *Server attests a different key* comes from the key directory (pre-key bundle, KeyPackage,
  circle member lookup) or a valid sender certificate (NFR-14). A key that only a message sender
  or a circle member claims, without the server's attestation, is rejected and changes nothing.
- Discarding the presented key deletes the messages kept under it. A server that keeps serving
  that key moves the contact back to *KeyChanged* on the next presentation.
- A safety-number mismatch, in any state, warns the user and changes nothing. A contact card that
  differs from a *Verified* pin is rejected with a warning.
- There is no *acknowledge* transition: in the MVP an account id never legitimately changes key
  (ADR-0001 decision 2).
