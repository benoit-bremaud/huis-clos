#!/bin/sh
# Naming conventions of a branch before merge (#58, port of the deleted validate-* workflows):
# the branch name, every commit subject in <base>..HEAD and the title of the branch's open pull
# request all follow agent-rules/core.md § Naming. Subjects and titles go through
# check-commit-msg.sh, the one implementation of the commit format (also the commit-msg hook).
# Usage: check-conventions.sh [base]   (default origin/main)
set -eu

base=${1:-origin/main}
here=$(dirname "$0")
msg=$(mktemp)
trap 'rm -f "$msg"' EXIT
rc=0

git rev-parse --verify --quiet "$base^{commit}" > /dev/null || { echo "conventions: unknown base '$base'" >&2; exit 1; }
commits=$(git rev-list --no-merges "$base..HEAD")
for c in $commits; do
  git log -1 --format=%B "$c" > "$msg"
  sh "$here/check-commit-msg.sh" "$msg" || { echo "  in commit $(git rev-parse --short "$c")" >&2; rc=1; }
done

types='feat|fix|docs|chore|refactor|test|ci|build|perf'
branch=$(git rev-parse --abbrev-ref HEAD)
if [ "$branch" != main ]; then
  if ! printf '%s\n' "$branch" | grep -qE "^(($types)/[0-9]+-[a-z0-9]+(-[a-z0-9]+){0,4}|release/v?[0-9]+\.[0-9]+\.[0-9]+.*)$"; then
    echo "conventions: branch '$branch' is not '<type>/<issue>-<slug of 5 words at most>' (types: $types)" >&2
    rc=1
  fi
  # A gh failure (logged out, offline) is an error, never "no pull request".
  title=$(gh pr list --head "$branch" --state open --json title -q '.[0].title // ""') \
    || { echo "conventions: gh could not list the pull requests of $branch" >&2; exit 1; }
  if [ -n "$title" ]; then
    printf '%s\n' "$title" > "$msg"
    sh "$here/check-commit-msg.sh" "$msg" || { echo "  in the title of the pull request of $branch" >&2; rc=1; }
  else
    echo "conventions: WARNING no open pull request for $branch yet, its title is not checked"
  fi
fi

exit "$rc"
