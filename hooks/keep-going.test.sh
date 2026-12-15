#!/usr/bin/env bash
# Exercises hooks/keep-going.sh with Stop payloads: which stops of an autonomous session it sends back,
# which it lets through, and the double run of the plugin and the copy.
. "$(dirname "$0")/../lib/testlib.sh"

HOOK="$TRELLIS_ROOT/hooks/keep-going.sh"
unset CLAUDE_CODE_SESSION_ID

repo="$(tl_repo)"
cd "$repo" || exit 1
markers="$repo/.git/trellis/autonomous"
seen="$repo/.git/trellis/keep-going"

payload() { # <session> <message> [<json of more fields>]
  node -e '
    const [session, message, cwd, more] = process.argv.slice(1);
    const p = {hook_event_name: "Stop", session_id: session, cwd, transcript_path: "", stop_hook_active: false, last_assistant_message: message};
    process.stdout.write(JSON.stringify({...p, ...JSON.parse(more || "{}")}));
  ' "$1" "$2" "$repo" "${3:-}"
}
# One stop: the marker of a run before is not the double run of this one.
stop() { rm -rf "$seen"; payload "$@" | bash "$HOOK"; }
on() { mkdir -p "$markers" && : > "$markers/$1"; }
blocks() { printf '%s' "$1" | node -e '
  try { const o = JSON.parse(require("fs").readFileSync(0, "utf8")); process.stdout.write(o.decision === "block" && typeof o.reason === "string" && o.reason ? "block" : "other"); }
  catch { process.stdout.write("none"); }'; }

echo 'keep-going: a session that is not autonomous'
out="$(stop s1 'Shall I go on?')"; code=$?
tl_eq 'under careful, with no marker, the stop passes' '|0' "$out|$code"
on s2
tl_eq 'the marker of another session does not count' '' "$(stop s1 'Shall I go on?')"

echo 'keep-going: a session with its marker'
on s1
tl_eq 'a message ending in ? is sent back' block "$(blocks "$(stop s1 'Done with the parser. Go on with the tests?')")"
tl_eq 'a ? followed by spaces and markdown too' block "$(blocks "$(stop s1 '**Which one do you prefer?**  ')")"
for phrase in 'unless you object' 'shall I' 'do you want me to' 'should I' 'salvo que objetes' '¿sigo' '¿quieres que' '¿lo hago'; do
  tl_eq "the phrase \"$phrase\" is sent back" block "$(blocks "$(stop s1 "I am done with step 2; $phrase run step 3. Next is step 3.")")"
done
tl_eq 'a phrase matches without case' block "$(blocks "$(stop s1 'Step 3 is next. Unless You Object, I take it.')")"
tl_eq 'a phrase after a space, with no closing ?, is sent back' block "$(blocks "$(stop s1 'Hecho el paso 2, texto ¿sigo con esto')")"
tl_eq 'a phrase inside a word does not' '' "$(stop s1 'It should include the tests. Done.')"
tl_eq 'a message that asks nothing passes' '' "$(stop s1 'All steps are done and the pull request is ready.')"
tl_eq 'a Needs: line passes' '' "$(stop s1 "$(printf 'Stopped at the deploy.\nNeeds: a person runs the migration in production.\nShall I wait?')")"
tl_eq 'a Necesita: line passes' '' "$(stop s1 "$(printf 'Parado en el deploy.\n**Necesita:** una persona corre la migración.\n¿Sigo?')")"
tl_eq 'a Needs: none line does not count' block "$(blocks "$(stop s1 "$(printf '**Done:** the parser\n**Needs:** none\nShall I push?')")")"
tl_eq 'nor Necesita: nada, nor an empty one' 'block|block' "$(blocks "$(stop s1 "$(printf 'Necesita: nada.\n¿Sigo?')")")|$(blocks "$(stop s1 "$(printf 'Shall I go on.\nNeeds:')")")"
for none in '**Needs: none**' 'Needs: `none`' 'Needs: _none_' 'Needs: none, shall I push' 'Necesita: nada, ¿sigo'; do
  tl_eq "none with marks or more after it does not count: $none" block "$(blocks "$(stop s1 "$(printf 'Done.\n%s\nGo on?' "$none")")")"
done
for asks in 'Done.\n**Needs:**\nShall I push?' 'Needs: none. Shall I push?' 'Needs: none — going on?' 'Done.\n**Needs:**\n1. none\nGo on?'; do
  tl_eq "no gate, sent back: $asks" block "$(blocks "$(stop s1 "$(printf "$asks")")")"
done
for gate in '**Necesita:** ¿quién aprueba el deploy a producción?\n¿Sigo?' 'Needs: (prod) access to the database\nGo on?' 'Stopped.\r\nNeeds: a person runs the migration.\r\nShall I wait?' '**Needs:**\n- none\n- a person approves the deploy\nShall I wait?' '**Needs:**\n2) a person approves the deploy\nShall I wait?'; do
  tl_eq "a gate, passes: $gate" '' "$(stop s1 "$(printf "$gate")")"
done
tl_eq 'a Needs: label with its gate on the next line passes' '' "$(stop s1 "$(printf 'Stopped before the deploy.\n**Needs:**\n\n- a person runs the migration in production\nShall I wait?')")"
tl_eq 'Needs: in the middle of a line does not count' block "$(blocks "$(stop s1 'It still Needs: a review. Go on?')")"
tl_eq 'stop_hook_active true passes' '' "$(stop s1 'Go on?' '{"stop_hook_active":true}')"
tl_eq 'a running background task passes' '' "$(stop s1 'Go on?' '{"background_tasks":[{"id":"t1","type":"subagent","status":"running","description":"review"}]}')"
tl_eq 'a scheduled wakeup passes' '' "$(stop s1 'Go on?' '{"session_crons":[{"id":"c1","schedule":"*/5 * * * *","recurring":true,"prompt":"check"}]}')"
tl_eq 'empty lists of both are sent back' block "$(blocks "$(stop s1 'Go on?' '{"background_tasks":[],"session_crons":[]}')")"
reason="$(stop s1 'Go on?' | node -e 'process.stdout.write(JSON.parse(require("fs").readFileSync(0, "utf8")).reason)')"
tl_has 'the reason says to take the default' 'take the default, note it for the final report, and go on' "$reason"
tl_has 'and how to ask for a hard gate' '`Needs: <the gate and what a person must do>`' "$reason"

echo 'keep-going: the double run'
rm -rf "$seen"
first="$(payload s1 'Twice the same stop?' | bash "$HOOK")"
second="$(payload s1 'Twice the same stop?' | bash "$HOOK")"
tl_eq 'two runs of one stop give one block' 'block|' "$(blocks "$first")|$second"
tl_eq 'another message of the same session is its own stop' block "$(blocks "$(payload s1 'Another stop?' | bash "$HOOK")")"

echo 'keep-going: the transcript'
transcript="$TL_TMP/transcript.jsonl"
{
  printf '%s\n' '{"type":"user","message":{"role":"user","content":"go"}}'
  printf '%s\n' '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Done. Shall I push?"}]}}'
  printf '%s\n' '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","id":"x","name":"Bash","input":{}}]}}'
} > "$transcript"
from_transcript="$(printf '{"last_assistant_message":null,"transcript_path":"%s"}' "$transcript")"
tl_eq 'without last_assistant_message the transcript is read' block "$(blocks "$(stop s1 '' "$from_transcript")")"
printf '%s\n' '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"All done."}]}}' >> "$transcript"
tl_eq '  its last assistant text decides' '' "$(stop s1 '' "$from_transcript")"
tl_eq 'an unreadable transcript passes' '' "$(stop s1 '' '{"last_assistant_message":null,"transcript_path":"/nonexistent/t.jsonl"}')"

echo 'keep-going: the age of a marker'
on s3
touch -t 202001010000 "$markers/s3"
tl_eq 'a marker older than 24 hours does not count' '' "$(stop s3 'Go on?')"
tl_eq '  and is removed' no "$([ -e "$markers/s3" ] && echo yes || echo no)"

echo 'keep-going: autonomy.level'
git config -f trellis.config autonomy.level autonomous
tl_eq 'autonomous with no marker is sent back' block "$(blocks "$(stop s9 'Go on?')")"
git config -f trellis.config project.locale es
reason="$(stop s9 '¿Sigo?' | node -e 'process.stdout.write(JSON.parse(require("fs").readFileSync(0, "utf8")).reason)')"
tl_has 'the reason is in the locale of the project' '`Necesita: ' "$reason"
git config -f trellis.config --remove-section project
git config -f trellis.config --remove-section autonomy

echo 'keep-going: errors let the stop through'
out="$(printf 'not json' | bash "$HOOK")"; code=$?
tl_eq 'an unreadable payload passes with exit 0' '|0' "$out|$code"
out="$(printf '' | bash "$HOOK")"; code=$?
tl_eq 'an empty one too' '|0' "$out|$code"
printf '[broken' > trellis.config
out="$(stop s1 'Go on?')"; code=$?
tl_eq 'a config that does not parse passes with exit 0' '|0' "$out|$code"
rm -f trellis.config
out="$(cd / && payload s1 'Go on?' | sed "s#\"cwd\":\"[^\"]*\"#\"cwd\":\"$TL_TMP/nowhere\"#" | bash "$HOOK")"; code=$?
tl_eq 'a cwd outside a repository passes with exit 0' '|0' "$out|$code"

tl_done
