# Local review — huis-clos (docs/61-key-verification-metadata-tls)

- Date: 2026-12-21
- Commit: 3ccc17f
- Scope: branch diff `origin/main...HEAD` (a08df74..3ccc17f), docs only
- Checks run: adversarial (fresh reviewer, 5 rounds) · docs · secrets · L1 `just check`. Design,
  tests and correctness: not applicable (no code in the diff); security covered by the
  adversarial rounds on the specification itself.
- Verdict: ship as-is · Must 0 · Should 0 · Nice 1

## Adversarial review (#236)

- Round 1 on `280529f`: Must 4 · Should 10 · Nice 6 · unverified 2 · Push gate: closed
- Round 2 on `2b7ca93`: 19 fixed · 1 deferred by the owner (#74) · new Must 1 (forged lock-out) ·
  Push gate: closed
- Round 3 on `aa8182b`: all fixed · new Must 1 (sender-certificate expiry) · Push gate: closed
- Round 4 on `7b7d32e`: all fixed · new Must 1 (certificate issuer named twice) · Push gate: closed
- Round 5 on `3ccc17f`: all fixed · new Must 0 · **Push gate: open**
- Owner decisions taken during the review (MCDA, 2026-12-21): only verification leaves
  *KeyChanged* (450/500); incoming messages from a changed key kept hidden (420); account id
  random and server-assigned (430, ADR-0005); only the server attests a key change (435);
  Delivery Service validates leaves before ordering (460).
- Optional second review (owner's own account): not run (never a gate step)

## Pre-merge gate (head SHA 3ccc17f)

| Step | Result |
|---|---|
| 1 Tests | ✅ `just check` exit 0: backend 1 suite, 1 test; mobile (#44) and shared (#47) have no suite yet |
| 2 Coverage | backend 100 % statements (6/6) · docs ⏸ deferred to the pre-merge run (`--push`, #68) |
| 3 SonarQube | ⏸ deferred to the pre-merge run (`--push`) |
| 4 Secrets | ✅ gitleaks clean (`origin/main..HEAD`) · only `.env.example` tracked · diff read: nothing sensitive |
| 5 E2E/smoke | ⏸ deferred to the pre-merge run (`--push`, #67) |

- Gate: `--push`: **pre-push green** — `just check` passed on 3ccc17f, SonarQube, doc coverage and
  E2E deferred.

## 🔴 Must Have

_None._

## 🟡 Should Have

_None._

## 🔵 Nice to Have

- `docs/architecture/specs/security-e2e-threat-model.md:106-107` `[adversarial]` · NFR-5 has the
  circle owner remove the leaf of an invitee whose Welcome was rejected, without saying how the
  owner learns of it · add "the invitee reports the rejection to the circle owner" when the
  circle flows are specified (#49).

## ⚪ Disagree / Intentional

- `docs/architecture/diagrams/e2e-messaging/03-sequence-*.md` `[adversarial]` · new sequences
  keep the repository's `03` slot instead of `02` · owner-validated plan, rename tracked in #74.
- `docs/architecture/` `[adversarial]` · no traceability-matrix rows for UC11, NFR-1 to NFR-15 ·
  tracked in #75.
- `lefthook.yml` `[adversarial]` · the pre-commit typos job did not run in the worktree ·
  tracked in #76.
- Long table rows and a few long lines `[adversarial]` · cosmetic, no line-length check in the
  gate.

## Per-dimension summary

- Adversarial: 5 rounds, push gate open; the spec is now consistent across spec, ADRs, diagrams,
  mvp-scope and glossary.
- Docs: round-1 audit findings (PROJECT_LOG entry, Android floor wording, stale stack lines)
  fixed.
- Secrets: clean.
