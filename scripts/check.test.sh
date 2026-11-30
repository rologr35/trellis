#!/usr/bin/env bash
# Exercises scripts/check.sh: order, fail-fast, missing commands.
. "$(dirname "$0")/../lib/testlib.sh"

repo="$(tl_repo)"
cd "$repo" || exit 1

cat > trellis.config <<'CFG'
[command "one"]
	run = echo one >> log
[command "two"]
	run = echo two >> log && false
[command "three"]
	run = echo three >> log
[command]
	check = one
	check = two
	check = three
CFG
"$TRELLIS" check >/dev/null 2>&1
tl_eq 'stops at the first failure' '1' "$?"
tl_eq 'runs in order and no further' "one
two" "$(cat log)"

git config -f trellis.config --unset-all command.check
git config -f trellis.config --add command.check one
rm -f log
out="$("$TRELLIS" check 2>&1)"
tl_eq 'passes' '0' "$?"
tl_has 'says so' 'all passed' "$out"

git config -f trellis.config --add command.check missing
out="$("$TRELLIS" check 2>&1)"
tl_eq 'a name without run fails' '1' "$?"
tl_has 'names it' '[command "missing"] has no run' "$out"

git config -f trellis.config --unset-all command.check
git config -f trellis.config command.reader.run 'cat > /dev/null'
git config -f trellis.config --add command.check reader
git config -f trellis.config --add command.check two
rm -f log
out="$("$TRELLIS" check 2>&1)"
tl_eq 'a command that reads stdin does not skip the checks after it' '1' "$?"
tl_has 'the check after it fails the run' 'check: two failed' "$out"

tl_done
