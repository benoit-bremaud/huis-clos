# Local review — huis-clos (ci/58-local-just-gate)

Pre-push review (`review-local --push`) of the local CI that replaces GitHub Actions (#58).

- Date: 2026-12-18
- Commit: 2d303a1 (round 1), fixes in 541e078 (round 2)
- Scope: branch diff `origin/main...HEAD`
- Checks run: adversarial (fresh reviewer, 2 rounds) · design · docs · tests · security · correctness
- Verdict: ship (every Must fixed in 541e078) · Must 5 · Should 10 · Nice 6

## Adversarial review (#236)

- Round 1 on `2d303a1`: Must 3 · Should 8 · Nice 5 · unverified 3 · Push gate: closed
- Round 2 on `541e078`: 13 fixed · 0 not fixed · 0 regressed · new Must 0 · **Push gate: open** (1 new Nice: `gh` and `ssh-keygen` prerequisites, applied in the report commit)
- Optional second review (owner's own account): not run (never a gate step)

## Pre-merge gate

| Step | Result |
|---|---|
| 1 Tests | ✅ `just check` exit 0 on `541e078` (deps up to date, wiring 60 checks, backend Jest 1 suite) |
| 2 Coverage | backend 100 % (floor 80, enforced by `coverageThreshold`); mobile and shared exempt (#44, #47) · docs ⏸ no counter yet (#68) |
| 3 SonarQube | ⏸ deferred to the pre-merge run (`just gate`) |
| 4 Secrets | ✅ gitleaks clean on the full history · no tracked `.env` · diff read: nothing sensitive (the L0 test builds its token at run time) |
| 5 E2E/smoke | ⏸ no suite yet (#67); `just gate` prints a WARNING |

- Gate: `--push`: **pre-push green**, `just check` passed; SonarQube, doc coverage and E2E deferred (never GREEN).

## 🔴 Must Have

- `AGENT.md:95-120, 250, 293-306, 340` `[adversarial|docs]` · branch and commit types still listed `style`/`revert`, commands pointed at removed root scripts, hotfix merged directly · aligned with CONTRIBUTING.md, `just` commands, hotfix through `just gate` + `just merge`.
- `.github/PULL_REQUEST_TEMPLATE.md:38` `[adversarial|docs]` · checklist ran the removed `npm run test` · now `mise x -- just check`.
- `justfile` `gate` `[adversarial]` · doc coverage and E2E/smoke silently missing from the gate · `WARNING … not run` lines (local-ci rule 5), issues #68 and #67.
- `scripts/test-local-ci.sh` `[tests|design|adversarial]` · the `test` recipe guards and the attestation (rule 7) were untested, one assertion was a tautology, the L0 secret case did not check why it failed · new throwaway-repo cases: exempt package with a test, missing script, missing threshold, filters passed to pnpm; attestation missing, written, verified, forged; the L0 case expects `leaks found`.
- `justfile` `sonar` `[correctness|design|adversarial]` · the `git archive` export had no `.git`, so SonarQube had no blame and new-code conditions could never fail · scan in place on a clean tree, rewritten lcov files passed through `sonar.javascript.lcov.reportPaths`, recipe `[private]` (gate only).

## 🟡 Should Have

- `scripts/check-conventions.sh:27` `[adversarial|security|correctness]` · an unknown base skipped the commit check with exit 0 · base verified first, `rev-list` outside the loop.
- `scripts/check-conventions.sh:33` `[adversarial|security|correctness]` · any `gh` failure read as "no PR" · `gh pr list --head`, a failure is an error, only an empty result warns.
- `justfile:42` `[adversarial|tests]` · the exemption guard looked only for `src/*.spec|test.ts(x)` · whole package outside `node_modules`, Jest's default `testMatch` shapes (`*.spec.*`, `*.test.*`, `__tests__/`).
- `justfile:51`, `mise.toml` `[adversarial|design]` · `jq` unpinned · `jq = "1.8.2"`, re-locked; `gh` listed as used by `check-conventions.sh` too.
- `justfile:52` `[tests]` · `coverageThreshold` grep matched any mention · anchored to a key.
- `justfile` `check` `[adversarial]` · no lockfile drift check left · new `deps` step, `pnpm install --frozen-lockfile --prefer-offline`.
- `justfile` `test` `[adversarial|design]` · stale `coverage/` of skipped packages reached SonarQube · `test` clears every `coverage/` first.
- `CONTRIBUTING.md:217`, `scripts/test-local-ci.sh:43` `[adversarial]` · "lowercase start" is not enforced; the bad case failed only on its period · rule dropped from the doc, case split; a 100+ character case added.
- `.github/GITHUB_SETTINGS.md:80` `[docs|adversarial]` · auto-assign still suggested GitHub Actions · Probot or by hand.
- `osv-scanner.toml` `[ci-runner|adversarial]` · `ignoreUntil` deprecated · renamed `effectiveUntil` (same semantics, osv-scanner `config.go`).

## 🔵 Nice to Have

- `justfile` `test` `[design]` · two loops and a name repeated from `package.json` · one loop, name read by `jq` (applied).
- `justfile` `security` `[design]` · expiry date hard-coded in the notice · points to the file (applied).
- `scripts/check-conventions.sh` `[design]` · `main` tested twice, `mktemp -d` for one file · one block, `mktemp` (applied).
- `lefthook.yml:8` `[adversarial]` · root `pnpm exec eslint` relies on hoisting · not applied: works today, `eslint` belongs to #30/#31.
- `CONTRIBUTING.md:20` `[adversarial]` · prerequisites lacked `gh` (logged in) and `ssh-keygen`, both needed by `just check` · added.
- `.github/allowed_signers` `[security]` · no `namespaces="local-ci,git"` · not applied: the file must match the shared trust-store format that `attest.sh` reads.

## ⚪ Disagree / Intentional

- `justfile` `no_tests_yet` · NOTICE only, no question · owner MCDA option C 430/500 (PROJECT_LOG.md).
- `osv-scanner.toml` · 223 waived advisories · owner MCDA option D 405/500, expiry 2027-01-31, #66.
- Merge path · one waiver merge for this PR (trust store not on `main` yet) · owner MCDA option A 390/500, skill local-ci § Attestation.
- `scripts/check-conventions.sh:15` · the types list also lives in `check-commit-msg.sh` · two copies, one a verbatim shared script (Rule of Three).
- `scripts/test-local-ci.sh` · restates the steps of `check` · local-ci rule 7 asks to assert the composition.

## Per-dimension summary

- Adversarial: stale docs, silent gate gaps and untested guards; base and `gh` handling; push gate closed in round 1.
- Design: proportionate; the Sonar export and the two-loop exemption were the only over-engineering.
- Docs: AGENT.md and the PR template behind the new commands and types.
- Tests: wiring suite missed the new recipe logic and the attestation.
- Security: no Must; fail-open paths in `check-conventions.sh`.
- Correctness: Sonar without SCM data, fail-open base and `gh`.
