# Local CI (skill local-ci, #58): no GitHub-hosted CI, every check runs here. Run the tiers as
# `mise x -- just <tier>` so the pinned toolchain wins. L0 `fast` on pre-commit, L1 `check` on
# pre-push, L2 `gate` before every merge (attests the head SHA), `merge` refuses without it.

set shell := ["sh", "-eu", "-c"]

# Packages with no test suite yet, as dir:issue (decision #58, MCDA option C). They are named on
# every run and refused once they gain a test file, so an exemption cannot outlive its issue.
no_tests_yet := "apps/mobile:#44 packages/shared:#47"

default: check

# Once per clone: the pinned toolchain, the dependencies and the git hooks
setup:
    mise install
    mise x -- pnpm install --frozen-lockfile
    mise x -- lefthook install

# L0 — pre-commit checks on the staged files (< 10 s)
fast:
    lefthook run pre-commit

# Tests of this local CI itself: recipes, hooks, commit and branch conventions
wiring:
    sh scripts/test-local-ci.sh

lint:
    pnpm -r run lint
    typos

typecheck:
    pnpm -r run typecheck

# The lockfile matches every package.json (what the deleted workflow's CI install enforced)
deps:
    pnpm install --frozen-lockfile --prefer-offline

# Jest with coverage; each tested package enforces its 80 % floor in its jest config (#48)
test:
    #!/bin/sh
    set -eu
    rm -rf apps/*/coverage packages/*/coverage # `sonar` must never read a skipped package's old run
    filters=""
    for pkg in apps/*/package.json packages/*/package.json; do
      dir=${pkg%/package.json}
      name=$(jq -r .name "$pkg")
      issue=$(printf '%s\n' {{no_tests_yet}} | sed -n "s#^$dir:##p")
      if [ -n "$issue" ]; then
        # Jest's default testMatch: *.spec.* / *.test.* and __tests__/, anywhere outside node_modules
        if find "$dir" -path "$dir/node_modules" -prune -o -type f \( -name '*.spec.*' -o -name '*.test.*' -o -path '*/__tests__/*' \) -print | grep -q .; then
          echo "test: $name has tests now, remove $dir from no_tests_yet in the justfile" >&2; exit 1
        fi
        echo "test: NOTICE $name has no test suite yet ($issue): not run, 0 % coverage in SonarQube"
        filters="$filters --filter !$name"
        continue
      fi
      jq -e '.scripts["test:coverage"]' "$pkg" > /dev/null || { echo "test: $name has no test:coverage script" >&2; exit 1; }
      grep -Eqs '^[[:space:]]*coverageThreshold[[:space:]]*:' "$dir"/jest.config.* || { echo "test: $name has no coverageThreshold in its jest config" >&2; exit 1; }
    done
    pnpm -r $filters run test:coverage

build:
    pnpm -r run build

# SAST and dependency vulnerabilities (Semgrep Community Edition, no login, metrics off)
security:
    EIO_BACKEND=posix semgrep scan --config p/default --error --metrics=off --quiet apps/backend/src apps/mobile/src packages/shared/src
    echo "security: NOTICE $(grep -c '^\[\[IgnoredVulns\]\]' osv-scanner.toml) known advisories waived (reason and expiry in osv-scanner.toml)"
    osv-scanner scan source --lockfile pnpm-lock.yaml

secrets:
    gitleaks git --redact --no-banner .

# Branch name, commit subjects and pull request title (port of the validate-* workflows)
conventions base="origin/main":
    sh scripts/check-conventions.sh {{quote(base)}}

# L1 — pre-push (< 3 min)
check: deps wiring lint typecheck test build security secrets conventions

# SonarQube quality gate on HEAD, in place so the scanner reads git blame for new-code conditions,
# with the coverage of the `test` run just before it (gate only, needs SONAR_TOKEN)
[private]
sonar:
    #!/bin/sh
    set -eu
    command -v sonar-scanner > /dev/null || { echo "sonar: sonar-scanner not on PATH (system tool, skill local-ci rule 2)" >&2; exit 1; }
    [ -n "${SONAR_TOKEN:-}" ] || { echo "sonar: SONAR_TOKEN is not set (global analysis token, skill infra-accounts)" >&2; exit 1; }
    [ -z "$(git status --porcelain)" ] || { echo "sonar: the working tree has uncommitted changes, the analysis must match HEAD" >&2; exit 1; }
    dir=$(mktemp -d)
    trap 'rm -rf "$dir"' EXIT
    reports=""
    for lcov in apps/*/coverage/lcov.info packages/*/coverage/lcov.info; do
      [ -f "$lcov" ] || continue
      pkg=${lcov%/coverage/lcov.info}
      out="$dir/$(printf '%s' "$pkg" | tr / -).info"
      sed "s#^SF:#SF:$pkg/#" "$lcov" > "$out" # jest writes paths relative to the package
      reports="$reports${reports:+,}$out"
    done
    sonar-scanner -Dsonar.javascript.lcov.reportPaths="$reports" -Dsonar.qualitygate.wait=true

# Ends with the attestation (ADR-0003): signed note and commit status `gate` on the SHA captured
# before the first check, which must be pushed. Do not touch the tree meanwhile.
# L2 — pre-merge, on the pushed head (5–15 min)
gate:
    #!/bin/sh
    set -eu
    [ -z "$(git status --porcelain)" ] || { echo "gate: the working tree has uncommitted changes" >&2; exit 1; }
    head=$(git rev-parse HEAD)
    git fetch --quiet origin main
    just check
    just sonar
    # Pre-merge steps with no recipe yet (skill local-ci rule 5): the merge asks the owner meanwhile.
    echo "gate: WARNING doc coverage not run (no counter yet, #68)"
    echo "gate: WARNING E2E/smoke on the local prod build not run (no suite yet, #67)"
    sh scripts/attest.sh write gate "$head"

# Merge a PR only when its exact head SHA carries the gate attestation (ADR-0003)
merge pr:
    sh scripts/merge-pr.sh {{quote(pr)}}
