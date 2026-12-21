# ADR-0001 — Accept trust on first use with a blocking key change

- **Status**: accepted
- **Date**: 2026-12-21
- **Issue**: #61
- **Spec**: `docs/architecture/specs/security-e2e-threat-model.md` § Key verification

## Context

Huis Clos has no key transparency: the key directory can serve a substituted identity key the
first time a device looks up an account. The MVP must decide how much it relies on users
verifying safety numbers, and what happens when a known contact's key changes.

## Decision 1 — first contact

Drivers: security against a malicious directory (35), usability and adoption (25), MVP
implementation cost (25), privacy: no new metadata for the server (15).

| Option | Security | Usability | Cost | Privacy | Total /500 |
|---|---|---|---|---|---|
| A — TOFU, blocking key change, verification prompt; risk accepted | 2 | 5 | 5 | 5 | **395** |
| B — Mandatory QR or safety-number verification before the first message | 5 | 1 | 4 | 5 | 375 |
| C — Key transparency log in the MVP | 4 | 5 | 1 | 3 | 335 |

- A: detects later substitutions, not one at first contact.
- B: safe only if users actually meet or use a second channel; most would not.
- C: detects rather than prevents, needs auditors, and lookups in the log leak who looks up whom.
- Sensitivity: with security 50, usability 20, cost 15, privacy 15, B wins (405 against A 350).

## Decision 2 — leaving the key-changed state

In the MVP an account id never legitimately gets a new identity key (no multi-device, a
reinstall creates a new account), so a key change is a substitution or a server fault.

Drivers: security against substitution (40), usability (25), consistency with the account
model (20), cost (15).

| Option | Security | Usability | Consistency | Cost | Total /500 |
|---|---|---|---|---|---|
| A — The user may acknowledge the change or verify it | 2 | 5 | 1 | 5 | 300 |
| B — Only a safety-number verification leaves the state (or deleting the contact) | 5 | 3 | 5 | 5 | **450** |
| C — Contact frozen: delete it and add it again (new TOFU) | 4 | 2 | 4 | 4 | 350 |

- Sensitivity: with usability 45, security 20, consistency 20, cost 15, B still wins (410
  against A 360).

## Decision 3 — incoming message signed by a changed key

Drivers: security, no impersonation (40), no message loss (25), usability (20), cost (15).

| Option | Security | No loss | Usability | Cost | Total /500 |
|---|---|---|---|---|---|
| A — Display it with a warning banner | 2 | 5 | 5 | 5 | 380 |
| B — Decrypt and keep it, display it only once the contact is verified again | 5 | 4 | 3 | 4 | **420** |
| C — Reject it | 5 | 1 | 2 | 5 | 340 |

- Sensitivity: with no loss 40, security 25, usability 20, cost 15, A wins (425 against B 405).

## Decision

Decision 1 option A, decision 2 option B, decision 3 option B, chosen by the owner on
2026-12-21. The first identity key seen from the server is pinned as *Unverified* (a contact-card
QR scanned in person pins it as *Verified*). A different key for the same account id moves the
contact to *KeyChanged*: sending is blocked, incoming messages are kept hidden, and only a
safety-number verification (or deleting the contact) leaves the state. The app prompts
verification at first contact and at circle invite.

## Consequences

- RISK-1 (first-contact substitution) is accepted and listed in the spec.
- The contact trust state machine (`05-state-contact-trust.md`) is a Phase 1 requirement.
- A user whose contact changed keys must meet them or compare safety numbers over a separate
  channel to talk again; with no legitimate key change in the MVP, this should be rare.
- Multi-device and encrypted backup (post-MVP) bring legitimate key changes: decision 2 must be
  revisited then. Key transparency stays a post-MVP study.
