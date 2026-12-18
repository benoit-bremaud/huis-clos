# Local review — huis-clos (fix/66-upgrade-vulnerable-dependencies)

Pre-push review of the dependency upgrades that fix the osv-scanner advisories of #66.

- Date: 2026-12-18
- Commit: ef15cae (round 2), 9fc206b (round 1)
- Scope: branch diff `origin/main...HEAD`
- Checks run: adversarial (fresh reviewer, 2 rounds) · docs · Android runtime smoke; design and
  tests skipped (no source code in the diff, only `app.config.ts` keys), security covered by the
  adversarial reviewer, osv-scanner, Semgrep and gitleaks
- Verdict: ship as-is · Must 0 · Should 0 open · Nice 0 open

## Adversarial review (#236)

- Round 1 on `9fc206b`: Must 0 · Should 6 · Nice 5 · unverified 2 · Push gate: open
- Round 2 on `ef15cae`: 9 fixed (S1 documented per advisory by owner decision) · 1 deferred (S5,
  #71) · 1 intentional (N2) · new Must 0 · **Push gate: open**
- Optional second review (owner's own account): not run (never a gate step)

## Pre-merge gate (head SHA ef15cae)

| Step | Result |
|---|---|
| 1 Tests | ✅ backend 1 suite · mobile (#44) and shared (#47) have no suite yet · ✅ `expo start --android` smoke on the `bb_pixel` emulator (Android 14, Expo Go 58.0.7): French home screen |
| 2 Coverage | backend 100 % stmts / 100 % branches / 100 % funcs / 100 % lines (floor 80) · docs ⏸ deferred to the pre-merge run (#68) |
| 3 SonarQube | ⏸ deferred to the pre-merge run (`--push`) |
| 4 Secrets | ✅ gitleaks clean (41 commits) · no tracked .env · diff read: nothing sensitive |
| 5 E2E/smoke | ⏸ deferred to the pre-merge run (`--push`), no suite yet (#67) |

- Gate: `--push`: **pre-push green** — `just check` passed on `ef15cae` (osv-scanner: 1 waived
  advisory, 0 open), SonarQube, doc coverage and E2E deferred

## 🔴 Must Have

_None._

## 🟡 Should Have

- `apps/mobile/package.json` `[adversarial]` · `expo-module-scripts` is unused except as the
  hoisted source of ESLint and of `@babel/cli` (glob 7.2.3) · deferred to #71.

## 🔵 Nice to Have

_None open._ Applied: dead `web` block removed, `@types/node` 22, waiver range written
`glob < 14.0.6`, TOML header reworded, comment on `platforms`.

## ⚪ Disagree / Intentional

- `apps/mobile/package.json` `[adversarial]` · `expo ~58.1.4` and `expo-router ~58.1.1` asked by
  `expo install --check` · not published on the registry this machine uses (E404).
- `PROJECT_LOG.md` `[docs]` · the #58 backfill (merge SHA, SonarQube gate) sits in the #66 entry ·
  the owner's brief asked for it there.
- `osv-scanner.toml` `[adversarial]` · `IgnoredVulns` kept over `PackageOverrides` · owner MCDA
  370/500 over 360, documented per advisory in the reason and CONTRIBUTING.

## Per-dimension summary

- Adversarial: osv claims reproduced (285 → 1), backend booted on NestJS 11, overrides exercised;
  gate open after 2 rounds. · Docs: no stale version or policy text outside dated entries. ·
  Security: no secrets, no new runtime surface. · Out of scope, pre-existing: `noEmit` makes
  `nest build` a no-op (#64), missing assets (#72).
