#!/usr/bin/env bash
#
# protected-head-ci: the protected-head job of the consumer CI. A pull request whose head is a branch
# of git.protected is closed and the job fails: with branches deleted on merge, its merge would
# delete that branch. The config is read on its own first, so a config that does not parse fails
# the job with its error instead of reading as an empty list. The pull request is closed on the host of
# GITHUB_SERVER_URL (github.com without it), so a repository of GitHub Enterprise is closed there. A
# close that fails is said, and the job fails all the same. A head that is DEFAULT_BRANCH passes even
# when it is protected: the host does not delete the default branch on merge, and it is the head of
# the release pull requests of a project that protects it from a push. Without DEFAULT_BRANCH every
# protected head is closed.
#
#   HEAD_REF=<branch> NUMBER=<pull request> GITHUB_REPOSITORY=<owner/repo> [DEFAULT_BRANCH=<branch>] \
#     [GITHUB_SERVER_URL=<url>] bash scripts/protected-head-ci.sh

set -uo pipefail

TRELLIS_ROOT="${TRELLIS_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

host="${GITHUB_SERVER_URL:-https://github.com}"
host="${host#*://}"
host="${host%%/*}"
protected="$(bash "$TRELLIS_ROOT/bin/trellis" config all git.protected)" || exit $?
if [ -n "${DEFAULT_BRANCH:-}" ] && [ "$HEAD_REF" = "$DEFAULT_BRANCH" ]; then
  echo "protected-head: $HEAD_REF is the default branch, which the host does not delete"
  exit 0
fi
while IFS= read -r branch; do
  [ -n "$branch" ] && [ "$branch" = "$HEAD_REF" ] || continue
  if gh pr close "$NUMBER" --repo "$host/$GITHUB_REPOSITORY" --comment "The head of this pull request is $HEAD_REF, a protected branch: merging it with branch deletion on would delete $HEAD_REF. Open it from an issue branch."; then
    echo "protected-head: $HEAD_REF is protected; the pull request is closed" >&2
  else
    echo "protected-head: $HEAD_REF is protected; gh could not close the pull request, which is still open: close it by hand" >&2
  fi
  exit 1
done <<< "$protected"
echo "protected-head: $HEAD_REF is not protected"
