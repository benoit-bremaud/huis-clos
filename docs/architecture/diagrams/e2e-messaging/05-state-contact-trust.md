# State diagram — e2e-messaging — contact trust

> **Feature**: issue #61 — [MVP scope](../../../mvp-scope.md)
> **Source specs**: `docs/architecture/specs/security-e2e-threat-model.md` § Trust on first use
> **Related ADRs**: ADR-0001, ADR-0002
> **Realises**: NFR-2, NFR-3 · **See also**: `03-sequence-verify-contact.md`

## Context

Trust state of one contact record on one device: the identity key pinned for an account and how
far the user checked it. Does not cover account deletion or multi-device (post-MVP).

## Diagram

```mermaid
---
title: stm — Contact trust
---
stateDiagram-v2
    [*] --> Unverified: first identity key seen / pin key
    Unverified --> Verified: safety number matches
    Verified --> KeyChanged: different identity key seen
    Unverified --> KeyChanged: different identity key seen
    KeyChanged --> Unverified: user acknowledges / pin new key
    KeyChanged --> Verified: new safety number matches / pin new key
    Verified --> [*]: contact deleted
    Unverified --> [*]: contact deleted
    KeyChanged --> [*]: contact deleted

    note right of KeyChanged
        Sending blocked in 1-1
        and in every shared circle
    end note
```

## Notes

- *Different identity key seen* comes from a pre-key bundle, a scanned QR code or a circle
  LeafNode; *first identity key seen* from the same sources.
- A safety-number mismatch while *Unverified* leaves the state unchanged and warns the user.
- From *Verified*, the key-change warning is stronger than from *Unverified* (NFR-3).
