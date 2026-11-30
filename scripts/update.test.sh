#!/usr/bin/env bash
# Exercises scripts/update.sh against a local upstream: the first copy, an upgrade, what stops it,
# the refs it takes, and that no test is copied.
. "$(dirname "$0")/../lib/testlib.sh"

upstream="$(tl_upstream)"
up() { git -C "$upstream" "$@"; }
sha1="$(up rev-parse HEAD)"

repo="$(tl_repo)"
cd "$repo" || exit 1
git config -f trellis.config trellis.upstream "$upstream"
git config -f trellis.config tracker.kind none
mkdir -p .claude/skills/trellis-own .claude/agents
printf '# Own\n' > .claude/skills/trellis-own/SKILL.md
printf '# Project\n\n<!-- trellis:method -->\n<!-- /trellis:method -->\n' > CLAUDE.md
git add -A && git commit -q -m 'chore: setup (#1)'

OUT="$TL_TMP/out.txt"
update() { bash "$TRELLIS" update "$@" > "$OUT" 2>&1; echo $?; }
out() { cat "$OUT"; }
sha_of() { node -e 'process.stdout.write(require("crypto").createHash("sha256").update(require("fs").readFileSync(process.argv[1])).digest("hex"))' "$1"; }
tracked() { git status --porcelain -uall; }

printf '\nrefs\n'
tl_eq 'no ref is a usage error' '2' "$(update)"
tl_eq 'an unknown ref is refused' '1' "$(update v9)"
tl_has 'and named' 'v9' "$(out)"
tl_eq 'a branch is not a pin' '1' "$(update main)"
tl_eq 'an unknown sha is refused' '1' "$(update 0123456789012345678901234567890123456789)"
tl_eq 'nothing was written' '' "$(tracked)"
git config -f trellis.config trellis.upstream "$TL_TMP/nowhere"
tl_eq 'an upstream that does not answer is refused' '1' "$(update v1)"
git config -f trellis.config trellis.upstream "$upstream"

printf '\nfirst copy\n'
tl_eq 'a tag is copied' '0' "$(update v1)"
tl_eq 'VERSION holds the version and the full sha' "$(node -p "require('$TRELLIS_ROOT/.claude-plugin/plugin.json').version") $sha1" "$(cat .trellis/VERSION)"
for f in bin/trellis hooks/guard-git.sh lib/schema scripts/update.sh hygiene/hygiene.mjs method/es.md templates/en/issue.md templates/githooks/pre-commit LICENSE; do
  tl_eq "$f is the upstream's" "$(sha_of "$upstream/$f")" "$(sha_of ".trellis/$f")"
done
tl_eq 'bin/trellis can be executed' 'yes' "$([ -x .trellis/bin/trellis ] && echo yes)"
tl_eq 'no test is copied' '' "$(find .trellis -name '*.test.*' -o -name 'testlib.sh')"
tl_eq 'nor hooks.json' '' "$(find .trellis -name hooks.json)"
tl_eq 'nor what is not runtime' 'LICENSE MANIFEST VERSION bin hooks hygiene lib method scripts templates' "$(ls .trellis | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//')"
tl_eq 'the skills, all but init' 'trellis-debugging trellis-merge trellis-own trellis-retro trellis-scaffold trellis-work' "$(ls .claude/skills | tr '\n' ' ' | sed 's/ $//')"
tl_eq 'the agents' 'trellis-plan-check.md trellis-plan-reviewer.md' "$(ls .claude/agents | tr '\n' ' ' | sed 's/ $//')"
tl_eq 'a skill carries the name of its folder' 'name: trellis-retro' "$(sed -n 2p .claude/skills/trellis-retro/SKILL.md)"
tl_eq 'and the rest of the source' "$(sed -n '3,$p' "$upstream/skills/retro/SKILL.md")" "$(sed -n '3,$p' .claude/skills/trellis-retro/SKILL.md)"
tl_eq 'an agent carries the name of its file' 'name: trellis-plan-reviewer' "$(sed -n 2p .claude/agents/trellis-plan-reviewer.md)"
listed="$(sed 's/^[0-9a-f]*  //' .trellis/MANIFEST)"
tl_eq 'the manifest lists every file written' "$( (find .trellis -type f; find .claude/skills .claude/agents -type f) | grep -v -e MANIFEST -e trellis-own | LC_ALL=C sort)" "$(printf '%s\n' "$listed" | LC_ALL=C sort)"
tl_eq 'with its sha256' "$(sha_of .trellis/lib/schema)  .trellis/lib/schema" "$(grep '/lib/schema$' .trellis/MANIFEST)"
tl_has 'it ends with sync, run from the new copy' '## Working method' "$(cat CLAUDE.md)"
tl_has 'it reminds the second look at the local lessons' 'update: the local lessons merged since the previous copy get a second look with /trellis-retro local' "$(out)"
tl_eq 'the copy runs' 'main' "$(.trellis/bin/trellis config get git.releaseBranch)"
tl_has 'a skill of the project is left as it is' '# Own' "$(cat .claude/skills/trellis-own/SKILL.md)"
git add -A && git commit -q -m 'chore: the copy (#1)'
tl_eq 'the same ref again changes nothing' '0' "$(update "$sha1")"
tl_eq 'not a file' '' "$(tracked)"
tl_eq 'a short sha is resolved' '0' "$(update "$(printf '%.10s' "$sha1")")"
tl_has 'to the full one' "$sha1" "$(cat .trellis/VERSION)"

