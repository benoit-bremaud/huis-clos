# Project Log — Huis Clos

Chronological audit trail of decisions and milestones, complementing `git log`.

## 2026-12-21 — Security spec: key verification, metadata leaks, TLS binding (#61)

- **Branch** `docs/61-key-verification-metadata-tls`, conception only. Added
  `docs/architecture/specs/security-e2e-threat-model.md` (NFR-1 to NFR-15, RISK-1 to RISK-5),
  ADR-0001 to ADR-0005 (the repository's first ADRs), `glossary.md`, sequences
  `03-sequence-authenticate`, `03-sequence-verify-contact`, `03-sequence-add-circle-member`, state
  `05-state-contact-trust`; updated the use case (UC11), component and 1-1 sequence diagrams,
  `mvp-scope.md`, and the auth and TLS lines of README, AGENT.md and CONTRIBUTING.md.
- **Next brick chosen** (owner MCDA): Phase 1 conception 400/500, over gate completion #64/#67/#68
  295, tooling #70/#71 210 and a new audit 195; order #61, #40, #49.
- **Decisions (owner MCDA)**:
  - ADR-0001: TOFU with a blocking key change and a verification prompt 395/500, over mandatory
    verification 375 and key transparency 335. Leaving *KeyChanged* only by safety-number
    verification 450, over acknowledge 300 and delete-and-re-add 350 (no legitimate key change in
    the MVP). Incoming messages from a changed key kept hidden until verified 420, over a warning
    banner 380 and rejection 340. Only the server attests a key change (key directory or a
    server-signed sender certificate in the sealed envelope; a circle leaf's key must be the
    directory's) 435/500, over directory lookups 350 (they reveal the sender) and a recovery exit
    alone 350; found by the second adversarial round (a sender or circle member could otherwise
    lock a contact out for good). Matching the pinned key's safety number discards a false key.
  - ADR-0002: per-device Ed25519 MLS key bound by an identity-key signature 450/500, over reusing
    the identity key 300 (no XEdDSA MLS ciphersuite) and an unbound directory key 340. The
    Delivery Service validates leaves before ordering a Commit (handshakes as `PublicMessage`)
    460/500, over owner removal by a replacement Commit 320 and accepting divergence 260.
  - ADR-0003: sealed-sender sends over a separate unauthenticated connection 360/500, over
    accepting the correlation 340 (close: flips with protection 30, cost 30) and adding jitter and
    decoys 280. IP and timing correlation stays accepted (RISK-3).
  - ADR-0004: `tls-exporter` (RFC 9266) in the signed auth payload 365/500, over the signed
    connection id 350 and mTLS 300; exporter from a rustls client in the Rust native core 425/500,
    over raising the floor to API 31 395 (Android exposes `exportKeyingMaterial` only from API 31)
    and binding only where supported 300. TLS terminates in the backend process.
  - ADR-0005: account id = 16 random bytes assigned by the server, immutable 430/500, over a
    device-chosen id 405 and a hash of the identity key 400.
- **Consequences**: the Android API 29 floor no longer comes from the platform TLS stack (kept,
  to revisit separately); the app ignores system proxies and user CAs; signed payloads use
  RFC 9420 length-prefixed encoding.
- **Unlogged by #66**: PR #73 squash-merged as `a08df74`.

## 2026-12-18 — Vulnerable dependencies upgraded (#66)

- **Branch** `fix/66-upgrade-vulnerable-dependencies`. osv-scanner without waivers: 285 advisories
  on 77 package versions before, 1 after.
- **Decision (MCDA, upgrade scope)**: NestJS 11 + Expo SDK 58 (450/500) over NestJS 12 + Expo 58
  (310, NestJS 12 is ESM-only and wants TypeScript 6) and in-range refresh + overrides only (210,
  about 94 advisories left, SDK 51 and NestJS 10 out of support).
- **Backend**: NestJS 10 → 11 (`common`, `core`, `platform-express`, `testing`, `cli`,
  `schematics`), `@types/express` 4 → 5 (express 5 underneath).
- **Mobile**: Expo SDK 51 → 58 (React Native 0.88.2, React 19.3, expo-router 58,
  react-native-screens 4.31, plus the expo-router peers `react-native-safe-area-context`,
  `expo-constants`, `expo-linking`, `@expo/metro-runtime`), i18next 23 → 27, react-i18next 14 → 18,
  `@types/react` 19, `expo-module-scripts` 4 → 56; `@types/react-native` dropped (deprecated,
  React Native ships its types). `app.config.ts`: `splash` removed (no longer in `ExpoConfig`, its
  images were never committed) and `platforms: ['ios', 'android']` (`expo export` otherwise needs
  `react-dom` and `react-native-web`).
- **Overrides** (no direct bump fixes them): `glob@>=13 <14` → `^14.0.6`, `minimatch@>=10 <11` →
  `^11.0.8`, and `@react-native-community/cli` → `^21.1.2` (an optional peer of React Native that
  pnpm kept at 13.6.9, the CLI of React Native 0.74, with `fast-xml-parser` 4, from the existing
  `node_modules`; with the override it is no longer installed).
- **Waivers** (`osv-scanner.toml`, 223 → 1 entry): only GHSA-c6wh-w8c3-cv3g remains, glob 7.2.3
  via Jest 29 and `@babel/cli`, fixed only in glob 14 whose API Jest 29 cannot load (Jest 30 still
  uses glob 10); dev tooling on trusted paths. Expiry 2027-06-30 (owner MCDA 410/500, over keeping
  2027-01-31, 300, and forcing glob 14, 240).
- **Left as is**: TypeScript 5.9 and Jest 29, although Expo 58 expects TypeScript ~6.0.3 and Jest
  ~30.5.2 (`expo install --check`): follow-up #70 (Jest 30 still pulls glob 10, so it fixes no
  advisory). The ESLint toolchain still comes only from `expo-module-scripts` hoisting: #71. The
  icon images `app.config.ts` references were never committed: #72.
- **Review fixes (pre-push)**: root `engines.node` `>=22.13.0` (React Native 0.88, Expo 58,
  i18next 27 need Node 22), `react-dom` pinned to `19.3.0` (expo-router's web peers had pulled
  19.3.1), backend `@types/node` 22, the dead `web` block removed from `app.config.ts`. The glob
  waiver stays an `IgnoredVulns` entry, so a new advisory still fails, and its reason says it covers
  this advisory on every glob < 14.0.6 path (owner MCDA 370/500 over a `PackageOverrides` entry
  limited to glob 7.2.3, 360).
- **Runtime smoke** (owner request, no mobile tests yet #44 nor E2E #67): `expo start --android`
  on the `bb_pixel` emulator (Android 14, API 34) with Expo Go 58.0.7 bundles 1313 modules and
  shows the French home screen. Warnings only: the missing `icon.png` (#72) and no `scheme`
  (needed once deep links ship).
- **Unlogged by #58**: PR #69 squash-merged as `564e6dc`; the SonarQube quality gate `huis-clos` was
  applied on 2026-12-18: new-code coverage ≥ 80 %, new duplication ≤ 3 %, 0 new violations, 100 % new
  hotspots reviewed.

## 2026-12-18 — Local CI replaces GitHub Actions (#58)

- **Branch** `ci/58-local-just-gate`. Added `mise.toml` + `mise.lock` (node 22.24.0, pnpm 9.15.9,
  just, lefthook, gitleaks, typos, osv-scanner, Semgrep CE), `justfile` (`setup`, `fast`, `check`,
  `gate`, `merge`, plus `wiring`, `lint`, `typecheck`, `test`, `build`, `security`, `secrets`,
  `conventions`, `sonar`), `lefthook.yml`, `scripts/` (`attest.sh`, `merge-pr.sh`,
  `merge-body.sh`, `check-commit-msg.sh` from skill local-ci; `check-conventions.sh`,
  `test-local-ci.sh`), `.github/allowed_signers`, `_typos.toml`, `osv-scanner.toml`.
- **Removed**: the five workflows (the three `validate-*` interpolated the PR title, branch name and
  commit messages into `run:`), Husky, commitlint and `.commitlintrc.json`, the root `test*`,
  `sonar` and `quality` scripts, the Copilot section of `.github/GITHUB_SETTINGS.md`; the required
  status check is now `gate`. `core.hooksPath` unset (it pointed at `.husky/_`).
- **Commit format, one implementation** (owner MCDA 500/500 over commitlint + script, 260):
  `scripts/check-commit-msg.sh` for the commit-msg hook, every commit of the branch and the PR
  title; types `feat fix docs chore refactor test ci build perf`, open scope, `!` kept.
- **Coverage (#48, config part of #43)**: `--passWithNoTests` removed; backend
  `collectCoverageFrom` on all sources and an 80 % `coverageThreshold`. Packages without tests
  (owner MCDA option C 430/500, over B warn-and-ask 405, D red 375, A write #44 now 360): mobile
  (#44) and shared (#47) are listed in `no_tests_yet`, printed on every run, and `test` fails once
  one of them gains a test file; every other package must have `test:coverage` and a threshold.
- **Dependency advisories** (owner MCDA option D 405/500, over B red until fixed 375, C no scan
  340, A fix now 290): osv-scanner found 223 advisories in 55 packages (9 critical); all are
  waived in `osv-scanner.toml` until 2027-01-31 and fixed in #66; a new one fails `just check`.
- **SonarQube**: `just sonar` (gate only) scans the clean HEAD in place, so SonarQube reads git
  blame for new-code conditions, with the coverage reports of `just test` (paths rewritten from
  package-relative into a temp dir), quality gate waited. Proposed to the owner, not
  applied: a `huis-clos` gate with new-code coverage ≥ 80 %, duplication ≤ 3 %, 0 new violations,
  100 % hotspots reviewed, and overall coverage ≥ 80 % once #41 is done.
- **Gate steps not run yet**: doc coverage (#68) and E2E/smoke on the local prod build (#67);
  `just gate` prints a `WARNING … not run` line for each (skill local-ci rule 5), so every merge
  asks the owner until both land. `just check` also runs a frozen-lockfile install (the deleted
  CI's install refused a lockfile drift).
- **Timings**: `just check` (L1) ≈ 20 s.
- **Merge path** (owner MCDA option A 390/500 over a precursor PR 320): `attest.sh verify` reads
  `allowed_signers` and the hook reads `attest.sh` from `origin/main`, where neither exists yet, so
  this PR runs `just gate` on its head and then merges once under an owner waiver; every later
  brick merges through `mise x -- just merge <n>`.

## 2026-12-18 — Legacy password and JWT auth removed (#57)

- **PR #65** (squash merge), branch `refactor/57-remove-legacy-auth`; also closes #63. Deleted: backend `auth`, `users`, `profile` modules
  (`AppModule` keeps `HealthModule` only); mobile auth feature, `AuthContext`, login, register and
  profile screens, `services/api`; every type in `packages/shared` (the package stays, exporting
  nothing until Phase 1); the `auth`, `profile`, `common` and `errors` i18n keys; `JWT_*` and
  `BCRYPT_ROUNDS` from `.env.example`. The app shows a placeholder home screen.
- **Dependencies dropped**: backend `bcrypt`, `@nestjs/jwt`, `@nestjs/passport`, `passport`,
  `passport-jwt` (and their `@types`), `redis`, `@nestjs/platform-socket.io`, `@nestjs/websockets`;
  mobile `axios`, `@react-native-async-storage/async-storage` and the direct `@react-navigation/*`
  deps (expo-router ships them) (this makes #63 moot).
- **Decision (MCDA, mobile deps)**: drop `axios` and AsyncStorage (445/500) over keeping them
  (260/500): no remaining use, smaller attack surface; Phase 1 keys go to Keychain / Keystore.
- **Docs**: README, `AGENT.md` stack line and `docs/mvp-scope.md` state that the legacy auth is
  removed and key-based identity (Phase 1) replaces it.
- **Review fixes (pre-push)**: the stale JWT security rule in `AGENT.md` / `CONTRIBUTING.md`, the
  now-dead issue bodies (`.github/ISSUE_TEMPLATE/issue-*body*.md`, `issue-4-body.md`), CORS
  `credentials`, the unused `apiUrl` typings and the inline style of the home screen; a
  `HealthController` unit test replaces the deleted `auth.service.spec.ts` as the backend's only test.
- **Validators**: the Husky hook and the two title/commit workflows now accept the `!` breaking-change
  marker (owner MCDA: 435/500 over dropping `!`, 395, and fixing the hook alone, 335). In a
  worktree, `core.hooksPath` runs the main checkout's hooks, so a hook change is only live there
  after merge. Workflow script injection and the duplicated format check go to #58.
- **Gate exception (owner, 2026-12-18)**: merged without `just gate` or attestation (none exists yet,
  #58), with coverage below the floor (backend 100 % of one file, mobile and shared 0 %, #43–#48),
  doc coverage not measured and no E2E suite. Green: tests, lint, typecheck, build, SonarQube
  PASSED, gitleaks clean, adversarial review push gate open after 3 rounds. Owner MCDA: merge now
  390/500 over waiting for #58 350/500. Same precedent as PRs #38, #52 and #54.

## 2026-12-18 — Security and bug audit, backlog reshaped

- **Read-only audit** of the legacy password/JWT auth found five critical defects: profile IDOR,
  hard-coded JWT secret fallback, no refresh-token rotation or revocation, tokens in plain
  AsyncStorage, no rate limiting on `/auth/*`; plus several bugs (profile PUT wipes `username`,
  `parseInt('15m')` expiry, `navigate('Register')` outside expo-router, endless edit spinner).
- **Decision (MCDA, owner)**: "A then B" — B (delete the legacy auth, then build key-based identity)
  410/500, over A (audit-driven fixes first) 385/500 and C (patch in place) 315/500. The project is
  not deployed, so nothing in production breaks.
- **Backlog**: issues #57–#63 created (#57 remove legacy auth, #58 local just gate, #59 AGENTS.md,
  #60 dependency rule and ADRs incl. profile design, #61 security spec, #62 log backfill, #63 axios);
  epic #18 and #22–#28 closed as superseded; #29–#31, #40, #45, #46, #48 retargeted.

## 2026-10-24 — Transport security added to the MVP scope (#53)

- **PR #54 merged** (`a2c1b18`) — `docs(mvp): add a transport-security section to the MVP scope`,
  branch `docs/53-transport-security`. `docs/mvp-scope.md` now requires TLS 1.3 only on every
  client-server connection (REST and WebSocket), certificate pinning with a backup pin, fail-closed
  behaviour on a mismatch, and safety-number comparison at first contact. Accepted residual leaks:
  client IP, traffic timing and size. One Definition of Done line added.
- **Decision (MCDA, Android floor)**: the Codex review of PR #54 noted that Expo 51 apps stay
  installable on Android 6–9, whose platform TLS stack cannot negotiate TLS 1.3. Chosen: require
  Android 10 (API 29) or later (475/500), over embedding Conscrypt (395/500, native dependency and
  extra attack surface) and over allowing TLS 1.2 (385/500, weakens the network-attacker goal).
  `minSdkVersion` 29 is still to be set in `apps/mobile/app.config.ts` when the transport layer ships.
- **Review cycle**: two Codex rounds, both findings fixed and answered inline (Android floor; stale
  local-review report). Copilot never posted a review: the API did not register it as a reviewer,
  and the owner chose to go without it.
- **Gate exception (owner)**: merged with the pre-merge gate red on step 2 (backend coverage 65 %,
  mobile and shared 0 %, floor 80 %, tracked in #43–#48), documentation coverage not measured and
  the QA pass not run. Rationale: docs-only diff, no runtime impact. CI fully green, SonarQube
  passed, gitleaks clean. Same precedent as PR #38 and PR #52.

## 2026-10-16 — SonarQube analysis set up (#42)

- **PR #52 merged** (`5d517a0`) — `ci(sonar): add self-hosted SonarQube analysis`, branch
  `ci/42-sonarqube-quality-gate`.
- **Decision**: self-hosted SonarQube (`localhost:9000`, project key `huis-clos`), the machine-wide
  standard. No CI scan job: GitHub-hosted runners cannot reach localhost, and the Community Build has
  no PR decoration, so the quality gate is read locally (dashboard / REST), not on the PR.
- **Added**: `sonar-project.properties` (backend, mobile, shared sources + Jest lcov) and `pnpm sonar`
  (coverage, then `sonar-scanner` with the global analysis token). `test:coverage` now passes with no tests.
- **First scan**: gate OK (Sonar way, new-code conditions only), overall coverage 17 %, 0 bugs,
  0 vulnerabilities, 12 code smells. Coverage work continues in #41 (#43–#48).

## 2026-10-15 — Project renamed Velia → Huis Clos, pivot to E2E-encrypted social network

- **Decision**: rename the project from *Velia* to *Huis Clos* (slug `huis-clos`, npm scope `@huis-clos/*`).
  Owner choice over the MCDA top pick *Scellia* (425 vs 355): stronger French evocation preferred,
  despite the name being generic (trademark registration risk) and `huisclos.fr` / `huisclos.com`
  / `huis-clos.fr` being held by unrelated third parties.
- **Decision**: mobile bundle id / Android package `app.huisclos.mobile` (reverse DNS of `huisclos.app`,
  apparently unregistered). Changeable freely until the first store publication; `huisclos.app`
  must be registered before then.
- **Pivot**: the product becomes an end-to-end encrypted social network (blind-relay server, Signal
  protocol for 1-1, MLS for circles). `docs/mvp-scope.md` still lists E2E as out of MVP — to be
  rewritten in a dedicated brick.
- **Pending (owner)**: INPI / EUIPO trademark search (classes 9, 38, 42), register `huisclos.app`,
  rename the GitHub repository after merge.

## 2026-10-16 — PR #33 merged (rename) and E2E MVP scope rewritten

- **Merged**: PR #33 `chore: rename project Velia to Huis Clos`, squash commit `70efe87`.
  Follow-ups: #34, #35, #36 (rename GitHub repo), #37.
- **Decision (#37)**: MVP = key-based identity → 1-1 Signal chat → MLS circles with encrypted text
  posts; media and encrypted backup after. Server is a blind relay (sealed sender, size padding).
- **Decision (#37, MCDA)**: libsignal for 1-1 (385/500 vs vodozemac 340), OpenMLS for circles
  (430/500 vs mls-rs 390). Owner accepted the consequence: libsignal is AGPL-3.0, so the repo
  license (currently MIT) must move to AGPL-3.0 before libsignal code ships.
- **Docs**: UML use-case, component and sequence diagrams under
  `docs/architecture/diagrams/e2e-messaging/`.

## 2026-10-16 — Repository made public, Gitleaks CI merged

- **Incident**: every GitHub Actions job refused to start (account billing / spending limit).
  Owner cannot pay for now.
- **Decision (MCDA)**: switch the repo to public (445/500) over a self-hosted runner (380) or
  local-only checks (275). Consistent with the owner rule "public until first production
  deployment" — the repo had been private by mistake. Public release checklist green
  (full-history gitleaks clean, `.env.example` placeholders only, no dev secret to rotate).
- **Merged**: PR #51 `ci: add gitleaks secret scan workflow`, squash `8fa8063` (closes #50),
  the last missing checklist item. Merged with owner approval while the pre-merge gate
  coverage / SonarQube steps are still red (pre-existing, tracked in #41, #42).
- **Reviewers**: Codex quota exhausted and Copilot reviewer unavailable; substitute review by
  the local `pr-review-toolkit` agents on #38.
- **Gate exception (owner, MCDA 440/500)**: PR #38 merged although pre-merge gate steps 2–3
  (coverage, SonarQube) are red. Rationale: docs-only diff, no runtime impact, and the
  "one chat per brick" rule otherwise deadlocks #41/#42. CI fully green on the merged head.
  One-off exception for docs-only PRs; code PRs stay bound by the full gate.
