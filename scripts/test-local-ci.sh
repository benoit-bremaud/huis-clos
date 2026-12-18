#!/bin/sh
# Tests for the local CI wiring (#58, skill local-ci rule 7), in throwaway repositories: the tiers
# exist and compose, the hooks config is valid, the commit format and the conventions accept and
# refuse what they should, the `test` recipe guards its exemptions, L0 refuses a staged secret, and
# the attestation is written, verified, and refused when missing or forged (scripts/attest.sh is a
# verbatim copy of the shared one, whose full suite is ~/.claude/scripts/test-attest.sh).
# Run through `just check` (needs mise's just, lefthook, gitleaks and jq on PATH, plus ssh-keygen).
set -eu
# A hook (pre-push runs `just check`) exports these; they would aim git at the outer repo.
# shellcheck disable=SC2046 # one variable name per word
unset $(git rev-parse --local-env-vars)

root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# Ignore the user's git config (hooks, signing); the forge URL is rewritten to a local bare repo.
GIT_CONFIG_GLOBAL="$work/gitconfig" GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
git config --global url."$work/remote.git".insteadOf https://github.com/o/r.git
n=0
fail() { echo "FAIL $1" >&2; exit 1; }
ok() { n=$((n + 1)); }
# run <expected-exit> <label> <text the output must hold, or empty> <command…>
run() {
  want=$1 label=$2 text=$3; shift 3
  rc=0; "$@" > "$work/out" 2>&1 || rc=$?
  [ "$rc" -eq "$want" ] || { cat "$work/out" >&2; fail "$label: exit $rc, expected $want"; }
  [ -z "$text" ] || grep -qF -- "$text" "$work/out" || { cat "$work/out" >&2; fail "$label: output lacks '$text'"; }
  ok
}

# Fake gh: the PR title comes from FAKE_TITLE (empty: no PR), FAKE_GH_FAIL makes it fail; commit
# statuses for attest.sh are kept in files.
mkdir -p "$work/bin" "$work/status"
cat > "$work/bin/gh" << 'EOF'
#!/bin/sh
case "$*" in
  "pr list"*) [ -z "${FAKE_GH_FAIL:-}" ] || exit 1; printf '%s\n' "${FAKE_TITLE:-}" ;;
  "repo view"*) echo o/r ;;
  "api --silent -X POST repos/o/r/statuses/"*) sha=${5##*/}; echo success > "$FAKE_STATUS/$sha" ;;
  "api repos/o/r/commits/"*) sha=${2#repos/o/r/commits/}; sha=${sha%/status}; cat "$FAKE_STATUS/$sha" 2>/dev/null || echo missing ;;
  *) exit 1 ;;
esac
EOF
# Fake pnpm: records the arguments of `pnpm -r … run test:coverage`.
printf '#!/bin/sh\necho "$*" > "$FAKE_STATUS/pnpm"\n' > "$work/bin/pnpm"
chmod +x "$work/bin/gh" "$work/bin/pnpm"
FAKE_STATUS="$work/status"
export FAKE_STATUS
stubbed() { PATH="$work/bin:$PATH" "$@"; }

# Tiers and their composition.
cd "$root"
for r in setup fast check gate merge sonar wiring deps; do
  just --show "$r" > /dev/null 2>&1 || fail "recipe $r missing"; ok
done
for d in deps wiring lint typecheck test build security secrets conventions; do
  just --show check | grep -E '^check:' | grep -qw "$d" || fail "check lacks $d"; ok
done
g=$(just --show gate)
for step in 'just check' 'just sonar' 'WARNING doc coverage not run' 'WARNING E2E/smoke' 'attest.sh write gate "$head"'; do
  printf '%s\n' "$g" | grep -qF "$step" || fail "gate lacks $step"; ok
done
printf '%s\n' "$g" | grep -n 'head=\|just check' | head -1 | grep -q 'head=' || fail "gate captures HEAD after its first check"; ok
grep -rq -- '--passWithNoTests' justfile apps/*/package.json packages/*/package.json && fail "empty suites are hidden"; ok
grep -Eq '^[[:space:]]*coverageThreshold[[:space:]]*:' apps/backend/jest.config.js || fail "backend has no coverageThreshold"; ok
lefthook validate > /dev/null || fail "lefthook.yml is invalid"; ok

# Commit format: the one implementation, used by commit-msg, conventions and the PR title.
msg() { printf '%s\n' "$1" > "$work/msg"; sh scripts/check-commit-msg.sh "$work/msg" 2> /dev/null; }
for good in 'feat(crypto): add key pair generation' 'refactor(auth)!: remove the legacy auth' \
  'ci: replace GitHub Actions with the local just gate' 'fix(relay/ws): close idle sockets'; do
  msg "$good" || fail "commit-msg refuses '$good'"; ok
done
long="feat: $(printf 'x%.0s' $(seq 1 95))"
for bad in 'style(ui): reformat' 'hotfix: patch' 'feat(auth): add login.' 'Feat: add login' 'feat add login' "$long"; do
  msg "$bad" && fail "commit-msg accepts '$bad'"; ok
done