printf '\nupgrade\n'
mkdir -p .github/workflows
{ sed "s|{{sha}}|$sha1|; s|{{trellis.upstream}}|x/y|" "$TRELLIS_ROOT/templates/workflows/trellis.yml"; printf '# another: 0123456789012345678901234567890123456789\r\n'; } > .github/workflows/trellis.yml
workflow="$(cat .github/workflows/trellis.yml)"
git add -A && git commit -q -m 'chore: the workflow (#1)'
up rm -q lib/style.mjs skills/debugging/SKILL.md
printf 'new\n' > "$upstream/lib/new.txt"
printf '\n' >> "$upstream/lib/schema"
up add -A && up commit -q -m 'chore: second (#1)'
up tag -a v2 -m v2
sha2="$(up rev-parse HEAD)"
tl_eq 'an annotated tag, run by the copy itself' '0' "$(bash .trellis/bin/trellis update v2 > "$OUT" 2>&1; echo $?)"
tl_has 'is its commit' "$sha2" "$(cat .trellis/VERSION)"
tl_eq 'the workflow calls the new sha, in its four places' '4' "$(grep -c "$sha2" .github/workflows/trellis.yml)"
tl_eq 'and the rest of it stays' "$workflow" "$(sed "s/$sha2/$sha1/" .github/workflows/trellis.yml)"
tl_has 'which the update says' '.github/workflows/trellis.yml calls the new sha' "$(out)"
tl_lacks 'the sha of another action stays' "$sha2" "$(grep another .github/workflows/trellis.yml)"
tl_eq 'a file gone upstream is removed' 'no' "$([ -e .trellis/lib/style.mjs ] && echo yes || echo no)"
tl_eq 'a skill gone upstream too, with its folder' 'no' "$([ -e .claude/skills/trellis-debugging ] && echo yes || echo no)"
tl_eq 'a new file is written' 'new' "$(cat .trellis/lib/new.txt)"
tl_eq 'a changed one is changed' "$(sha_of "$upstream/lib/schema")" "$(sha_of .trellis/lib/schema)"
tl_eq 'the skill of the project stays' 'yes' "$([ -f .claude/skills/trellis-own/SKILL.md ] && echo yes)"
git add -A && git commit -q -m 'chore: upgrade (#1)'

