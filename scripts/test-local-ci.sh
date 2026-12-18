#!/bin/sh
# Tests for the local CI wiring (#58, skill local-ci rule 7): the tiers exist and compose, the hooks
# config is valid, the commit format and the branch convention accept and refuse what they should,
# and L0 refuses a staged secret, in a throwaway repo.
# Run through `just check` (needs mise's just, lefthook and gitleaks on PATH).
set -eu
# A hook (pre-push runs `just check`) exports these; they would aim git at the outer repo.
# shellcheck disable=SC2046 # one variable name per word
unset $(git rev-parse --local-env-vars)
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM

root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
n=0
fail() { echo "FAIL $1" >&2; exit 1; }
ok() { n=$((n + 1)); }

# Tiers and their composition.
cd "$root"
for r in setup fast check gate merge sonar wiring; do
  just --show "$r" > /dev/null 2>&1 || fail "recipe $r missing"; ok
done
for d in wiring lint typecheck test build security secrets conventions; do
  just --show check | grep -E '^check:' | grep -qw "$d" || fail "check lacks $d"; ok
done
g=$(just --show gate)
for step in 'just check' 'just sonar' 'attest.sh write gate "$head"'; do
  printf '%s\n' "$g" | grep -qF "$step" || fail "gate lacks $step"; ok
done
printf '%s\n' "$g" | grep -n 'head=\|just check' | head -1 | grep -q 'head=' || fail "gate captures HEAD after its checks"; ok
just --show test | grep -q -- '--passWithNoTests' && fail "test hides empty suites"; ok
grep -rq -- '--passWithNoTests' apps/*/package.json packages/*/package.json && fail "a package hides empty suites"; ok
lefthook validate > /dev/null || fail "lefthook.yml is invalid"; ok

# Commit format: the one implementation, used by commit-msg, conventions and the PR title.
msg() { printf '%s\n' "$1" > "$work/msg"; sh scripts/check-commit-msg.sh "$work/msg" 2> /dev/null; }
for good in 'feat(crypto): add key pair generation' 'refactor(auth)!: remove the legacy auth' \
  'ci: replace GitHub Actions with the local just gate' 'fix(relay/ws): close idle sockets'; do
  msg "$good" || fail "commit-msg refuses '$good'"; ok
done
for bad in 'style(ui): reformat' 'hotfix: patch' 'feat(auth): Add login.' 'Feat: add login' 'feat add login'; do
  msg "$bad" && fail "commit-msg accepts '$bad'"; ok
done

# Branch convention and L0, in a throwaway repo.
cd "$work"
git init -q -b main repo && cd repo
git config user.email t@example.invalid && git config user.name t
mkdir scripts && cp "$root/scripts/check-conventions.sh" "$root/scripts/check-commit-msg.sh" scripts/
cp "$root/lefthook.yml" "$root/justfile" .
git add . && git commit -qm 'chore: init' && git branch -q base
branch_ok() { git checkout -qB "$1" && PATH="$work/nogh:$PATH" sh scripts/check-conventions.sh base > /dev/null 2>&1; }
mkdir "$work/nogh" && printf '#!/bin/sh\nexit 1\n' > "$work/nogh/gh" && chmod +x "$work/nogh/gh" # no PR: title skipped
for good in ci/58-local-just-gate feat/7-a release/1.2.0; do branch_ok "$good" || fail "branch '$good' refused"; ok; done
for bad in claude/58-local-just-gate-497719 feat/no-issue style/3-x feat/9-one-two-three-four-five-six; do
  branch_ok "$bad" && fail "branch '$bad' accepted"; ok
done
git checkout -qB ci/1-wiring
git commit -q --allow-empty --no-verify -m 'wip stuff'
PATH="$work/nogh:$PATH" sh scripts/check-conventions.sh base > /dev/null 2>&1 && fail "conventions accept a bad commit subject"; ok

echo 'hello' > clean.txt && git add clean.txt
lefthook run pre-commit > /dev/null 2>&1 || fail "L0 refuses a clean staged file"; ok
# A GitHub token shape built at run time, so no secret-looking literal sits in the repository.
printf 'token = "ghp_%s"\n' "$(head -c 400 /dev/urandom | LC_ALL=C tr -dc 'A-Za-z0-9' | cut -c1-36)" > leak.txt
git add leak.txt
lefthook run pre-commit > /dev/null 2>&1 && fail "L0 accepts a staged secret"; ok

echo "test-local-ci: $n checks passed"
