# ADR-0001 — Accept trust on first use with a blocking key change

- **Status**: accepted
- **Date**: 2026-12-21
- **Issue**: #61
- **Spec**: `docs/architecture/specs/security-e2e-threat-model.md` § Key verification

## Context

Huis Clos has no key transparency: the key directory can serve a substituted identity key the
first time a device looks up an account. The MVP must decide how much it relies on users
verifying safety numbers.

## Decision drivers

- Security against a malicious directory (weight 35)
- Usability and adoption (25)
- MVP implementation cost (25)
- Privacy: no new metadata for the server (15)

## Options considered

| Option | Security | Usability | Cost | Privacy | Total /500 |
|---|---|---|---|---|---|
| A — TOFU, blocking key change, verification prompt; risk accepted | 2 | 5 | 5 | 5 | **395** |
| B — Mandatory QR or safety-number verification before the first message | 5 | 1 | 4 | 5 | 375 |
| C — Key transparency log in the MVP | 4 | 5 | 1 | 3 | 335 |

- A: detects later substitutions, not one at first contact.
- B: safe only if users actually meet or use a second channel; most would not.
- C: detects rather than prevents, needs auditors, and lookups in the log leak who looks up whom.
- Sensitivity: with security at 50 (usability 20, cost 15), B wins (405 against A 350).

## Decision

Option A, chosen by the owner on 2026-12-21. The first identity key seen is pinned as
*Unverified*; a different key blocks sending until the user acknowledges or verifies it;
the app prompts verification at first contact and at circle invite.

## Consequences

- RISK-1 (first-contact substitution) is accepted and listed in the spec.
- The contact trust state machine (`05-state-contact-trust.md`) is a Phase 1 requirement.
- Key transparency stays a post-MVP study.