printf '\na copy edited by hand\n'
# What a message says of .claude beyond a copied file, or a command that discards changes.
folders() { grep -E '\.claude/?([^/a-z]|$)|git (checkout|restore|reset|clean)' "$OUT"; }
restore() { git reset -q --hard && git clean -qfd; }
printf '# edit\n' >> .trellis/hooks/guard-git.sh
printf 'x\n' >> .claude/agents/trellis-plan-check.md
before="$(tracked)"
tl_eq 'stops the update' '1' "$(update v1)"
tl_has 'naming the file' '.trellis/hooks/guard-git.sh' "$(out)"
tl_has 'and the copied agent' '.claude/agents/trellis-plan-check.md' "$(out)"
tl_has 'saying how to go on' 'Restore those files from git' "$(out)"
tl_has 'and, for a copy that was never committed, what is deleted' 'If .trellis/ was never committed, delete the whole .trellis/ and run the update again' "$(out)"
tl_eq 'and naming no folder of the project' '' "$(folders)"
tl_eq 'and nothing else changes' "$before" "$(tracked)"
restore
rm .trellis/lib/schema
tl_eq 'a missing file stops it' '1' "$(update v1)"
restore
printf 'x\n' > .trellis/lib/extra.sh
tl_eq 'an extra file stops it' '1' "$(update v1)"
restore
rm .trellis/MANIFEST
tl_eq 'a copy without its manifest stops it' '1' "$(update v1)"
tl_has 'naming the manifest' '.trellis/MANIFEST is not there' "$(out)"
tl_has 'saying how to go on' 'delete .trellis/ if it was never committed' "$(out)"
tl_eq 'and naming no folder of the project' '' "$(folders)"
tl_lacks 'and not calling it an edit' 'edited' "$(out)"
rm -r .trellis
tl_eq 'and then it is written' '0' "$(update v1)"
restore
printf '%s  CLAUDE.md\n' "$(sha_of CLAUDE.md)" >> .trellis/MANIFEST
tl_eq 'a manifest naming a file that is not of a copy stops it' '1' "$(update v1)"
tl_eq 'and that file is not removed' 'yes' "$([ -f CLAUDE.md ] && echo yes)"
restore

printf '\nwhat a project does without: copy.without (#48)\n'
verify() { bash "$TRELLIS" verify "$@" > "$OUT" 2>&1; echo $?; }
has() { if [ -e "$1" ]; then echo yes; else echo no; fi; }
manifest="$(cat .trellis/MANIFEST)"
git config -f trellis.config --add copy.without trellis-work
git config -f trellis.config --add copy.without trellis-plan-check
git config -f trellis.config --add copy.without ''
tl_eq 'the key added to a copy that has them fails verify' '1' "$(verify)"
tl_eq 'the update passes' '0' "$(update v2)"
tl_eq 'a skill the previous copy wrote goes, with its folder' 'no' "$(has .claude/skills/trellis-work)"
tl_eq 'and an agent' 'no' "$(has .claude/agents/trellis-plan-check.md)"
tl_eq 'and nothing else' ' D .claude/agents/trellis-plan-check.md| D .claude/skills/trellis-work/SKILL.md| M .trellis/MANIFEST| M trellis.config|' "$(tracked | tr '\n' '|')"
tl_eq 'the manifest is the one of before without them' "$(printf '%s\n' "$manifest" | grep -v -e '/trellis-work/' -e '/trellis-plan-check')" "$(cat .trellis/MANIFEST)"
tl_eq 'verify passes' '0' "$(verify)"
tl_eq 'and against the upstream' '0' "$(verify --upstream)"
tl_eq 'the same update again passes' '0' "$(update v2)"
mkdir .claude/skills/trellis-work
printf '# Mine\n' > .claude/skills/trellis-work/SKILL.md
cp "$upstream/agents/plan-check.md" .claude/agents/trellis-plan-check.md
tl_eq 'a skill of the project with the name of one left out stops nothing' '0' "$(update v2)"
tl_eq 'and stays' '# Mine' "$(cat .claude/skills/trellis-work/SKILL.md)"
tl_eq 'and so does an agent' "$(cat "$upstream/agents/plan-check.md")" "$(cat .claude/agents/trellis-plan-check.md)"
tl_eq 'verify says nothing of them' '0' "$(verify)"
tl_eq 'nor against the upstream' '0' "$(verify --upstream)"
restore
git config -f trellis.config copy.without trellis-work
rm -rf .trellis .claude/skills/trellis-merge .claude/skills/trellis-retro .claude/skills/trellis-scaffold .claude/skills/trellis-work .claude/agents
tl_eq 'a first copy passes' '0' "$(update v2)"
tl_eq 'without what is left out' 'no' "$(has .claude/skills/trellis-work)"
tl_eq 'and with the rest' 'yes' "$(has .claude/agents/trellis-plan-check.md)"
git config -f trellis.config --unset copy.without
tl_eq 'the key taken out' '0' "$(update v2)"
tl_eq 'brings the copy of before back, byte by byte' '' "$(tracked | grep -v trellis.config)"
restore
for name in work trellis-init .claude/skills/trellis-work/SKILL.md trellis-debugging; do
  git config -f trellis.config --replace-all copy.without trellis-work
  git config -f trellis.config --add copy.without "$name"
  tl_eq "a name that is none of the version stops the update: $name" '1' "$(update v2)"
  tl_has '  which names it' "copy.without names $name, which is no skill or agent" "$(out)"
  tl_has '  and lists the ones there are' 'trellis-merge, trellis-plan-check, trellis-plan-reviewer, trellis-retro, trellis-scaffold, trellis-work' "$(out)"
  tl_eq '  and nothing is written' ' M trellis.config' "$(tracked)"
  restore
