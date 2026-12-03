# trellis

A replicable agentic harness for Claude Code: the always-loaded working method, git guards, hygiene of the instruction files, ratchets and project templates. A project commits a copy of a version of it, so the same files answer in every session, local or in the cloud. This repository follows the same rules, from its own tree, and is also a plugin and its marketplace, which only `/trellis:init` needs.

Base, the module of this repository, needs only git and node. The Cycle (issues, labels, review against the plan) and Autonomy (cloud routines, dispatcher, budget) modules are built on top of it. Of Cycle, this repository holds the mould of an issue's plan and its check, the check of the branch against that plan, the claim and the stop of an issue, the skill that works one until its pull request is ready, the follow-up of what it leaves, and the close of the issue when its pull request is merged; `tracker.kind = none` leaves them off.

## Install in a project

The plugin is installed only to run `/trellis:init`, which writes the copy; the project then works without it.

1. Claude Code 2.1.330 or later (the marketplace pinned by sha and the `--scope local` install need it).
2. In the project's main checkout, install the plugin at the **local** scope, pinned to a full sha of this repository (`<sha>` is the commit to adopt; `git ls-remote https://github.com/rologr35/trellis.git HEAD` prints the latest):

   ```sh
   claude plugin marketplace add rologr35/trellis@<sha> --scope local
   claude plugin install trellis@trellis --scope local
   ```

   Both write to `.claude/settings.local.json`, which git ignores, so the main checkout stays clean: `init` asks for it clean, on the integration branch.
3. `/trellis:init`: an interview, then, in a worktree, it writes the configuration, the templates and the copy, and ends with `trellis hygiene --freeze` and `trellis doctor`.
4. After the merge, remove the plugin: `claude plugin uninstall trellis@trellis --scope local`, and take `extraKnownMarketplaces.trellis` out of `.claude/settings.local.json`. With both, every hook runs twice, and `trellis doctor` warns.

The project's own linters and formatters must leave `.trellis/` out, in their own configuration: a file they rewrite is no longer the copied one, and `trellis verify` fails.

## The copy

`trellis update <tag|sha>` clones `trellis.upstream`, resolves the ref to a full sha and writes:

| Path | What it is |
|---|---|
| `.trellis/` | The runtime (`bin`, `hooks`, `lib`, `scripts`, `hygiene`, `method`, `templates`, `LICENSE`), without its tests. |
| `.trellis/VERSION` | The version and the full sha. |
| `.trellis/MANIFEST` | The sha256 of every file written, as `shasum -a 256 -c` reads it. |
| `.claude/skills/trellis-<name>/SKILL.md` | Every skill but `init`: `/trellis-work`, `/trellis-merge` and the rest. |
| `.claude/agents/trellis-<name>.md` | The agents: `trellis-plan-reviewer` and `trellis-plan-check`. |

What the previous copy had and the new one does not is removed. Nothing is written when the copy was edited by hand, when a file of the project has the name of a copied one, or when git ignores one: the files are named. The skills and agents of `copy.without` are not written, and the ones the previous copy wrote go; a name that is none of the version stops the update, which lists the ones there are. A branch is refused, because what it names changes. It ends with `trellis sync` run from the new copy, which writes in `.claude/settings.json` the `PreToolUse` hook of `guard-git` (matcher `Bash`), the `Notification` hook of `waiting`, the `SessionStart` hook of `trellis setup` and the deny `Edit(/.trellis/**)`; other hooks of the project are left as they are.

`trellis verify` fails when a file of the manifest is missing or changed, or `.trellis/` has another one, or the manifest lists what `copy.without` leaves out, which `trellis update` takes out. `--upstream` clones the sha of `VERSION` and compares with it, so a file and its manifest line changed together fail too; it does not ask for what `copy.without` leaves out, and fails on a name of it that is none of that version. `--staged` judges the index, its `trellis.config` included, and `--ref <sha>` requires that sha in `VERSION`. The pre-commit hook and `trellis hygiene` run the local form; the consumer CI runs `verify --upstream --ref` with the sha it is called with. The hygiene and the ratchet do not judge the files of the copy: they are not the project's.

To move to another version, in a pull request of its own: `trellis update <tag|sha>`, which also writes the new sha over the one of the previous copy in `.github/workflows/trellis.yml`, and the commit of everything. The update that runs is the one of the copy in the project: 0.6.0 does not write that file. There is nothing to install on a machine.

A project of 0.5.0 or earlier consumes the plugin. Its pull request with the first copy is written from a clone of this repository (`<clone>/bin/trellis update <tag|sha>`) and also:

- takes `extraKnownMarketplaces.trellis` and `enabledPlugins."trellis@trellis"` out of `.claude/settings.json`;
- takes `.githooks/` and `.github/workflows/trellis.yml` again from `templates/`, with the sha of `.trellis/VERSION`. From 0.5.0 on the workflow has the type `closed` and the job `closed`, without which `trellis doctor` warns that a merge made on GitHub closes no issue, and `pr-check` wants `Closes #<n>`, **Before merging** and **After merging** in the body of every pull request of an issue into the integration branch, the ones already open too;
- has as an item of **After merging** that each machine uninstalls the plugin: `claude plugin uninstall trellis@trellis --scope project`.

A project that moves to 0.8.0 writes the line `Lesson:` in the body of every pull request of an issue into the integration branch, the ones already open too: `pr-check` wants it. With `project.public = true` it also takes `.githooks/` again from `templates/githooks/`, as at 0.5.0: the hooks are the ones that call `trellis private-names`, and `trellis doctor` warns while they do not.

