#!/usr/bin/env bash
#
# keep-going: the Stop hook. An autonomous session does not end its turn on a question: the stop is sent
# back once, with the reason to take the default and go on.
#
# It acts only on a stop with stop_hook_active false and no background_tasks or session_crons in the
# payload (a turn that waits on background work asks nothing), of a session that `trellis autonomous
# status` judges autonomous: the marker of the payload's session_id, or autonomy.level = autonomous.
#
# The message is last_assistant_message of the payload; only when that field is missing, the text of the
# last assistant entry of transcript_path. The stop is refused, with {"decision":"block","reason":...} on
# stdout and exit 0, when the message ends with a question mark (past trailing spaces and the closing marks
# of markdown) or holds a phrase of KEEP_GOING of lib/locale.mjs, of any locale, as whole words and
# without case. It passes when a line opens with the word of a hard gate, ISSUE[locale].needs of any
# locale and a colon (`Needs:`, `**Necesita:**`), followed by what a person gives, on that line or, when
# the label stands alone, in an item of the list that follows it. A value counts when its first word,
# past the marks of a list, of markdown and of an opening clause, is not the word of none of a locale
# (`none`, `nada`). A hard gate is a reason to ask. Lines end in \n or \r\n. The reason is in the
# locale of the project.
#
# Once per stop: the plugin and the copy together run every hook twice. The first run creates
# trellis/keep-going/<session_id>-<digest of the message> under the common git directory with noclobber
# and prints; the second finds it and prints nothing. Markers older than a minute are removed.
#
# The directory is the cwd of the payload, else CLAUDE_PROJECT_DIR. Every error path (a payload, a
# transcript or a config it cannot read) exits 0 with no output, which lets the stop through: exit 2 would
# block it. Works with bash 3.2.

set -uo pipefail

TRELLIS_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v node >/dev/null 2>&1 || exit 0
exec 3>&1 >/dev/null 2>&1

PAYLOAD="$(cat)"
# The session and the directory of a stop that may be refused, one per line; nothing for any other.
fields="$(node -e '
  try {
    const p = JSON.parse(require("fs").readFileSync(0, "utf8"));
    const busy = list => Array.isArray(list) && list.length > 0;
    if (p.stop_hook_active === true || busy(p.background_tasks) || busy(p.session_crons)) process.exit(0);
    if (typeof p.session_id !== "string" || !/^[A-Za-z0-9_-]+$/.test(p.session_id)) process.exit(0);
    process.stdout.write(`${p.session_id}\n${typeof p.cwd === "string" ? p.cwd : ""}`);
  } catch { }
' <<< "$PAYLOAD")" || exit 0
session="$(printf '%s\n' "$fields" | sed -n 1p)"
dir="$(printf '%s\n' "$fields" | sed -n 2p)"
[ -n "$session" ] || exit 0
[ -n "$dir" ] || dir="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$dir" || exit 0
common="$(git rev-parse --path-format=absolute --git-common-dir)" || exit 0

CLAUDE_CODE_SESSION_ID="$session" bash "$TRELLIS_ROOT/scripts/autonomous.sh" status || exit 0
# shellcheck source=../lib/config.sh
. "$TRELLIS_ROOT/lib/config.sh"
tc_check || exit 0
locale="$(tc_get project.locale)"

# The digest of a message that asks, and the reason, on two lines; nothing for one that does not.
verdict="$(node --input-type=module -e '
  const [root, locale] = process.argv.slice(1);
  const {readFileSync} = await import("node:fs");
  const {createHash} = await import("node:crypto");
  const {pathToFileURL} = await import("node:url");
  const {ISSUE, KEEP_GOING, LOCALES} = await import(pathToFileURL(`${root}/lib/locale.mjs`).href);
  try {
    const p = JSON.parse(readFileSync(0, "utf8"));
    let message = p.last_assistant_message;
    if (typeof message !== "string") {
      message = "";
      const lines = readFileSync(p.transcript_path, "utf8").split("\n").filter(Boolean);
      for (let i = lines.length - 1; i >= 0 && !message; i--) {
        let entry;
        try { entry = JSON.parse(lines[i]); } catch { continue; }
        if (entry.type !== "assistant") continue;
        const content = entry.message?.content;
        message = typeof content === "string" ? content
          : (Array.isArray(content) ? content : []).filter(c => c?.type === "text").map(c => c.text).join("\n");
      }
    }
    const escape = s => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    const words = list => new RegExp(`(?<![\\p{L}\\p{N}])(?:${list.map(escape).join("|")})(?![\\p{L}\\p{N}])`, "iu");
    const needs = new RegExp(`^[ \\t]*(?:[-*][ \\t]+)?(?:\\*\\*|__)?(?:${LOCALES.map(l => escape(ISSUE[l].needs)).join("|")})(?:\\*\\*|__)?[ \\t]*:(.*)$`, "iu");
    // A hard gate names what a person gives: the rest of its line, or, when the label stands alone, the
    // items of the list that follows it. A value is judged by its first word, past the marks of a list,
    // of markdown and of an opening clause: a value with none, or whose first word is none, is no gate.
    const item = /^[ \t]*(?:[-*+]|\d+[.)])[ \t]+/;
    const gate = value => {
      const first = value.replace(item, "").replace(/[*_`]/g, "").match(/[\p{L}\p{N}]+/u);
      return Boolean(first) && !LOCALES.some(l => ISSUE[l].none.test(first[0]));
    };
    const lines = message.split(/\r?\n/);
    const hard = lines.some((line, i) => {
      const m = needs.exec(line);
      if (!m) return false;
      if (m[1].replace(/[*_`\s]/g, "")) return gate(m[1]);
      const rest = lines.slice(i + 1);
      const start = rest.findIndex(l => l.trim());
      const items = [];
      for (const l of start < 0 ? [] : rest.slice(start)) { if (!item.test(l)) break; items.push(l); }
      return items.some(gate);
    });
    if (hard) process.exit(0);
    const asks = /\?$/.test(message.replace(/[\s*_`]+$/, "")) || words(LOCALES.flatMap(l => KEEP_GOING[l].phrases)).test(message);
    if (!asks) process.exit(0);
    const at = LOCALES.includes(locale) ? locale : "en";
    const digest = createHash("sha1").update(message).digest("hex").slice(0, 12);
    process.stdout.write(`${digest}\n${JSON.stringify({decision: "block", reason: KEEP_GOING[at].reason(ISSUE[at].needs)})}`);
  } catch { }
' "$TRELLIS_ROOT" "$locale" <<< "$PAYLOAD")" || exit 0
digest="$(printf '%s\n' "$verdict" | sed -n 1p)"
output="$(printf '%s\n' "$verdict" | sed -n 2p)"
[ -n "$digest" ] && [ -n "$output" ] || exit 0

seen="$common/trellis/keep-going"
mkdir -p "$seen" || exit 0
find "$seen" -mindepth 1 -maxdepth 1 -type f -mmin +1 -exec rm -f {} + 2>/dev/null
(set -C && : > "$seen/$session-$digest") 2>/dev/null || exit 0
printf '%s\n' "$output" >&3
exit 0