done
git config -f trellis.config copy.without trellis-debugging
tl_eq 'the names are the ones of the version that is copied' '0' "$(update v1)"
restore
git config -f trellis.config copy.without trellis-work
printf 'x\n' >> .claude/skills/trellis-work/SKILL.md
tl_eq 'one edited by hand stops the update, as any other' '1' "$(update v2)"
tl_has 'which names it' '.claude/skills/trellis-work/SKILL.md: is not the file that was copied' "$(out)"
tl_eq 'and it stays' 'yes' "$(has .claude/skills/trellis-work/SKILL.md)"
restore

printf '\nwhat is in the way\n'
git rm -rq .trellis .claude/skills/trellis-merge .claude/skills/trellis-retro .claude/skills/trellis-scaffold .claude/skills/trellis-work .claude/agents && git commit -q -m 'chore: no copy (#1)'
mkdir -p .claude/skills/trellis-merge && printf '# Mine\n' > .claude/skills/trellis-merge/SKILL.md
tl_eq 'a file of the project with the name of a copied one stops it' '1' "$(update v2)"
tl_has 'naming it' '.claude/skills/trellis-merge/SKILL.md' "$(out)"
tl_eq 'the file stays' '# Mine' "$(cat .claude/skills/trellis-merge/SKILL.md)"
restore
mkdir -p .claude/skills/trellis-merge && sed 's/^name: merge$/name: trellis-merge/' "$upstream/skills/merge/SKILL.md" > .claude/skills/trellis-merge/SKILL.md
printf 'x\n' > .claude/agents
tl_eq 'a file where a folder goes stops it' '1' "$(update v2)"
rm .claude/agents
tl_eq 'one equal to the copied one is not in the way' '0' "$(update v2)"
restore
printf 'bin/\n' > .gitignore
tl_eq 'a copy git would ignore stops it' '1' "$(update v2)"
tl_has 'naming a file' '.trellis/bin/trellis' "$(out)"
tl_eq 'and writes nothing' 'no' "$([ -e .trellis ] && echo yes || echo no)"
rm .gitignore
mkdir "$TL_TMP/outside" && ln -s "$TL_TMP/outside" .trellis
tl_eq 'a symbolic link on the way stops it' '1' "$(update v2)"
tl_eq 'and nothing is written through it' '' "$(ls "$TL_TMP/outside")"
rm .trellis
tl_eq 'with the way clear it is written' '0' "$(update v2)"

printf '\na ref without the copy\n'
up rm -q lib/copy.mjs && up commit -q -m 'chore: before the copy (#1)' && up tag v0
tl_eq 'a version that cannot be copied is refused' '1' "$(update v0)"
tl_has 'and why' 'v0' "$(out)"

tl_done