`trellis setup`, at the start of a session, asks in the background, once a day, for the tags of the upstream, and the next session says it when there is a newer one. It waits for no network and changes nothing: `trellis doctor` warns of the same.

## A project with its own way of writing

Each of these keys of `trellis.config` has as its default what trellis does without it. The ratchet stops the change that loosens one.

| Key | What it says |
|---|---|
| `pr.section` | The sections every pull request body has, in place of the two of the language. **Setback**, **Before merging** and **After merging** stay. |
| `pr.action` | What a top-level item of **Before merging** and **After merging** starts with, after its bullet, its check box and a backtick. |
| `style.bareReference` | `refuse` (the default) or `allow`: whether a `#N` stands in a sentence of a body, an issue or a commit. The issue of a commit stays required. |
| `issue.class` | `line` (the default) or `label`: with `label` the class of an issue is the one label S, M or L it has, and `trellis issue create` wants `--class`. |
| `command.pullRequestCheck`, `command.issueCheck`, `command.commitCheck` | The name of a `[command]` that judges what trellis does not: a pull request body, an issue or a commit message. |
| `command.doctorCheck` | The name of a `[command]` with the checks of the environment of the project, which `trellis doctor` runs after its own, from the top level and without `TRELLIS_FILE` or `TRELLIS_BRANCH`. The ratchet does not watch it. |

A check of the project runs after the one of trellis, also when that one fails, from the top level, with the text in the file of `TRELLIS_FILE` and the branch in `TRELLIS_BRANCH`; nothing is interpolated in its command. Its exit fails the check. Under CI it is the `ci` of the command when it has one, and there it is code of the branch, as `command.check` is: the job that runs it only reads, and the ratchet sees the key go, not what `run` says.

In `Gates:`, a text in parentheses after a name, or after `none`, is its reason.

### A project with a cycle of its own

| Key | What it says |
|---|---|
| `tracker.search` | Regular expressions of JavaScript, one per line of the key. A command of the session one of them matches is a search of the backlog for `guard-git`, besides `gh issue list --search` and `gh api search/issues`. One that does not compile, or that matches the empty string, `ls`, `git status` or a creation of an issue (`gh issue create`, `gh issue new`, `trellis issue create`), is none, and `trellis doctor` fails on it. Each value is tested against every command of the transcript inside the hook, without a limit of time: an expression that backtracks without end (`(a+)+$`) stalls the hook, so a value is kept simple. |
| `git.worktreeAdd` | The command a session is told to create a worktree with, `trellis worktree add` by default: the two refusals of a branch switch, `trellis issue claim` and the method block say it. It takes `<n> <slug>`, and `--resume` after them for a branch that is already on origin, and the last line it prints is the path. An empty value is a FAIL of `trellis doctor`. |
| `copy.without` | The skills and agents of trellis the project does without, by the name they have in it (`trellis-work`), one per line of the key. A file of the project with that name is of the project. |
| `command.notify` | The name of a `[command]` that `hooks/waiting.sh` runs when a session waits for a person to give something (a permission, a question, an elicitation), not at the end of a turn. It runs from the top level, with nothing interpolated, and the wait in `TRELLIS_WAIT_TYPE`, `TRELLIS_WAIT_MESSAGE`, `TRELLIS_WAIT_BRANCH`, `TRELLIS_WAIT_ISSUE` (the number of an issue branch, empty otherwise), `TRELLIS_WAIT_SESSION`, `TRELLIS_WAIT_DIR` and `TRELLIS_WAIT_REMOTE` (`true` in a cloud session). The hook waits for it at most 10 seconds and ignores its exit and its output. A name without `run` is a FAIL of `trellis doctor`. |

The ratchet stops a value more in `tracker.search` or `copy.without`, also one changed for another; it does not watch `git.worktreeAdd`. The version that adds a key is installed before the key is used: the previous one does not know it, so its doctor fails on it and its update writes everything. What stays of the copy (the other skills, the method block, the messages of the hygiene) still names the skill or the agent that was left out. `trellis worktree add` goes on working whatever the key says.

### A ratchet of its own

A number the project measures (duplicated lines, a mutation score) is a ratchet as the ones of `[hygiene]` are, declared in a `[ratchet "<name>"]` section:

```ini
[ratchet "duplication"]
	run = npx jscpd --silent --reporters json && node tool/clones.mjs
	max = 120
	watch = .jscpd.json
	watch = tool/clones.mjs
```

