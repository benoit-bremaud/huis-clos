# Local CI (skill local-ci, #58): no GitHub-hosted CI, every check runs here. Run the tiers as
# `mise x -- just <tier>` so the pinned toolchain wins. L0 `fast` on pre-commit, L1 `check` on
# pre-push, L2 `gate` before every merge (attests the head SHA), `merge` refuses without it.

set shell := ["sh", "-eu", "-c"]

# Packages with no test suite yet, as name:dir:issue (decision #58, MCDA option C). They are named
# on every run and refused once they gain a test file, so an exemption cannot outlive its issue.
no_tests_yet := "huis-clos-mobile:apps/mobile:#44 @huis-clos/shared:packages/shared:#47"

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

# Jest with coverage; each tested package enforces its 80 % floor in its jest config (#48)
test:
    #!/bin/sh
    set -eu
    exempt=""
    filters=""
    for e in {{no_tests_yet}}; do
      name=${e%%:*} rest=${e#*:}; dir=${rest%%:*} issue=${rest#*:}
      if find "$dir/src" \( -name '*.spec.ts' -o -name '*.spec.tsx' -o -name '*.test.ts' -o -name '*.test.tsx' \) | grep -q .; then
        echo "test: $name has tests now, remove it from no_tests_yet in the justfile" >&2; exit 1
      fi
      echo "test: NOTICE $name has no test suite yet ($issue): not run, 0 % coverage in SonarQube"
      exempt="$exempt $dir" filters="$filters --filter !$name"
    done
    for pkg in apps/*/package.json packages/*/package.json; do
      dir=${pkg%/package.json}
      case " $exempt " in *" $dir "*) continue ;; esac
      jq -e '.scripts["test:coverage"]' "$pkg" > /dev/null || { echo "test: $dir has no test:coverage script" >&2; exit 1; }
      grep -qs coverageThreshold "$dir"/jest.config.* || { echo "test: $dir has no coverageThreshold" >&2; exit 1; }
    done
    pnpm -r $filters run test:coverage

build:
    pnpm -r run build

# SAST and dependency vulnerabilities (Semgrep Community Edition, no login, metrics off)
security:
    EIO_BACKEND=posix semgrep scan --config p/default --error --metrics=off --quiet apps/backend/src apps/mobile/src packages/shared/src
    echo "security: NOTICE $(grep -c '^\[\[IgnoredVulns\]\]' osv-scanner.toml) known advisories waived until 2027-01-31 (osv-scanner.toml, #66)"
    osv-scanner scan source --lockfile pnpm-lock.yaml

secrets:
    gitleaks git --redact --no-banner .

# Branch name, commit subjects and pull request title (port of the validate-* workflows)
conventions base="origin/main":
    sh scripts/check-conventions.sh {{quote(base)}}

# L1 — pre-push (< 3 min)
check: wiring lint typecheck test build security secrets conventions

# SonarQube quality gate on a clean export of HEAD plus the coverage of `test` (needs SONAR_TOKEN)
sonar:
    #!/bin/sh
    set -eu
    command -v sonar-scanner > /dev/null || { echo "sonar: sonar-scanner not on PATH (system tool, skill local-ci rule 2)" >&2; exit 1; }
    [ -n "${SONAR_TOKEN:-}" ] || { echo "sonar: SONAR_TOKEN is not set (global analysis token, skill infra-accounts)" >&2; exit 1; }
    dir=$(mktemp -d)
    trap 'rm -rf "$dir"' EXIT
    git archive HEAD | tar -x -C "$dir"
    for lcov in apps/*/coverage/lcov.info packages/*/coverage/lcov.info; do
      [ -f "$lcov" ] || continue
      pkg=${lcov%/coverage/lcov.info}
      mkdir -p "$dir/$pkg/coverage"
      sed "s#^SF:#SF:$pkg/#" "$lcov" > "$dir/$lcov" # jest writes paths relative to the package
    done
    sonar-scanner -Dsonar.projectBaseDir="$dir" -Dsonar.qualitygate.wait=true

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
    sh scripts/attest.sh write gate "$head"

# Merge a PR only when its exact head SHA carries the gate attestation (ADR-0003)
merge pr:
    sh scripts/merge-pr.sh {{quote(pr)}}