# Conventions, the `test` recipe and L0, in a throwaway repo.
cd "$work"
git init -q -b main repo && cd repo
git config user.email t@example.invalid && git config user.name t
mkdir scripts && cp "$root/scripts/check-conventions.sh" "$root/scripts/check-commit-msg.sh" scripts/
cp "$root/lefthook.yml" "$root/justfile" .
git add . && git commit -qm 'chore: init' && git branch -q base
branch_ok() { git checkout -qB "$1" && stubbed sh scripts/check-conventions.sh base > /dev/null 2>&1; }
for good in ci/58-local-just-gate feat/7-a release/1.2.0; do branch_ok "$good" || fail "branch '$good' refused"; ok; done
for bad in claude/58-local-just-gate-497719 feat/no-issue style/3-x feat/9-one-two-three-four-five-six; do
  branch_ok "$bad" && fail "branch '$bad' accepted"; ok
done
git checkout -qB ci/1-wiring
run 0 "no PR yet" "WARNING no open pull request" stubbed sh scripts/check-conventions.sh base
run 0 "good PR title" "" stubbed env FAKE_TITLE='ci: wire the gate' sh scripts/check-conventions.sh base
run 1 "bad PR title refused" "in the title of the pull request" stubbed env FAKE_TITLE='Wire the gate' sh scripts/check-conventions.sh base
run 1 "gh failure refused" "gh could not list" stubbed env FAKE_GH_FAIL=1 sh scripts/check-conventions.sh base
run 1 "unknown base refused" "unknown base" stubbed sh scripts/check-conventions.sh origin/nope
git commit -q --allow-empty --no-verify -m 'wip stuff'
run 1 "bad commit subject refused" "in commit" stubbed sh scripts/check-conventions.sh base

mkdir -p apps/backend apps/mobile packages/shared
printf '{"name":"b","scripts":{"test:coverage":"jest"}}\n' > apps/backend/package.json
printf 'module.exports = {\n  coverageThreshold: { global: { lines: 80 } },\n};\n' > apps/backend/jest.config.js
printf '{"name":"m"}\n' > apps/mobile/package.json
printf '{"name":"s"}\n' > packages/shared/package.json
run 0 "test runs the tested packages" "NOTICE m has no test suite yet (#44)" stubbed just test
grep -qx -- '-r --filter !m --filter !s run test:coverage' "$work/status/pnpm" || fail "test filters: $(cat "$work/status/pnpm")"; ok
mkdir apps/mobile/__tests__ && touch apps/mobile/__tests__/a.js
run 1 "exempt package with a test refused" "m has tests now" stubbed just test
rm -r apps/mobile/__tests__
printf 'module.exports = {};\n' > apps/backend/jest.config.js
run 1 "missing threshold refused" "b has no coverageThreshold" stubbed just test
printf '{"name":"b","scripts":{}}\n' > apps/backend/package.json
run 1 "missing test:coverage refused" "b has no test:coverage script" stubbed just test
rm -r apps packages

echo 'hello' > clean.txt && git add clean.txt
lefthook run pre-commit > /dev/null 2>&1 || fail "L0 refuses a clean staged file"; ok
# A GitHub token shape built at run time, so no secret-looking literal sits in the repository.
printf 'token = "ghp_%s"\n' "$(head -c 400 /dev/urandom | LC_ALL=C tr -dc 'A-Za-z0-9' | cut -c1-36)" > leak.txt
git add leak.txt
run 1 "L0 refuses a staged secret" "leaks found: 1" lefthook run pre-commit

# Attestation: refused when missing, written and verified, refused when forged.
ssh-keygen -q -t ed25519 -N '' -C t@example.invalid -f "$work/key"
ssh-keygen -q -t ed25519 -N '' -C x@example.invalid -f "$work/other"
git init -q --bare -b main "$work/remote.git"
git init -q -b main "$work/att" && cd "$work/att"
git config user.email t@example.invalid && git config user.name t
git config gpg.format ssh && git config user.signingkey "$work/key.pub"
git remote add origin https://github.com/o/r.git
mkdir scripts .github && cp "$root/scripts/attest.sh" scripts/
printf 't@example.invalid %s\n' "$(cat "$work/key.pub")" > .github/allowed_signers
git add . && git commit -qm init && git push -q origin main
head=$(git rev-parse HEAD)
run 1 "missing attestation refused" "status gate is missing" stubbed sh scripts/attest.sh verify gate HEAD
run 0 "attestation written" "gate recorded on $head" stubbed sh scripts/attest.sh write gate "$head"
run 0 "attestation verified" "gate verified on $head" stubbed sh scripts/attest.sh verify gate HEAD
printf 'gate o/r %s\n' "$head" > "$work/payload"
ssh-keygen -q -Y sign -n local-ci -f "$work/other" "$work/payload" > /dev/null 2>&1
cat "$work/payload" "$work/payload.sig" | git notes --ref refs/notes/gate add -f -F - "$head" 2> /dev/null
git push -q -f origin refs/notes/gate
run 1 "forged attestation refused" "not signed by a key" stubbed sh scripts/attest.sh verify gate HEAD

echo "test-local-ci: $n checks passed"
