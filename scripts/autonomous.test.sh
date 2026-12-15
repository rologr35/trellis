#!/usr/bin/env bash
# Exercises `trellis autonomous`: the marker of a session under the common git directory, its age, and
# what status says.
. "$(dirname "$0")/../lib/testlib.sh"

unset CLAUDE_CODE_SESSION_ID
repo="$(tl_repo)"
cd "$repo" || exit 1
git worktree add -q -b 8-other "$TL_TMP/wt" 2>/dev/null
markers="$repo/.git/trellis/autonomous"
run() { "$TRELLIS" autonomous "$@" 2>&1; }
as() { local session="$1"; shift; CLAUDE_CODE_SESSION_ID="$session" "$TRELLIS" autonomous "$@" 2>&1; }

echo 'autonomous: without a session'
out="$(run on)"; code=$?
tl_eq 'on refuses without CLAUDE_CODE_SESSION_ID' 1 "$code"
tl_has '  and says so' 'CLAUDE_CODE_SESSION_ID is not set' "$out"
tl_eq '  and writes nothing' no "$([ -e "$markers" ] && echo yes || echo no)"
out="$(run off)"; code=$?
tl_eq 'off refuses too' 1 "$code"
tl_eq 'status says no' 'autonomous: no' "$(run status)"
tl_eq '  and exits 1' 1 "$(run status >/dev/null; echo $?)"
out="$(as ../x on)"; code=$?
tl_eq 'a session id that is not one is refused' 1 "$code"
tl_has '  and named' 'is not a session id: ../x' "$out"

echo 'autonomous: on, status, off'
tl_eq 'on' 'autonomous: on for session s1' "$(as s1 on)"
tl_eq '  writes the marker of the session' yes "$([ -f "$markers/s1" ] && echo yes || echo no)"
tl_eq 'status names the marker' 'autonomous: yes, the marker of session s1' "$(as s1 status)"
tl_eq '  and exits 0' 0 "$(as s1 status >/dev/null; echo $?)"
tl_eq 'another session is not autonomous' 'autonomous: no' "$(as s2 status)"
tl_eq 'a worktree shares the marker' 'autonomous: yes, the marker of session s1' "$(cd "$TL_TMP/wt" && as s1 status)"
tl_eq 'off' 'autonomous: off for session s1' "$(as s1 off)"
tl_eq '  removes the marker' no "$([ -e "$markers/s1" ] && echo yes || echo no)"
tl_eq 'off again is no error' 0 "$(as s1 off >/dev/null; echo $?)"
as s1 on >/dev/null
touch -t 202001010000 "$markers/s1"
tl_eq 'a marker older than 24 hours does not count' 'autonomous: no' "$(as s1 status)"
tl_eq '  and any run removes it' no "$([ -e "$markers/s1" ] && echo yes || echo no)"

echo 'autonomous: autonomy.level'
git config -f trellis.config autonomy.level autonomous
tl_eq 'status names the level' 'autonomous: yes, autonomy.level = autonomous' "$(as s5 status)"
tl_eq '  with or without a session' 'autonomous: yes, autonomy.level = autonomous' "$(run status)"
git config -f trellis.config --remove-section autonomy

echo 'autonomous: usage'
out="$(run)"; code=$?
tl_eq 'no action is a usage error' 2 "$code"
tl_has '  that names the actions' 'trellis autonomous on | off | status' "$out"
tl_eq 'another action too' 2 "$(as s1 maybe >/dev/null 2>&1; echo $?)"
out="$(cd "$TL_TMP" && as s1 on)"; code=$?
tl_eq 'outside a repository it refuses' 1 "$code"

tl_done
