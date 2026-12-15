#!/usr/bin/env bash
#
# autonomous: whether a session goes on alone, which hooks/keep-going.sh reads at every stop.
#
#   trellis autonomous on       writes the marker of the session: trellis/autonomous/<session id> under the
#                               common git directory, which every worktree of the clone shares
#   trellis autonomous off      removes it; no marker is no error
#   trellis autonomous status   prints whether the session is autonomous and why: its marker, or
#                               autonomy.level = autonomous. Exit 0 when it is, 1 when it is not.
#
# The session is CLAUDE_CODE_SESSION_ID, which Claude Code sets in its Bash tool and in its hooks, equal
# to the session_id of a hook's payload: a person asks the session to run `trellis autonomous on`. on and
# off refuse without it, or with one that is not letters, digits, - and _, and there is no guessing of a
# session; status then judges the level alone. A marker older than 24 hours does not count, and any run
# removes it.
#
# Exit codes: 0 done, or autonomous; 1 refused, outside a repository, or not autonomous; 2 usage;
# 3 a config that does not parse. Works with bash 3.2.

set -uo pipefail

TRELLIS_ROOT="${TRELLIS_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../lib/config.sh
. "$TRELLIS_ROOT/lib/config.sh"

usage() {
  echo 'usage: trellis autonomous on | off | status' >&2
  exit 2
}

[ $# -eq 1 ] || usage
action="$1"
case "$action" in
  on | off | status) ;;
  *) usage ;;
esac
tc_check || exit 3

common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || {
  echo 'autonomous: not inside a git repository' >&2
  exit 1
}
markers="$common/trellis/autonomous"
[ -d "$markers" ] && find "$markers" -mindepth 1 -maxdepth 1 -type f -mmin +1440 -exec rm -f {} + 2>/dev/null

session="${CLAUDE_CODE_SESSION_ID:-}"
case "$session" in
  *[!A-Za-z0-9_-]*) session_ok=false ;;
  '') session_ok=false ;;
  *) session_ok=true ;;
esac
refuse() {
  if [ -z "$session" ]; then
    echo "autonomous: CLAUDE_CODE_SESSION_ID is not set: run \`trellis autonomous $action\` from the Bash tool of the session" >&2
  else
    echo "autonomous: CLAUDE_CODE_SESSION_ID is not a session id: $session" >&2
  fi
  exit 1
}

case "$action" in
  on)
    [ "$session_ok" = true ] || refuse
    mkdir -p "$markers" && : > "$markers/$session" || { echo "autonomous: cannot write $markers/$session" >&2; exit 1; }
    echo "autonomous: on for session $session"
    ;;
  off)
    [ "$session_ok" = true ] || refuse
    rm -f "$markers/$session" || { echo "autonomous: cannot remove $markers/$session" >&2; exit 1; }
    echo "autonomous: off for session $session"
    ;;
  status)
    if [ "$session_ok" = true ] && [ -f "$markers/$session" ]; then
      echo "autonomous: yes, the marker of session $session"
    elif [ "$(tc_get autonomy.level)" = autonomous ]; then
      echo 'autonomous: yes, autonomy.level = autonomous'
    else
      echo 'autonomous: no'
      exit 1
    fi
    ;;
esac
exit 0
