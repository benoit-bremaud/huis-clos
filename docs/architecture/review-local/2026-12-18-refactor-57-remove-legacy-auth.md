# Local review — huis-clos (branch diff main...HEAD)

Pre-push review of the removal of the legacy password and JWT authentication (#57).

- Date: 2026-12-18
- Commit: 6219952 (round 1), fixes in the next commit (round 2)
- Scope: branch diff `main...HEAD` (`refactor/57-remove-legacy-auth`)
- Checks run: adversarial (fresh reviewer, 2 rounds) · design · docs · tests · security · correctness
- Verdict: fix Must Have first (done in the fix commit) · Must 1 · Should 9 · Nice 4

## Adversarial review
- Round 1 on `6219952`: Must 1 · Should 6 · Nice 2 · unverified 2 · Push gate: closed
- Round 2 on `9953a05`: 5 fixed · 1 fixed pending the PR body (`Closes #63`) · 1 resolved (owner approval) · 1 partially fixed, raised to Must (`!` format missing at `AGENT.md:262, 542-543`, `README.md:54`) · Push gate: closed
- Round 3 on `5972be6`: round-2 Must fixed · new Must 0 · **Push gate: open**
- Optional second review (owner's own account): not run (never a gate step)

## Pre-merge gate (head SHA 6219952 + fixes)
| Step | Result |
|---|---|
| 0 CI mirror | `quality-gate.yml` → `pnpm install / typecheck / lint / test / build` ✅ locally (pnpm 9.0.0; node 22 locally vs 20 in CI) · `secret-scan.yml` → gitleaks 8.30.1 ✅ · `validate-*` → regex checked by hand ✅ |
| 1 Tests | ✅ 1 unit (backend `HealthController`); mobile and shared have no tests (#41, #43–#48) |
| 2 Coverage | backend 100 % of collected files (modules and `main.ts` excluded by config) · mobile and shared 0 % (no tests) · docs ⏸ deferred to the pre-merge run (`--push`) |
| 3 SonarQube | ✅ `QUALITY GATE STATUS: PASSED` (project `huis-clos`, scan on 6219952) |
| 4 Secrets | ✅ gitleaks clean (`main..HEAD` and `--all`) · only `.env.example` tracked (placeholders) · diff read: nothing sensitive |
| 5 E2E/smoke | ⏸ deferred to the pre-merge run (`--push`); no E2E suite exists. The adversarial reviewer booted the backend: `GET /api/health` 200, `/api/auth/login` and `/api/profile/1` 404; `expo export` builds the mobile bundle |
- Gate: `--push`: **pre-push green** — no `justfile` (#58), steps 1, 2 and 4 run by hand; doc coverage and E2E deferred (never GREEN)

## 🔴 Must Have
- `AGENT.md:405`, `CONTRIBUTING.md:302` `[adversarial|docs|design]` · The non-negotiable security rule still required JWT access and refresh tokens, contradicting the removal · Replaced with the Phase 1 nonce-signature rule — fixed

## 🟡 Should Have
- `.github/ISSUE_TEMPLATE/issue-body-*.md`, `issue-epic-body.md`, `issue-4-body.md` `[adversarial|docs|security]` · Issue bodies describing the deleted code · Deleted — fixed
- `docs/architecture/clean-solid.md:1` `[adversarial|docs|design]` · Examples built on the removed auth (bcrypt, JWT, `User`, `AuthTokens`) · Banner added; rewrite and dependency rule in #60 — fixed (banner), rest routed to #60
- `sonar-project.properties:3` `[adversarial|tests]` · Comment did not reflect the test situation · Updated — fixed
- `AGENT.md` §3.3, `CONTRIBUTING.md`, validator echo strings `[adversarial]` · Format docs did not show `type(scope)!: subject` · Documented — fixed
- `PROJECT_LOG.md` / #63 `[adversarial]` · axios removal makes #63 moot but nothing closed it · PR body says `Closes #63` — fixed
- `apps/mobile/package.json` `[design]` · `@react-navigation/*` unused directly (expo-router ships them) · Removed, build re-run green — fixed
- `apps/mobile/src/app/index.tsx:9` `[design]` · Inline style object · `StyleSheet.create` — fixed
- `apps/backend/src/modules/health/health.controller.ts` `[tests]` · Only remaining backend behaviour untested · `health.controller.spec.ts` added — fixed
- `.husky/commit-msg`, `.github/workflows/validate-*.yml` `[design|security]` · Format check copied three times; workflows interpolate PR title and commits into `run:` (pre-existing) · Routed to #58 (local gate replaces the workflows)

## 🔵 Nice to Have
- `apps/backend/src/main.ts:11` `[security|design]` · CORS `credentials: true` with no credentialed flow left · Removed — fixed
- `apps/mobile/src/types/expo-env.d.ts` `[adversarial]` · Unused `EXPO_PUBLIC_API_URL` / `apiUrl` typings · Removed — fixed
- `README.md:18-19`, `AGENT.md:19-20` `[adversarial|docs|design]` · Redis and Socket.io listed as present · Marked as planned — fixed
- `tsconfig.base.json:14` `[adversarial]` · `noEmit` makes `nest build` write no `dist/` (pre-existing) · Filed as #64

## ⚪ Disagree / Intentional
- `.github/workflows/validate-*.yml` `[adversarial]` · "CI changed without owner approval" · The owner chose option A (accept `!` in all three validators) before the commit
- `packages/shared/src/index.ts` `[design]` · Empty package kept · Phase 1 key-auth contract will live there; aliases already wired
- `apps/mobile/src/app/*.tsx` default exports `[design]` · expo-router route files must default-export

## Per-dimension summary
- Adversarial: one stale security rule (Must), stale docs and templates; backend boot and lockfile verified.
- Design: clean deletion; dead deps and inline style fixed; validator duplication and `clean-solid.md` routed to #58 and #60.
- Docs: edited docs accurate; unedited docs carried the removed design, now fixed or bannered.
- Tests: suite was empty after the deletion; one health test restores a real backend test.
- Security: no secrets; CORS tightened; workflow script injection pre-existing, routed to #58.
- Correctness: no dangling import, lockfile consistent, regex correct.
