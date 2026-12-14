#!/usr/bin/env bash
# Exercises templates/githooks/ installed in a project: the release branch, the ratchet, the commit
# message, the branch name on push, the private names of a public project, and the pass-through when
# trellis cannot be found.
. "$(dirname "$0")/../lib/testlib.sh"

bin="$TL_TMP/bin"
mkdir -p "$bin"
ln -s "$TRELLIS" "$bin/trellis"

origin="$TL_TMP/origin.git"
git init -q --bare "$origin"
repo="$(tl_repo)"
cd "$repo" || exit 1
git remote add origin "$origin"
mkdir .githooks
cp "$TRELLIS_ROOT"/templates/githooks/* .githooks/
cp "$TRELLIS_ROOT/lib/find-trellis.sh" .githooks/find-trellis.sh
printf '[git]\n\treleaseBranch = main\n' > trellis.config
printf '# Project\n\n<!-- trellis:method -->\n<!-- /trellis:method -->\n' > CLAUDE.md
bash "$TRELLIS" sync > /dev/null
git add -A && git commit -q -m 'chore: setup (#1)'
git config core.hooksPath .githooks

commit() { PATH="$bin:$PATH" git commit -q "$@" > "$TL_TMP/out.txt" 2>&1; echo $?; }

printf '\npre-commit\n'
printf 'z\n' > z.txt && git add -A
tl_eq 'a commit on the release branch is refused' '1' "$(commit -m 'chore: z (#1)')"
git config -f trellis.config git.releaseBranch other
tl_eq '  also with the release branch renamed but not staged' '1' "$(commit -m 'chore: z (#1)')"
tl_has '  from the staged config' 'no commit on main' "$(cat "$TL_TMP/out.txt")"
git config -f trellis.config git.releaseBranch main
git switch -q -c 1-setup
tl_eq 'a commit on an issue branch passes' '0' "$(commit -m 'chore: z (#1)')"
mkdir lib && printf '// ignore: unused_import\nvoid main() {}\n' > lib/main.dart && git add -A
tl_eq 'a new Dart // ignore: is refused by the ratchet' '1' "$(commit -m 'feat: main (#1)')"
tl_has 'with what regresses' 'adds 1 suppression' "$(cat "$TL_TMP/out.txt")"
printf 'void main() {}\n' > lib/main.dart && git add -A
tl_eq 'the clean version passes' '0' "$(commit -m 'feat: main (#1)')"

mkdir app && printf '# App\n\nThe app no longer uses the cache.\n' > app/CLAUDE.md && git add -A
tl_eq 'a narrative line in a CLAUDE.md is refused by the hygiene' '1' "$(commit -m 'docs: app (#1)')"
tl_has 'and named' 'narrates history' "$(cat "$TL_TMP/out.txt")"
cp trellis.config "$TL_TMP/good.config"
git config -f trellis.config hooks.hygiene off
tl_eq 'hooks.hygiene = off left unstaged still runs the hygiene' '1' "$(commit -m 'docs: app (#1)')"
tl_has '  of the staged config' 'narrates history' "$(cat "$TL_TMP/out.txt")"
git add trellis.config
tl_eq 'staged, the ratchet asks for the setback' '1' "$(commit -m 'docs: app (#1)')"
git config branch.1-setup.ratchet-loosened true
tl_eq 'with it confirmed it passes' '0' "$(commit -m 'docs: app (#1)')"
git config --unset branch.1-setup.ratchet-loosened
cp "$TL_TMP/good.config" trellis.config
git add trellis.config
git rm -q -r app && git commit -q --no-verify -m 'docs: no app (#1)'

printf 'v\n' > v.txt && git add v.txt
git config -f trellis.config command.preCommit first
git config -f trellis.config --add command.preCommit second
git config -f trellis.config command.first.run 'echo first > "$PWD/order.txt"'
git config -f trellis.config command.second.run 'echo second >> order.txt; exit 3'
git add trellis.config
tl_eq 'a command.preCommit that fails refuses the commit' '1' "$(commit -m 'chore: v (#1)')"
tl_has '  naming it' 'command.preCommit second failed' "$(cat "$TL_TMP/out.txt")"
tl_eq '  after the ones before it, in order, from the top level' 'first second' "$(tr '\n' ' ' < order.txt | sed 's/ $//')"
git config -f trellis.config --unset-all command.preCommit
tl_eq 'one dropped from the config but not from the stage still runs' '1' "$(commit -m 'chore: v (#1)')"
tl_has '  the staged one' 'command.preCommit second failed' "$(cat "$TL_TMP/out.txt")"
git add trellis.config
git config -f trellis.config command.preCommit first
git config -f trellis.config --add command.preCommit second
git config -f trellis.config --unset command.second.run
git add trellis.config
tl_eq 'one without run refuses it' '1' "$(commit -m 'chore: v (#1)')"
tl_has '  and says so' 'has no [command "second"] run' "$(cat "$TL_TMP/out.txt")"
git config -f trellis.config command.second.run 'true'
git add trellis.config
tl_eq 'one that passes lets it through' '0' "$(commit -m 'chore: v (#1)')"
printf '' > "$TL_TMP/empty.config"
rm -f order.txt && printf 'o\n' > o.txt && git add o.txt
rc="$(TRELLIS_CONFIG="$TL_TMP/empty.config" commit -m 'chore: v (#1)')"
tl_eq 'an exported TRELLIS_CONFIG does not skip the staged ones' '0 first' "$rc $(cat order.txt 2>/dev/null)"
rm -f order.txt
cp "$TL_TMP/good.config" trellis.config
git add trellis.config && git commit -q --no-verify -m 'chore: config (#1)'

git config -f trellis.config command.secretScan sc
git config -f trellis.config command.sc.run 'false'
git add trellis.config && git commit -q --no-verify -m 'chore: scan (#1)'
git config -f trellis.config --unset command.secretScan
printf 's\n' > s.txt && git add s.txt
tl_eq 'a secret scan dropped from the config but not from the stage still runs' '1' "$(commit -m 'chore: s (#1)')"
tl_has '  and refuses' 'the secret scan (false) failed' "$(cat "$TL_TMP/out.txt")"
cp "$TL_TMP/good.config" trellis.config
git add trellis.config && git commit -q --no-verify -m 'chore: no scan (#1)'

cp trellis.config "$TL_TMP/good.config"
printf '[git\n' > trellis.config
printf 'w\n' > w.txt && git add w.txt
tl_eq 'a config that does not parse refuses the commit' '1' "$(commit -m 'chore: w (#1)')"
tl_has 'naming the parse error' 'does not parse' "$(cat "$TL_TMP/out.txt")"
cp "$TL_TMP/good.config" trellis.config
git rm -q --cached w.txt && rm w.txt

printf '\nthe copy\n'
tl_copy "$(tl_upstream)"
git add -A
tl_eq 'a whole copy passes' '0' "$(commit -m 'chore: the copy (#1)')"
printf '# x\n' >> .trellis/lib/schema && git add -A
tl_eq 'a copy edited by hand is refused' '1' "$(commit -m 'chore: edit (#1)')"
tl_has 'naming the file' '.trellis/lib/schema' "$(cat "$TL_TMP/out.txt")"
git reset -q --hard
tl_eq 'the copy is the one found, without a PATH or a plugin that has it' "$repo/.trellis/bin/trellis" "$(. "$TRELLIS_ROOT/lib/find-trellis.sh"; PATH="$(dirname "$(command -v node)"):/usr/bin:/bin" find_trellis)"
tl_eq 'before the one of the PATH' "$repo/.trellis/bin/trellis" "$(. "$TRELLIS_ROOT/lib/find-trellis.sh"; PATH="$bin:$PATH" find_trellis)"
tl_eq 'from a folder of the project too' "$repo/.trellis/bin/trellis" "$(cd lib && . "$TRELLIS_ROOT/lib/find-trellis.sh"; PATH="$bin:$PATH" find_trellis)"
chmod -x .trellis/bin/trellis
printf 'w\n' > w.txt && git add w.txt
tl_eq 'a command that cannot run refuses the commit: no other one stands for it' '1' "$(commit -m 'chore: w (#1)')"
git reset -q --hard && rm -f w.txt
git rm -rq .trellis
tl_eq 'a commit that removes the copy is refused' '1' "$(commit -m 'chore: gone (#1)')"
git reset -q --hard

printf '\ncommit-msg\n'
printf 'x\n' > a.txt && git add -A
tl_eq 'an AI attribution is refused' '1' "$(commit -m 'feat: a (#1)' -m 'Co-Authored-By: Claude <noreply@anthropic.com>')"
tl_eq 'a shapeless message is refused' '1' "$(commit -m 'stuff')"
tl_eq 'a good message passes' '0' "$(commit -m 'feat: a (#1)')"

printf '\npre-push\n'
push() { PATH="$bin:$PATH" git push -q origin "$@" > "$TL_TMP/out.txt" 2>&1; echo $?; }
tl_eq 'an issue branch is pushed' '0' "$(push 1-setup)"
git branch feature/x
tl_eq 'a branch out of git.issueBranch is refused' '1' "$(push feature/x)"
tl_eq 'the release branch is a person'"'"'s to push' '0' "$(push main)"
git branch staging
tl_eq 'a branch that is not protected nor an issue branch is refused' '1' "$(push staging)"
cp trellis.config "$TL_TMP/good.config"
git config -f trellis.config --add git.protected main
git config -f trellis.config --add git.protected staging
tl_eq 'every git.protected branch is a person'"'"'s to push' '0' "$(push staging)"
tl_eq '  and the others are still judged' '1' "$(push feature/x)"
cp "$TL_TMP/good.config" trellis.config

printf '\na public project\n'
list="$HOME/.config/trellis/private-names"
mkdir -p "$(dirname "$list")" && printf 'acme\n' > "$list"
printf 'an acme\n' > c.txt && git add -A
tl_eq 'a project that is not one publishes what it wants' '0' "$(commit -m 'feat: the acme (#1)')"
tl_eq '  its branches too' '0' "$(push 1-setup:refs/heads/1-acme)"
git config -f trellis.config project.public true
git add -A && git commit -q --no-verify -m 'chore: public (#1)'
printf 'the acme\n' >> c.txt && git add -A
tl_eq 'an added line with a private name is refused' '1' "$(commit -m 'feat: c (#1)')"
tl_has '  and named' 'private-names: c.txt:2: "acme"' "$(cat "$TL_TMP/out.txt")"
git reset -q --hard
git rm -q c.txt
tl_eq 'a removed one passes' '0' "$(commit -m 'feat: no c (#1)')"
printf 'x\n' > acme.txt && git add -A
tl_eq 'a path is refused' '1' "$(commit -m 'feat: path (#1)')"
tl_has '  and named' 'the path acme.txt' "$(cat "$TL_TMP/out.txt")"
git reset -q --hard
printf 'x\n' > d.txt && git add -A
tl_eq 'a message is refused' '1' "$(commit -m 'feat: the acme (#1)')"
tl_has '  and named' 'the text, line 1: "acme"' "$(cat "$TL_TMP/out.txt")"
tl_eq '  its body too' '1' "$(commit -m 'feat: d (#1)' -m 'Of acme.')"
tl_eq '  and a line of it that starts as a comment' '1' "$(commit -m 'feat: d (#1)' -m '# acme')"
printf 'feat: d caf\351 acme (#1)\n' > "$TL_TMP/latin1"
tl_eq '  and one that is not UTF-8' '1' "$(LC_ALL=en_US.UTF-8 commit -F "$TL_TMP/latin1")"
tl_has '  which is named too' 'the text, line 1: "acme"' "$(cat "$TL_TMP/out.txt")"
printf 'acme\n' > d.txt && git add -A && git commit -q --no-verify -m 'chore: d (#1)'
printf 'x\n' > d.txt && git add -A
# An editor that writes the subject above what git put in the message, with the diff of --verbose.
printf '#!/bin/sh\nprintf "feat: d (#1)\\n" | cat - "$1" > "$1.new" && mv "$1.new" "$1"\n' > "$TL_TMP/editor" && chmod +x "$TL_TMP/editor"
tl_eq 'the diff that --verbose puts under the message is not the message' '0' "$(GIT_EDITOR="$TL_TMP/editor" commit --verbose)"
git mv d.txt e.txt && printf 'x\n' > acme.txt && git add -A && git commit -q --no-verify -m 'chore: e (#1)'
git rm -q acme.txt
tl_eq 'nor are the files git lists in it' '0' "$(GIT_EDITOR="$TL_TMP/editor" commit)"
tl_eq 'a branch is refused' '1' "$(push HEAD:refs/heads/2-acme)"
tl_has '  and named' 'private-names: the text, line 1: "acme"' "$(cat "$TL_TMP/out.txt")"
tl_eq '  by the name it takes' '1' "$(push 1-setup:refs/heads/2-acme)"
git branch 3-acme
tl_eq '  and not by the one it has here' '0' "$(push 3-acme:refs/heads/3-thing)"
tl_eq 'deleting a branch is not judged' '0' "$(push --delete 1-acme)"
tl_eq 'another branch passes' '0' "$(push 1-setup)"
printf 'y\n' > d2.txt && git add -A
mkdir -p "$TL_TMP/nosed" && printf '#!/bin/sh\nexit 4\n' > "$TL_TMP/nosed/sed" && chmod +x "$TL_TMP/nosed/sed"
tl_eq 'a message that could not be read is refused' '1' "$(PATH="$TL_TMP/nosed:$PATH" commit -m 'feat: d (#1)')"
tl_has '  and says so' 'commit-msg: the message could not be read' "$(cat "$TL_TMP/out.txt")"
git reset -q --hard
rm "$list"
printf 'an acme\n' > c.txt && git add -A
tl_eq 'without a list it goes on' '0' "$(commit -m 'feat: the acme (#1)')"
tl_has '  and says so' 'no list of private names' "$(cat "$TL_TMP/out.txt")"

printf '\nthe repository of trellis\n'
own="$(tl_upstream)"
cd "$own" || exit 1
mkdir -p .githooks && cp "$TRELLIS_ROOT"/templates/githooks/* .githooks/
printf '[project]\n\tname = trellis\n' > trellis.config
printf '# Project\n\n<!-- trellis:method -->\n<!-- /trellis:method -->\n' > CLAUDE.md
rm -rf .claude TESTING.md
bash bin/trellis sync > /dev/null && bash bin/trellis hygiene --freeze > /dev/null
git add -A && git commit -q --no-verify -m 'chore: setup (#1)'
git config core.hooksPath .githooks
git worktree add -q "$TL_TMP/wt" -b 2-wt
cd "$TL_TMP/wt" || exit 1
found() { (. "$TRELLIS_ROOT/lib/find-trellis.sh"; PATH="$1" find_trellis); }
tl_eq 'its command is the one of the worktree, before the one of the PATH' "$TL_TMP/wt/bin/trellis" "$(found "$own/bin:$PATH")"
tl_eq 'from a folder of it too' "$TL_TMP/wt/bin/trellis" "$(cd lib && found "$own/bin:$PATH")"
tl_eq 'it is not found without node, which runs it' '' "$(found /usr/bin:/bin)"
own_commit() { PATH="$own/bin:$PATH" git commit -q "$@" > "$TL_TMP/out.txt" 2>&1; echo $?; }
printf 'x\n' > x.md && git add -A
tl_eq 'a commit of the worktree passes' '0' "$(own_commit -m 'docs: x (#2)')"
printf 'console.log("the hygiene of the worktree");\nprocess.exit(1);\n' > hygiene/hygiene.mjs
printf 'y\n' >> x.md && git add x.md
tl_eq 'the git hooks run its code' '1' "$(own_commit -m 'docs: y (#2)')"
tl_has 'and not the one of the PATH' 'the hygiene of the worktree' "$(cat "$TL_TMP/out.txt")"
printf '{"name": "another"}\n' > .claude-plugin/plugin.json
tl_eq 'a project with another name is not trellis' "$own/bin/trellis" "$(found "$own/bin:$PATH")"
printf '{"name": "another", "author": {"name": "trellis"}}\n' > .claude-plugin/plugin.json
tl_eq 'nor one whose author has the name' "$own/bin/trellis" "$(found "$own/bin:$PATH")"
for hook in pre-commit commit-msg pre-push; do
  tl_eq "its $hook is the one of the template" '0' "$(cmp -s "$TRELLIS_ROOT/templates/githooks/$hook" "$TRELLIS_ROOT/.githooks/$hook" && [ -x "$TRELLIS_ROOT/.githooks/$hook" ]; echo $?)"
done
cd "$repo" || exit 1

printf '\nwithout trellis\n'
printf 'y\n' > b.txt && git add -A
tl_eq 'the copy is not found without node, which runs it' '' "$(. "$TRELLIS_ROOT/lib/find-trellis.sh"; PATH=/usr/bin:/bin find_trellis)"
tl_eq 'the hooks let the commit through' '0' "$(PATH="/usr/bin:/bin" git commit -q -m 'whatever' > "$TL_TMP/out.txt" 2>&1; echo $?)"
tl_has 'and warn' 'trellis not found' "$(cat "$TL_TMP/out.txt")"

tl_done
