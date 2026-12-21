# ADR-0005 — Assign random, immutable account ids

- **Status**: accepted
- **Date**: 2026-12-21
- **Issue**: #61
- **Spec**: `docs/architecture/specs/security-e2e-threat-model.md` § Accounts and signed payloads

## Context

Safety numbers, MLS credentials, signed payloads and the contact trust state all name an account
by its id, which `mvp-scope.md` did not define (only "public identity key + random handle").

## Decision drivers

- Security (weight 35)
- Privacy (25)
- Simplicity (25)
- Fixed-length encoding (15)

## Options considered

| Option | Security | Privacy | Simplicity | Fixed length | Total /500 |
|---|---|---|---|---|---|
| A — 16 random bytes assigned by the server at registration, never changed | 3 | 5 | 5 | 5 | **430** |
| B — Truncated hash of the identity key: a new key is a new account | 5 | 4 | 2 | 5 | 400 |
| C — 16 random bytes chosen by the device | 3 | 5 | 4 | 5 | 405 |

- B would move the trust model from "key changed for an account" to "handle now points to
  another account": a redesign for the same protection as ADR-0001 decision 2.
- C needs a collision and squatting check on the server for no gain.
- Sensitivity: with security 50, privacy 20, simplicity 15, fixed length 15, B wins (435 against
  A 400).

## Decision

Option A, chosen by the owner on 2026-12-21. The directory maps each account id to exactly one
identity key for the life of the account; losing or reinstalling the device loses the account,
and a new registration gets a new id.

## Consequences

- In the MVP no legitimate event changes the identity key of an account id, which justifies
  ADR-0001 decision 2.
- The id is 16 fixed bytes in every signed payload (spec NFR-12).
- Multi-device and backup (post-MVP) must revisit this mapping.
