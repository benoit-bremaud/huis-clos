#!/bin/sh
# Naming conventions of a branch before merge (#58, port of the deleted validate-* workflows):
# the branch name, every commit subject in <base>..HEAD and the title of the branch's pull request
# all follow agent-rules/core.md § Naming. Subjects and titles go through check-commit-msg.sh, the
# one implementation of the commit format (also the lefthook commit-msg hook).
# Usage: check-conventions.sh [base]   (default origin/main)
set -eu

base=${1:-origin/main}
here=$(dirname "$0")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
rc=0

types='feat|fix|docs|chore|refactor|test|ci|build|perf'
branch=$(git rev-parse --abbrev-ref HEAD)
case "$branch" in
  main) ;;
  *)
    if ! printf '%s\n' "$branch" | grep -qE "^(($types)/[0-9]+-[a-z0-9]+(-[a-z0-9]+){0,4}|release/v?[0-9]+\.[0-9]+\.[0-9]+.*)$"; then
      echo "conventions: branch '$branch' is not '<type>/<issue>-<slug of 5 words at most>' (types: $types)" >&2
      rc=1
    fi
    ;;
esac

for c in $(git rev-list --no-merges "$base..HEAD"); do
  git log -1 --format=%B "$c" > "$tmp/msg"
  sh "$here/check-commit-msg.sh" "$tmp/msg" || { echo "  in commit $(git rev-parse --short "$c")" >&2; rc=1; }
done

if [ "$branch" != main ]; then
  if title=$(gh pr view "$branch" --json title -q .title 2> /dev/null); then
    printf '%s\n' "$title" > "$tmp/msg"
    sh "$here/check-commit-msg.sh" "$tmp/msg" || { echo "  in the title of the pull request of $branch" >&2; rc=1; }
  else
    echo "conventions: WARNING no pull request for $branch yet, its title is not checked"
  fi
fi

exit "$rc"