| Key | What it says |
|---|---|
| `run` | A shell command, run from the top level with nothing interpolated, whose last line of output is an integer. |
| `max`, `min` | Exactly one: the ceiling or the floor of that integer. |
| `watch` | The files the measurement reads (the tool's config, the script that counts), one per line of the key, globs as in a rule's `paths`. |

`trellis measure [<name>]` runs each one, or the one named. It fails on a number past its limit, a command that fails or whose last line is no integer, and a section without `run` or without exactly one integer limit. A number better than its limit passes and prints the `git config` line that tightens it, for the same pull request. `trellis check` runs what `command.check` names, so a project runs the measure by adding it there, as a `[command]` whose `run` is `.trellis/bin/trellis measure`: the bare `trellis` is on the PATH of Claude's Bash tool only, not of a person's terminal or of CI.

The ratchet stops a higher `max`, a lower `min`, a limit that goes or is no integer, a changed `run`, a section removed, an entry of `watch` removed, and any change, deletion or rename of a file a `watch` in force names, also one that tightens: that reading depends on the tool, so the person confirms it. The first declaration of a section passes, and so does its `watch`. The escape is the one of every ratchet.

An absolute count holds better than a percentage: the percentage of duplicated lines rises when code that was not duplicated is deleted, so a cleanup fails it. A file that changes for other reasons (a config with keys the measurement does not read) makes each of those changes a setback: `watch` names only what the measurement reads.

## Lessons

The body of a pull request of an issue says in one line what it taught: `Lesson: none`, `Lesson: local: <what>` or `Lesson: framework: <what>` (`Lección: ninguna`, `local` or `marco` in es). A lesson of the framework comes to the repository of trellis with `trellis lesson`, which `/trellis-retro` and `/trellis-merge` use:

- its body has `Kind: defect` or `Kind: rule`, what happened in **Incident** (a defect, with its case in a code block) and **What must stop happening**;
- it prints what the search finds in the issues of the upstream, the exact text, where it goes and a digest, and exits 4. A person reads the text; `--approved <digest>` publishes that text and no other, at every `autonomy.level`, and never in a run without a person;
- without `--issue` it opens an issue with the label `lesson`; with it, it adds another case to that one, which `--reopen` opens again when it was closed;
- it refuses what is private, of the project and of the machine: see Private names below.

A lesson marked local stays local. `/trellis-retro local [<date>]` judges again the local lessons merged since that date, or since the change of `.trellis/VERSION` on the integration branch that wrote the previous copy, with the one test of the retro (it would happen the same way in another project), and the ones that pass take `trellis lesson`. A person runs it; `trellis update` reminds them, and trellis schedules nothing.

How a lesson is decided: a defect of a guard enters with its case, which a test holds; a rule enters with two incidents, so the first one waits as an issue for another case; a person decides. Before the release, the fix is tried in the project that brought the lesson: `trellis update <sha>` with the sha of the pushed branch. `docs/recipes.md` holds what trellis does not do and a project may, with what each one costs.

## Autonomy

What exists of the module so far is the executor: a run of `/trellis-work <n>` with no person, started by a cloud routine. The dispatcher, the levels of autonomy of `init`, the rule of who merges and the budget are not built yet.

- **The mould of the routine**: `templates/en/routine.md` and `templates/es/routine.md`, its bootstrap, its registration and the lessons that bind it. A project copies it and registers the routine by hand; `trellis init` does not copy it.
- **The mandate**: `trellis issue mandate <n> --as <login> --since <iso>` says whether the run still has the issue. A comment of an owner, a member or a collaborator after `--since` whose first line starts with `<!-- trellis:stop -->` (text may follow it on that line) stops it; so do the issue closed, the label `[autonomy] runLabel` taken off (empty by default: no label is judged) and an assignee other than the run's. An amendment, headed with the word of `project.locale`, prints `amended` and `since: <its time>`, the next `--since`, and the run reads its plan again: a gate it names then is a stop. `trellis issue claim` prints the `since: <iso>` of the read its check judged, from GitHub's answer, never from the clock of the session, on the line before `issue claim: #<n> is assigned to <login>`.
- **The resume mark**: a person's `trellis issue claim <n> --resume` first writes a comment `<!-- trellis:resumed -->`, with the page of the session in a cloud session. `--unattended --resume` refuses an issue whose newest mark is that one while an open pull request closes it, and `--unattended` refuses one whose newest mark is a stop order: one posted before the claim read the issue is not lost.
- **A session without `gh`**: `check <n>`, `gates`, `claim`, `stop`, `mandate` and `follow-up` of `trellis issue` take `--offline <dir>`. They read `issue.json`, `comments.json` (an array), `user.json` and `pulls.json` from the folder, in the shape of the REST interface, which the session saves with its own GitHub tool, and append each write to `<dir>/writes.jsonl` for the session to make in that order (the head of `lib/gh-offline.mjs` is the format). Each command takes a fresh folder: one that already holds `writes.jsonl` is refused. The repository is the `repository_url` of `issue.json`. A file or a field missing is an error that names it, exit 2. What the folder cannot answer is a line `offline: not checked: <what>`: a dependency of the plan, which the claim refuses as unread; the branches of origin, where an open pull request of `pulls.json` that closes the issue decides instead; the duplicates of a follow-up, which creates nothing, prints the issue and exits 2. The assignment carries a precondition, the issue with no assignee, which the session reads before the write.

What the tool of a cloud session returns (its field names, its pages) is proven by the first consumer that adopts this: a shape the folder lacks fails loudly.

## Packages

Each package of a project has its `CLAUDE.md`, and `trellis hygiene` names the ones that lack it. `/trellis-scaffold` drafts them. `[workspace]` of `trellis.config` says which the packages are:

| Key | What it says |
|---|---|
| `manifest` | The files that make a folder below the root a package; `package.json` and `pubspec.yaml` by default. Written, they are the only ones. A manifest at the root, in `.trellis/` or in what git ignores asks for nothing. |
| `package` | One line per package without a manifest. |
| `notPackage` | `<glob> \| <reason>`: a folder that is no package, an example or a fixture, whatever lists it. |

The hygiene also resolves the files a rule names against the packages, and fails without a root `CLAUDE.md`. The ratchet stops a glob more in `notPackage` and one less in `manifest`. A project that moves from 0.7.1 or earlier gets one finding for each package without its file, and can get one more for a rule that names a file by its path inside a package. For the first, it writes the `CLAUDE.md`, or a line of `notPackage` with its reason, which the ratchet of the pull request of the update stops until a person confirms it.

## Language

trellis is written in English. What it writes into a project follows `project.locale`, `en` (the default) or `es`, the first question of `init`:

- the method block, from `method/en.md` or `method/es.md`;
- the templates, from `templates/en/` or `templates/es/`: `CLAUDE.root.md`, `CLAUDE.package.md`, `rule.md`, `SKILL.md`, `TESTING.md`, the mould of an issue (`issue.md`, read from `.trellis/`) and the comments of `trellis.config`; the language-neutral ones (`settings.json`, `githooks/`, `gitignore.fragment`, `workflows/`) stay in `templates/`;
- the generated blocks (`method`, `orientation`, `commands`, `gates`, `rungs`), whose labels live in `lib/blocks.mjs`;
- the pull request sections `pr-check` requires, defined in `lib/locale.mjs` (with `pr.section` the project says its own in place of the first two): **Summary**, **Verification** and **Setback**, and **Before merging** and **After merging** in the pull request of an issue, in en; **Resumen**, **Verificación** and **Retroceso**, and **Antes de mezclar** and **Después de mezclar**, in es;
- the lesson line, defined in `lib/locale.mjs`;
- the words of the report of `plan-check`, defined in `lib/locale.mjs`: `Verdict: satisfied`, `Verdict: changes requested` and `Not established:` in en; `Veredicto: satisfecho`, `Veredicto: cambios pedidos` and `No establecido:` in es;
- the sections and labels of an issue's plan that `trellis issue` reads, defined in `lib/locale.mjs`: **Context**, **Approved plan**, **Layers and files**, **Risks** and **Verification** in en; **Contexto**, **Plan aprobado**, **Capas y ficheros**, **Riesgos** and **Verificación** in es;
- the narrative phrases the hygiene checks: the list of the project's locale, and always the en one, because code comments are English.

Each prose template is a file per locale rather than one file with per-locale strings: a template is mostly prose, and a file per locale keeps it readable as the text it produces. The tests keep the copies aligned: each principle of the method carries an id (`<!-- p:<id> -->`, stripped from the generated block) and both methods carry the same ids in the same order; both template folders hold the same files with the same blocks, the same `trellis.config` keys and the same placeholder names (`{{name}}`, `{{package}}` and the rest are the English ones in both; only the text around them and the free-text prompts are translated); the sections of each `issue.md` are the ones of its locale, in order; and a project written from each locale's templates passes the hygiene.

## What is there

| Piece | Where | What it does |
|---|---|---|
| Method | `method/<locale>.md` | How Claude works, on every turn. `trellis sync` copies it into the `<!-- trellis:method -->` block of the root `CLAUDE.md`, and the hygiene checks that it matches: a skill loads only when invoked, the method is needed always. |
| CLI | `bin/trellis` | `config`, `doctor`, `sync`, `hygiene`, `setup`, `update`, `verify`, `worktree add\|prune`, `ratchet`, `measure`, `pr-check`, `private-names`, `issue check\|gates\|claim\|stop\|create\|follow-up\|close`, `lesson`, `waiting [--follow]`, `check`. |
| Issue plan | `templates/<locale>/issue.md`, `scripts/issue.sh` | The mould of the plan an issue holds, and its check: before publishing (`--body <file>`), at pick-up (`<n>`, with the amendments resolved and the dependencies closed, and the paths that changed since printed), and at creation, with the label of its class (S, M or L). |
| Claim and stop of an issue | `scripts/issue.sh` | `trellis issue claim <n>` takes an open issue with a plan that passes, that nobody is assigned to and whose branch is not on origin, for the account it asks as. `--resume` takes what that account already has, `--unattended` refuses a plan with a gate or with `Needs`, and one whose **Layers and files** names no path and no **New** entry: a run ends in a pull request. `trellis issue gates <n>` names the gates the branch touches and the plan does not. `trellis issue mandate <n>` says whether a run without a person still has the issue (see Autonomy). `trellis issue stop <n>` leaves the issue stopped: the label `stopped`, and a comment with what is done, what is missing and what it needs. |
| Follow-up | `scripts/issue.sh` | `trellis issue follow-up` searches the backlog and opens what the work leaves for another issue: at `[autonomy] level` `careful` it only proposes it until a person approves. It is refused when the problem was not seen at the head of the integration branch. |
| Lesson | `scripts/lesson.sh` | `trellis lesson` brings a lesson to the repository of trellis with the approval of a person: see Lessons. |
| Private names | `lib/private-names.mjs`, `scripts/private-names.sh` | `trellis private-names` judges what a public project publishes against the list of the machine. |
| Close of a merge | `scripts/issue.sh`, `.github/workflows/consumer-closed.yml`, `skills/merge/` | `trellis issue close <pr>` closes the issues of a pull request merged into the integration branch and, with actions in **After merging**, leaves them in one comment with the label `pending-actions`, which `--done` takes off. The workflow runs it for a merge made on GitHub; `/trellis-merge <pr>` is the whole path. |
| Configuration | the project's `trellis.config` | git-config format, read with `git config -f`; `lib/schema` holds the keys and their defaults. |
| Guards | `hooks/guard-git.sh`, `hooks/waiting.sh` | Pushes to protected branches, branch switches in the main checkout of the project of the session, issues without a prior search (`tracker.search` says what else is one), merges outside the allowed bases. `gh issue new` and `trellis issue create` are issue creations like `gh issue create`. `waiting` announces a session that waits for a person, and refuses nothing: the log `trellis waiting` reads, a notification of the system and the command of `command.notify`. |
| Packages | `lib/packages.mjs` | Which the packages of a project are: see Packages. |
| Git hooks | `templates/githooks/` | The copy, private names, ratchet, hygiene, commit message and branch name, in the clone. |
| Consumer CI | `.github/workflows/consumer-check.yml` | The copy, hygiene, ratchet, `pr-check` and the secret scanner on every open pull request. `consumer-closed.yml` is the second workflow, run when one is merged. The job of the pull request has read permission and leaves no credential in the checkout, because it runs the check of the project. Neither runs a rung: a rung with `pr = true` is run by the project's own CI. |
| Skills | `skills/` | `init`, `scaffold`, `debugging`, `retro`, `work`, `merge`. `/trellis-work <n>` takes an issue from its claim to a pull request ready, in a person's session or in a run without one; it never merges. |
| Agents | `agents/plan-reviewer.md`, `agents/plan-check.md` | `trellis-plan-reviewer` and `trellis-plan-check` in a project, each in a clean context: the first checks a plan against the repository, and its exclusions and steps against the request it answers, before the work (in opus), the second checks the branch of an issue against its approved plan while the pull request is a draft. |

## Where each thing runs

- The copy is in the repository, so it is in every clone and in a session hosted in the cloud, which does not add the marketplaces of `extraKnownMarketplaces`. `trellis issue`, the guards and `worktree prune` ask GitHub through REST, the interface such a session has; the whole path of `/trellis-work` there is not proven until the first real run of rologr35/trellis#3. Its hooks run from `.claude/settings.json` through `$CLAUDE_PROJECT_DIR`, the project the session started in.
- `trellis setup`, which the `SessionStart` hook runs, adds `.trellis/bin` to the PATH of the session's Bash tool through `CLAUDE_ENV_FILE`. It is not on the PATH of a person's shell nor of the git hooks: these look for trellis with `lib/find-trellis.sh`, first at `.trellis/bin/trellis` of the repository (`bin/trellis` in the one of trellis), then on the PATH, then in the `installPath` of `~/.claude/plugins/installed_plugins.json`.
- A session that waits for a person asks as always, locally and in the cloud: `waiting` announces the wait and refuses nothing. For a permission prompt, a question, an elicitation or the end of a turn (`idle_prompt`, so a session that is only done is listed too) it appends a line to `trellis/waiting.log` under the common git directory of the clone, which its worktrees share. For the three that ask a person for something, not `idle_prompt`, it also shows a notification of the system where `osascript` exists and runs the command of `command.notify` when the project declares one, once per wait: the plugin and the copy both installed run every hook twice, and of two runs of the same wait of the same session within 30 seconds only the first writes its line and announces. `trellis waiting` lists the sessions of the clone whose last line is less than 24 hours old, newest first, and `trellis waiting --follow` prints each new line, for a person or a session that watches others. The log holds waits, not answers: a session listed may have been answered since. Past 1000 lines the log keeps its last 500. The log of a cloud session stays in its own clone, so from there only `command.notify` reaches anyone.
- The hooks need node. Without node, `guard-git` has no opinion and `trellis doctor` gives a FAIL. The native `claude` binary does not bring node.
- The `deny` lives in the project's `settings.json`, and `trellis sync` generates it. The push `deny` is there as well as in `guard-git`, for a session where the hooks do not run.
- `trellis pr-check` takes the issue of a body or of a commit message from the branch. A text checked from outside it (a clean checkout, a suite on the integration branch, before the branch exists) passes the number: `trellis pr-check --body <file> --issue <n>`, or `--commit <file> --issue <n>`. A body is then judged as the one of the pull request of that issue into the integration branch. It needs `tracker.kind = github`.
- `git.hooksPath` of `trellis.config` (default `.githooks`) names the folder of the git hooks of a project that keeps them elsewhere: `setup` sets `core.hooksPath` to it and `doctor` checks it.

## The barriers and their limits

- **Consumer CI**: the real barrier, where the GitHub plan allows requiring checks. In a private repository on a plan without required checks it is advisory: nothing prevents merging with a red check. What is left is `guard-git` and the `deny` for Claude, the git hooks for the clone, and the person who does not merge on red. `trellis doctor` cannot know which plan the repository has.
- **Consumer CI and the visibility of trellis**: the consumer workflow clones trellis at the pinned sha with no credentials, so its repository has to be reachable anonymously: public, and with a public repository nothing else is configured. A private fork needs its own adaptation, which this repository does not build: its Actions access level set so that the project's repositories can call the reusable workflow, plus a token for the clone of trellis (a secret of every consumer).
- **The copy**: the deny `Edit(/.trellis/**)` stops the tools that edit a file. A Bash command that writes in `.trellis/` is not seen by it, so a session may edit the copy of its own guard that way; the pre-commit hook and the consumer check refuse the result. A `.trellis/hooks/guard-git.sh` that is not there is a hook error, which does not block the command: `doctor` and `verify` report it.
- **Git hooks**: a convenience, not a barrier. A clone without Claude and without `init` lacks them until someone runs `trellis setup`; the `SessionStart` hook of the copy runs it in every session. The aggregate limits (the total of the rules) run only in CI: they are a budget shared between branches.
- **A session that waits**: `waiting` announces, it does not stop. A cloud session that waits stays waiting, as before; its project hears of it only where `command.notify` is declared. `Notification` fires in a cloud session, with `session_id`, `cwd`, `notification_type` and `message`. A question arrives as a `permission_prompt` with the message "Claude needs your permission to use AskUserQuestion", without its text. Its command has `CLAUDE_CODE_REMOTE_SESSION_ID` (`cse_<id>`) in its environment, and the page of the session is `https://claude.ai/code/session_<id>`. Two questions of one session carry the same type and message, so a second one within 30 seconds of the first is taken for the double run of plugin and copy: it is neither written nor announced. What `skills/work/SKILL.md` says of an unattended run (what needs a person is a stop, never a question) is the rule of the skill, which no hook enforces. The command is waited for at most 10 seconds, with what it starts, and its exit and output are ignored. It is code of the project, read from the `trellis.config` of the checkout the session waits in, as `command.check` is: a session that edits that file changes what runs at its next wait, before a person answers, as it changes what `trellis check` runs under `Bash(trellis *)`.
- **Push without a refspec**: the `deny` of `settings.json` covers the forms a permission rule can express (`main`, `+main`, `refs/heads/main`, `HEAD:main`, with or without `-C`), but not a bare `git push` on a protected branch: no pattern stops it without stopping every push. There the guard is `guard-git`, which judges the current branch and its upstream; where the hooks do not run, the method asks for an explicit refspec.
- **Directory of the command**: `guard-git` judges a push or a merge with the `trellis.config` of the directory the command runs in, after its `cd` or `git -C`. It expands what needs no execution: quotes, `~`, and the variables the same command assigns literally. A variable counts only when its assignment surely ran and lasts: one after `&&`, `||` or a pipe (or on the left of one), from a command, appended with `+=`, or set by `read`, `printf -v`, `for`, `export`, `declare`, `local`, `typeset`, `readonly` or `unset` is unresolved, and so is `~` with `HOME` unset or empty. A directory that needs the shell (`~user`, `cd -`, `$(...)`, an unresolved variable, a variable set in an earlier call) is read as the session's own. A `cd` that may not run (after `&&` or `||`), or does not last (on a side of a pipe, in the background, in a subshell), adds a directory the shell may stand in without taking the others away. When the directory a push or a merge runs in has no `trellis.config`, the config of every directory the command visited with `cd` and of the session's judges it, and the strictest answer wins. With no `trellis.config` anywhere there is no opinion, and a push is left to the `deny` of `settings.json`, a merge to nothing; except that a merge naming another repository (`-R`, `GH_REPO`) is denied then, because gh reaches it without any directory.
- **What the hook cannot judge**: parsing the shell completely is not a goal, so `guard-git` fails closed instead. A command that has `push` next to the name of a protected branch (as a word, after the quotes are removed, also as the default of `${B:-main}`, in any directory the command visited or that `GIT_DIR`, `--git-dir` or `env -C` names), or that holds `gh` and `merge`, is denied unless every git and gh invocation in it was judged: the directory and every refspec resolved (a glob or a brace list is not), no wrapper (`env`, `command`, `sh -c`, `bash -lc`, `eval`, `xargs`, an absolute path to git), no `GIT_DIR`, `GIT_WORK_TREE`, `--git-dir` or `GH_REPO`, no `git -c` on a push, no command held in a variable. The bodies of `$(...)`, backticks and `<(...)` are read as a group and judged before the command that holds them, and `$(git branch --show-current)` counts as `HEAD`. `git push --all`, `--mirror`, `--branches`, the refspec `:` and any refspec with `*` are denied outright. The deny names the part it could not judge, and the price is that an unusual form of push or merge is denied rather than parsed: the session writes the command plainly, one invocation per command. The shell may stand in at most 8 directories at once and the command visits at most 8; past that it is not judged, so a chain of `cd` cannot slow the hook down. Operators (`; & | && || ( ) { }`, newline) and redirections (`main>/dev/null`) are read in the same quote-aware pass as the words, so `git push -o 'x;y' origin main` is one push.
- **Accepted limits of the backstop**: an alias in the git configuration files (`git p origin main`), `git -c push.default=matching push` (a push with no protected name in the command), an alias of `gh` (`gh alias`, or one of the shell), `curl` with a token, `source` of a script that pushes, and a script written and then run (`cat > p.sh`, `bash p.sh`) do not show in the command what they write, so the hook does not see them; the `deny` of `settings.json` and the branch protection of the host are the barriers there. `merge-upstream`, `branches/<b>/rename`, `branches/<b>/protection`, rulesets and `pulls/<n>/update-branch` (and its mutation, `updatePullRequestBranch`) by `gh api` are not judged.
- **Merge**: only `guard-git` judges the base of a pull request. A `deny` of `gh pr merge` would block every merge or none, because a permission rule does not see the base and a `deny` beats every `allow`. Where the hooks do not run, the merge has no guard. `guard-git` sees the Bash tool only, so `trellis sync` denies the GitHub MCP tools of a cloud session that merge, switch on auto-merge or write files in a branch (`mcp__github__` `merge_pull_request`, `enable_pr_auto_merge`, `push_files`, `create_or_update_file` and `delete_file`, as the tool list of such a session spells them): a server under another name, and a tool added to it later, are not seen. Opening a pull request, commenting and marking it ready stay allowed.
- **Which GitHub account is asked**: the account `gh` has active is not always the one that sees the repository. `guard-git` (the base of a merge, the state of the issue of a branch switch), `trellis worktree prune` (the merged pull request of a branch), `trellis lesson` (the issues of the upstream, as its owner, and whether the project is private) and `trellis issue` (the issue, its dependencies, the issue and label it creates, and the pull request and issues it closes) ask GitHub through `gh api` (the REST interface: GraphQL, which `gh issue view` and `gh pr view` use, is refused in a cloud session) as the first of these accounts `gh auth token -h github.com -u <account>` answers a token for: the one `tracker.account` names, for the owner of the `origin` remote only (a repository of another owner does not take it); the one named like the repository's owner; and, for an owner `gh` has no account of (an organization), the first of the accounts `gh auth status` lists for github.com, the active one tried first, that `repos/<owner>/<repo>` answers, which is one request per account tried, kept for the run per repository (a try that fails with anything but HTTP 401, 403 or 404, a rate limit too, ends the tries, and nothing is kept). With none, the active account is asked. A project owned by an organization names its account in `tracker.account`, which spares the tries and settles which account writes when several see the repository; a person who is not signed in to the account it names goes on with the rest of the order. As with any key, the version that adds it is installed before it is used. They give the token to that one `gh` call only, and the account `gh` has active stays as it is: the token is never printed, written or exported, and every call is a read except the writes of `trellis issue create` (the issue and its label), of `trellis issue claim` (the assignment, and the label `stopped` taken off), of `trellis issue stop` (the label and its comment), of `trellis issue follow-up` (the issue and its label), of `trellis lesson` (the issue and its label or the comment, and the state of the issue) and of `trellis issue close` (the label, the comment and the state of the issue). The repository and its owner are those of `-R`/`--repo`, of the URL that names the pull request, or of the `origin` remote (https, `git@` or `ssh://`); for a merge, of the remote `gh` merges in when there are more (`gh repo set-default`, `upstream`). With no owner (another host, no origin, an origin that does not parse, or an ssh host alias such as `git@github-work:owner/repo`, which is common with two accounts), or `GH_TOKEN`, `GITHUB_TOKEN`, `GH_HOST` or `GH_REPO` already set, `gh` runs as it would without the hook. A failure is named: the merge `deny` says which account was asked and what `gh` answered, the hook says in a message that the state of an issue could not be read, and `prune` keeps the worktree and says GitHub could not be asked. The `gh` commands the session itself writes are not touched and run as the active account: a `GH_TOKEN=$(gh auth token -u <owner>)` prefix on them is still the way to choose one, and Claude Code asks permission for that form unless a person allows it in `.claude/settings.local.json`.
- **Private names**: with `project.public = true`, no term of the list of the machine (`private-names` of `${XDG_CONFIG_HOME:-$HOME/.config}/trellis/`, one per line, `#` for a comment) is published in what trellis and the git hooks see: the added lines and the paths of the index, the message of a commit, the name of a branch that is pushed, and the body and the title of `pr-check --body`, `trellis issue create`, `follow-up` and `stop`. A term is found in any letter case, without its accents and with a dash, an underscore, a dot, a space or nothing between its words; one under six letters only as a whole word. The list lives in the machine and never in the project: without it (another machine, CI) the command says so and goes on. Not judged: a text a session publishes with `gh`, a title it edits, what was committed before, a file that is not text, and what no list holds. `trellis lesson` judges its text in every project, against the list and against the names of the project itself.
- **Issue plan**: `trellis issue check` is a check a session runs, not a barrier: `gh issue create` without the mould and work started on an issue that fails are not prevented. At `<n>`, only what an owner, a member or a collaborator wrote counts: a comment of anyone else amends nothing, and the body of anyone else is not a plan, which the check says, so the plan of an issue opened from outside is the one its amendments carry. The check sees the form (sections, sources, paths of the integration branch, the gates those paths match, closed dependencies, tags that exist), not whether a plan was approved or whether the identifiers it names exist. It fetches the integration branch first; offline it says so and judges by the last fetch. A tag of a repository, `owner/repo@<tag>`, is met when it exists. Other text of a `Depends on` line is printed for a person, and does not fail.
- **Close of a merge**: `consumer-closed.yml` runs on the pull request of a branch of the repository; one of a fork has a read-only token and is skipped, and `trellis issue close <pr>` closes its issue by hand. It reads the body as it is when it runs. Closing keywords are read as GitHub reads them (`Closes`, `Fixes`, `Resolves` and their forms, one per reference), outside code and comments, and only for issues of the same repository. An issue is closed whatever is pending: the label and the comment are what remains. The comment is written once per pull request and issue, its first line being the mark, which counts when an owner, a member, a collaborator or the workflow wrote it. Two merged pull requests of the same issue share the label, so `--done` of one takes it off for both.
- **Plan check**: `plan-check` is a check a session runs, not a barrier: nothing prevents `gh pr ready` without it. Its runs vary, so the session verifies each finding against the code. It costs one subagent of the sonnet model per pull request.
- **Secret scanner**: an external tool chosen in `init` (gitleaks by default). With none configured, `doctor` warns; configured and missing, FAIL.

## `trellis doctor`

Its own checks are read-only: they never write or fetch, and the one question they ask outside the machine is `gh auth status`. It exits 1 when there is any FAIL.

`command.doctorCheck` names the `[command]` of the checks of the project (a daemon, a browser for the tests, the migrations against the tree). It runs after the checks of trellis, from the top level, in a section of its own; under CI it is the `ci` of the command when it has one. A line it prints that starts, after spaces, with `ok`, `info`, `warn` or `FAIL`, followed by a space, a colon or nothing, is printed and counted as one of the doctor, and any other is printed as it is. A nonzero exit with no `FAIL` line counts as one FAIL. It is code of the project, as `command.check` is: what it reads, writes or fetches is its own.

- **FAIL**: a `trellis.config` key outside the schema, a value outside the accepted ones of an enum key of `lib/schema` (`project.locale`, `project.public`, `style.bareReference`, `issue.class`, `autonomy.level`, `tracker.kind`, `workspace.kind`, `rung.*.agent`, `rung.*.pr`), a value of `tracker.search` that does not compile or that matches the empty string, `ls`, `git status` or a creation of an issue, a `git.worktreeAdd` that names no command, `workspace.kind = other` without `[hygiene] namedExt` (the extensions to declare for a stack beyond flutter, dart and node), a command name without `[command "<name>"] run`, or a `trellis.config` that does not parse (the doctor reports it and goes on diagnosing; the other subcommands stop on it); a tool of `[toolchain] require` missing or older than its minimum; `core.hooksPath` unset or other than `git.hooksPath`; a copy that `trellis verify` does not pass or, without a copy and out of the repository of trellis, the plugin not installed; Claude Code below 2.1.330; node missing with hooks active; `ANTHROPIC_API_KEY` exported (the subscription stops being used and every token is billed as API usage, silently); a branch that is not the integration branch, the release branch or an issue branch; a configured `[command] secretScan` whose scanner is missing; a file of `[toolchain] envFile` missing (presence only, it is never read); with `tracker.kind = github`, a `gh` that is not signed in (`gh auth login`).
- **Warning**: a rung with `pr = true` that no file under `.github/workflows/` runs (it must contain the command's `run` text, or its `ci` text when set, as a plain substring search: a folded `run: >-`, a YAML comment or a commented-out step is misjudged and `npm test` is found inside `pnpm test`, so it is a hint and not a YAML parser: `pr = true` means the project's own CI runs the rung on every pull request, because the consumer workflow never runs rungs and does not install a stack's toolchain), a `.github/workflows/trellis.yml` that does not name `consumer-closed.yml` with `tracker.kind = github`, the plugin enabled in a project with a copy, the repository of trellis judged by the code of another checkout, no secret scanner configured, a public project without the list of private names of the machine or whose hooks do not call `trellis private-names`, a version of trellis newer than the copy, as the last session asked, uncommitted changes, unpushed commits, worktrees of branches that are not on origin, and with `tracker.kind = github` no `gh` when `[toolchain] require` does not name it.
- **Info**: what the release is waiting for.

## What the framework does not do, and why

- **Executor subagents that reread the repository.** A subagent starts without the session's context and rebuilds it by reading, which costs quota every time. Two checks use one each, `plan-reviewer` in Base and `plan-check` in Cycle, because a clean context is exactly what they need.
- **Status comments on issues.** The state of a piece of work lives in its branch, its commits and its pull request; a status comment is a second copy that goes stale. The one exception is the actions a merge leaves pending: once the branch is gone nothing else holds them, so `trellis issue close` writes them once on the issue, and the label says whether they are still pending.
- **Reconciliation at session start.** Rereading all the state at startup pays in every session for what few of them need. State is reread from its source when it is used.
- **Closing rituals.** A fixed step at the end gets skipped when it adds nothing. `retro` proposes a lesson only when there is one, and a person applies it.

## This repository

It has no copy: it runs from its own tree, in each of its worktrees. It is recognized by `.claude-plugin/plugin.json` with the name `trellis` and `lib/find-trellis.sh` at the top level.

- `bin/trellis sync` writes there its own skills and agents, `.claude/skills/trellis-<name>/SKILL.md` and `.claude/agents/trellis-<name>.md`, with the names and the bytes a copy has them with, and removes the ones with no source that git can give back (tracked, and equal to the index); it keeps the others, and says which and why. The hygiene fails when one is missing, differs or is left over.
- `sync` and `hygiene` of another checkout (the one of the main checkout, on the PATH of a session that moved to a worktree) refuse: they would write and judge the worktree by other code. The command is `bin/trellis`.
- The git hooks look for `bin/trellis` of their top level, so the ones of a worktree run its code, and `trellis setup` puts that `bin/` on the PATH of the session.
- `trellis doctor` says it runs from its tree, and asks for no plugin.
- `.github/workflows/trellis.yml` runs the hygiene, `pr-check`, the ratchet and the secret scan of the branch on its pull requests, with read permission, and closes the issue of a merged one.

## Development

```sh
./test.sh          # every suite; `./test.sh shell` or `./test.sh node` for one kind
bin/trellis check  # the same, as the pull request needs it
```

The scripts run with bash 3.2 (the macOS one): no `mapfile`, no associative arrays, and empty arrays under `set -u` are expanded with care. CI runs on ubuntu and macos, and on macos with `/bin/bash`.

## Version

`version` of `.claude-plugin/plugin.json` and a tag per version. A consumer pins the sha, not the tag: `trellis update <tag>` writes the sha the tag names.

## License

MIT, in `LICENSE`.
