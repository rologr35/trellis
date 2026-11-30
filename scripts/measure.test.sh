#!/usr/bin/env bash
# Exercises scripts/measure.sh: a max and a min under, at and past their limit, a command that fails
# or prints no integer, a declaration without a limit or with both, and the name of one ratchet.
. "$(dirname "$0")/../lib/testlib.sh"

repo="$(tl_repo)"
cd "$repo" || exit 1
OUT="$TL_TMP/out.txt"

measure() { "$TRELLIS" measure "$@" >"$OUT" 2>&1; echo $?; }
declare_() { git config -f trellis.config "ratchet.$1.$2" "$3"; }
clear_() { rm -f trellis.config; }

printf '\nnothing declared\n'
tl_eq 'no ratchet passes' '0' "$(measure)"
tl_has 'and says so' 'no [ratchet] declared' "$(cat "$OUT")"

printf '\nmax\n'
declare_ dup run 'printf "found 3 clones\n120\n"'
declare_ dup max 130
tl_eq 'under its max passes' '0' "$(measure)"
tl_has 'with the line to tighten it' "trellis.config' ratchet.dup.max 120" "$(cat "$OUT")"
tl_lacks 'without the output of the command' 'found 3 clones' "$(cat "$OUT")"
declare_ dup max 120
tl_eq 'at its max passes' '0' "$(measure)"
tl_lacks 'with nothing to tighten' 'git config' "$(cat "$OUT")"
declare_ dup max 100
tl_eq 'past its max fails' '1' "$(measure)"
tl_has 'naming the number and the limit' 'dup: 120, over its max 100' "$(cat "$OUT")"
clear_

printf '\nmin\n'
declare_ mutation run 'echo 75'
declare_ mutation min 70
tl_eq 'over its min passes' '0' "$(measure)"
tl_has 'with the line to tighten it' "trellis.config' ratchet.mutation.min 75" "$(cat "$OUT")"
declare_ mutation min 80
tl_eq 'under its min fails' '1' "$(measure)"
tl_has 'naming the number and the limit' 'mutation: 75, under its min 80' "$(cat "$OUT")"
clear_

printf '\nthe command\n'
declare_ dup max 10
declare_ dup run 'echo 3; exit 4'
tl_eq 'a command that fails fails' '1' "$(measure)"
tl_has 'with its exit' 'exited 4' "$(cat "$OUT")"
declare_ dup run 'echo "3 clones"'
tl_eq 'a last line that is no integer fails' '1' "$(measure)"
tl_has 'showing it' '3 clones' "$(cat "$OUT")"
declare_ dup run 'true'
tl_eq 'no output fails' '1' "$(measure)"
declare_ dup run 'echo "12 34"'
declare_ dup max 999999
tl_eq 'two numbers on the last line fail' '1' "$(measure)"
declare_ dup max 10
declare_ dup run 'echo 99999999999999999999'
tl_eq 'a number past the shell integers fails' '1' "$(measure)"
declare_ dup run '  echo " 3 "'
tl_eq 'spaces around the number pass' '0' "$(measure)"
declare_ dup run 'test -f trellis.config && echo 3'
mkdir -p sub && cd sub || exit 1
tl_eq 'it runs from the top level' '0' "$(measure)"
tl_has 'and the line to tighten names the config of the top level' "/trellis.config' ratchet.dup.max 3" "$(cat "$OUT")"
tl_lacks '  not the folder it ran in' "sub/trellis.config" "$(cat "$OUT")"
cd "$repo" || exit 1
clear_
declare_ first run 'cat >/dev/null; echo 1'
declare_ first max 5
declare_ second run 'echo 500'
declare_ second max 100
tl_eq 'a run that reads stdin does not eat the ratchets after it' '1' "$(measure)"
tl_has '  the next one runs' 'second: 500, over its max 100' "$(cat "$OUT")"
clear_

printf '\nthe declaration\n'
declare_ dup run 'echo 3'
tl_eq 'no limit fails' '1' "$(measure)"
tl_has 'and says what it wants' 'exactly one of max or min' "$(cat "$OUT")"
declare_ dup max 5
declare_ dup min 1
tl_eq 'both limits fail' '1' "$(measure)"
git config -f trellis.config --unset ratchet.dup.min
declare_ dup max 'five'
tl_eq 'a limit that is no integer fails' '1' "$(measure)"
git config -f trellis.config --unset ratchet.dup.run
declare_ dup max 5
tl_eq 'no run fails' '1' "$(measure)"
clear_

printf '\none by its name\n'
declare_ dup run 'echo 3'
declare_ dup max 5
declare_ broken run 'exit 1'
declare_ broken max 5
tl_eq 'all of them, one failing, fails' '1' "$(measure)"
tl_has 'after running the others' 'dup: 3' "$(cat "$OUT")"
tl_eq 'the one named passes' '0' "$(measure dup)"
tl_lacks 'alone' 'broken' "$(cat "$OUT")"
tl_eq 'a name not declared is a usage error' '2' "$(measure nothing)"
tl_eq 'two names are a usage error' '2' "$(measure dup broken)"
clear_

tl_done
