# ADR-0002 — Bind MLS credentials to the Signal identity key

- **Status**: accepted
- **Date**: 2026-12-21
- **Issue**: #61
- **Spec**: `docs/architecture/specs/security-e2e-threat-model.md` § MLS credential bound to the identity key

## Context

Circles use MLS (OpenMLS), 1-1 chats use Signal (libsignal). If an MLS member's signature key is
not tied to the identity key the user verified, the directory can substitute a KeyPackage and
join a circle in someone's name, and safety-number verification protects nothing in circles.

## Decision drivers

- Security: a substituted MLS key must be detected (weight 40)
- Feasibility with libsignal and OpenMLS (30)
- Key hygiene: no key reused across protocols (20)
- Simplicity (10)

## Options considered

| Option | Security | Feasibility | Hygiene | Simplicity | Total /500 |
|---|---|---|---|---|---|
| A — Reuse the Signal identity key as the MLS signature key | 5 | 1 | 1 | 5 | 300 |
| B — Per-device Ed25519 MLS key, bound by an identity-key signature in a LeafNode extension, checked by every member | 5 | 4 | 5 | 3 | **450** |
| C — MLS key published in the directory, no signed binding | 1 | 5 | 5 | 5 | 340 |

- A: the Signal identity key is Curve25519 with XEdDSA signatures, which no MLS ciphersuite uses;
  it also reuses one key in two protocols.
- C: trusts the directory, the attacker of this threat model.
- Sensitivity: with security 55, feasibility 20, hygiene 15, simplicity 10, B stays first (460
  against A 360 and C 280).

## Decision

Option B, chosen by the owner on 2026-12-21. Each LeafNode carries a `BasicCredential` holding
the account id and an identity-binding extension (RFC 9420 private-use range): the identity
public key and its XEdDSA signature over the length-prefixed encoding (spec NFR-12) of
`huis-clos-mls-binding-v1`, the account id, the MLS signature public key and the ciphersuite.
A LeafNode is valid only if the binding verifies and its identity key is the one the key
directory serves for that account id (ADR-0001 decision 4): the binding alone proves possession
of a key, not that it belongs to the account. An invalid LeafNode is rejected; a valid one whose
identity key differs from the contact record is accepted into the group state and is a key
change (ADR-0001), which blocks posting to the circle.

## Follow-up decision — Commit carrying an invalid leaf

Review found that members rejecting an already ordered Commit stay stuck on the old epoch, and
that per-member directory lookups let a server split a circle.

Drivers: group robustness (35), consistency between members (25), privacy (20), cost (20).

| Option | Robustness | Consistency | Privacy | Cost | Total /500 |
|---|---|---|---|---|---|
| A — The Delivery Service checks leaves before ordering (handshakes as `PublicMessage`); members check again and leave with an error if a server cheats | 5 | 5 | 4 | 4 | **460** |
| B — Members reject; the circle owner removes the member with a replacement Commit at the same epoch | 3 | 3 | 5 | 2 | 320 |
| C — Accept and document the divergence | 1 | 1 | 5 | 5 | 260 |

- A: the Delivery Service sees the LeafNodes of handshakes, i.e. public keys and account ids of
  members it already knows.
- Sensitivity: with privacy 40, robustness 25, consistency 20, cost 15, A still wins (445 against
  B 365 and C 320).

Option A, chosen by the owner on 2026-12-21 (spec NFR-15).

## Consequences

- The identity-binding extension needs a private-use extension type in OpenMLS and a check in
  the native core before any LeafNode is accepted.
- Circle membership inherits the contact trust states: a member with a changed key blocks
  posting to that circle until reviewed.
