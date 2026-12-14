#!/usr/bin/env bash
#
# Asking GitHub as an account that sees the repository, for the hook, worktree prune,
# trellis issue and trellis lesson.
#
#   . "$TRELLIS_ROOT/lib/gh.sh"
#   gh_api <dir> '' pulls/8 --jq .base.ref
#   gh_api <dir> <-R value or pull request URL> issues/4 --jq .state
#
# gh_api asks the REST interface of one repository: the one the second argument names, or the one of
# the origin remote of <dir>. GraphQL is refused in a cloud session, and a gh subcommand (`gh issue
# view`) is GraphQL. What an origin does not say (a local path, an ssh alias, no origin, GH_REPO set)
# is left to gh, which fills in {owner}/{repo}. gh_as_owner is the call under it, for the rest of gh.
#
# The account gh has active is not always the one that sees the repository: a person signed in on
# two accounts keeps one active, and a private repository of the other answers "not found". The
# calls here are reads, and the writes a person asks for with `trellis issue` (an issue, a comment, a
# label, an assignee, a state) and with `trellis lesson` (an issue, a comment, a label, a state). Each borrows the token of one account for that one gh
# call, and the account gh has active stays as it is. The token is never printed, written or exported.
#
# The host of the account is the one the call names (GH_REPO_HOST: an https URL of a host other than
# github.com, an Enterprise Server or <subdomain>.ghe.com), and github.com without one. An ssh remote of
# another host names none, since it may be a host alias, and keeps the active account. The account of a
# repository is the first of these that gh holds a token of on that host (`gh auth token -h <host>`):
#   1. the one tracker.account names, for the owner of the origin remote of <dir> only, on the origin's
#      host: it is read from the config of <dir> (or TRELLIS_CONFIG), and says nothing about the
#      repository of another owner;
#   2. the one named like the owner;
#   3. an owner that is no account (an organization): of the accounts gh is signed in to on that host
#      (`gh auth status --hostname <host>`), the active one first, the first that repos/<owner>/<name>
#      answers;
# and with none, the active account, as gh would by itself. The token is borrowed as GH_TOKEN on
# github.com, a subdomain of ghe.com and github.localhost, and as GH_ENTERPRISE_TOKEN on any other host,
# an Enterprise Server, as gh reads them (`gh help environment`). GH_TOKEN, GITHUB_TOKEN, GH_HOST or
# GH_REPO already set leave gh as it is, and so do GH_ENTERPRISE_TOKEN and GITHUB_ENTERPRISE_TOKEN on an
# Enterprise Server.
#
# Neither is run in a command substitution: they set, in the caller's shell,
#   GH_AS_OUT      what gh printed on stdout
#   GH_AS_ERR      the first line gh printed on stderr, with any token blanked
#   GH_AS_ACCOUNT  who was asked: "the account of tracker.account (<name>)", "the owner's account
#                  (<owner>)", "the signed-in account (<name>)" or "the active account"
# and return gh's exit status. gh api prints the body of an error on stdout, so GH_AS_OUT is an answer
# only when the status is 0. The result of each lookup is kept for the run: a token per host and account,
# and the account of step 3 per host and repository.
#
# GH_OFFLINE, set to a folder by the script after it sources this file (never inherited: sourcing it
# unsets it), is a session without gh (a cloud session, whose GitHub is its own tool):
# gh_api, gh_label and gh_user ask nothing of GitHub. A read is answered from the files of the folder and
# a write is appended to <folder>/writes.jsonl, for the session to make in that order
# (lib/gh-offline.mjs). What the folder cannot answer (a file or a field missing, another endpoint) is
# said and exits the script with 2: a script that sets GH_OFFLINE calls these outside a subshell.
#
# Works with bash 3.2.

unset GH_OFFLINE

command -v tc_get >/dev/null 2>&1 || . "$(dirname "${BASH_SOURCE[0]}")/config.sh"

GH_AS_OUT=''
GH_AS_ERR=''
GH_AS_ACCOUNT=''
# The host whose accounts a call borrows from, and the variable that gives gh a token there (gh_as_owner).
GH_AS_HOST='github.com'
GH_AS_VAR='GH_TOKEN'
# One record per account looked up: "<host>/<account>\001<token or empty>\n".
GH_TOKEN_CACHE=$'\n'
# One record per repository the accounts were tried on: "<host>/<owner>/<name>\001<account or empty>\n".
GH_FOUND_CACHE=$'\n'

# gh_split <text>: the host, owner and name of a repository named as owner/repo, host/owner/repo, an
# https URL (the one of a pull request too), an ssh URL or a scp-like remote, in GH_SPLIT_HOST,
# GH_SPLIT_OWNER, GH_SPLIT_NAME and GH_SPLIT_SSH. Empty for what does not parse.
gh_split() {
  local s="${1%%[?#]*}" path
  GH_SPLIT_HOST='' GH_SPLIT_OWNER='' GH_SPLIT_NAME='' GH_SPLIT_SSH=false
  case "$s" in
    http://* | https://*) s="${s#*://}"; GH_SPLIT_HOST="${s%%/*}"; path="${s#*/}" ;;
    ssh://*) s="${s#ssh://}"; GH_SPLIT_HOST="${s%%/*}"; path="${s#*/}"; GH_SPLIT_SSH=true ;;
    *@*:*) s="${s#*@}"; GH_SPLIT_HOST="${s%%:*}"; path="${s#*:}"; GH_SPLIT_SSH=true ;;
    */*/*) GH_SPLIT_HOST="${s%%/*}"; path="${s#*/}" ;;
    */*) GH_SPLIT_HOST='github.com'; path="$s" ;;
    *) return 0 ;;
  esac
  GH_SPLIT_HOST="${GH_SPLIT_HOST#*@}"
  GH_SPLIT_HOST="$(printf '%s' "${GH_SPLIT_HOST%%:*}" | tr '[:upper:]' '[:lower:]')"
  GH_SPLIT_OWNER="${path%%/*}"
  [ "$GH_SPLIT_OWNER" != "$path" ] || GH_SPLIT_OWNER=''
  path="${path#*/}"
  GH_SPLIT_NAME="${path%%/*}"
  GH_SPLIT_NAME="${GH_SPLIT_NAME%.git}"
}

# Whether a remote is a URL: without a scheme nor a user it is a path of this machine.
gh_is_url() { case "$1" in *://* | *@*:*) ;; *) return 1 ;; esac; }

# The owner of a repository of github.com, or of the host the call names (GH_REPO_HOST, which gh_repo
# sets first). Prints nothing for another host or for a text that does not parse.
gh_owner_of() {
  gh_split "$1"
  [ "$GH_SPLIT_HOST" = 'github.com' ] || [ "$GH_SPLIT_HOST" = "$(gh_lower "${GH_REPO_HOST:-github.com}")" ] || return 0
  printf '%s' "$GH_SPLIT_OWNER"
}

# gh_with <token> <arguments of gh>: gh run with <token> in GH_AS_VAR, by an assignment and not as an
# argument of a program (env), which `ps` would show.
gh_with() {
  local tok="$1"
  shift
  if [ "$GH_AS_VAR" = GH_TOKEN ]; then
    GH_TOKEN="$tok" GH_PROMPT_DISABLED=1 gh "$@"
  else
    GH_ENTERPRISE_TOKEN="$tok" GH_PROMPT_DISABLED=1 gh "$@"
  fi
}

# The variable that gives gh the token of <host>: GH_TOKEN where gh reads it, GH_ENTERPRISE_TOKEN on an
# Enterprise Server, which is every other host.
gh_token_var() {
  case "$1" in
    github.com | *.ghe.com | github.localhost) printf 'GH_TOKEN' ;;
    *) printf 'GH_ENTERPRISE_TOKEN' ;;
  esac
}

# The owner a gh call in <dir> reads: the one of <hint> when it names a repository (-R or a pull
# request URL), otherwise the one of the origin remote of <dir>. Prints nothing when unknown.
gh_owner() {
  local dir="$1" hint="${2:-}" url owner
  if [ -n "$hint" ]; then
    gh_owner_of "$hint"
    return 0
  fi
  url="$(git -C "$dir" remote get-url origin 2>/dev/null)" || return 0
  owner="$(gh_owner_of "$url")"
  printf '%s' "$owner"
}

# gh_repo <dir> [<hint>]: the repository a call in <dir> is about, as the path of its REST endpoints, in
# GH_REPO_PATH, and the host gh is told in GH_REPO_HOST (empty for the one gh takes by itself). Returns
# 1 for a hint that names no repository: the origin does not stand in for it.
gh_repo() {
  local text="${2:-}"
  GH_REPO_PATH='{owner}/{repo}'
  GH_REPO_HOST=''
  if [ -z "$text" ]; then
    [ -z "${GH_REPO:-}" ] || return 0
    text="$(git -C "$1" remote get-url origin 2>/dev/null)" || return 0
    gh_is_url "$text" || return 0
  fi
  gh_split "$text"
  if [[ ! "$GH_SPLIT_OWNER/$GH_SPLIT_NAME" =~ ^[A-Za-z0-9_-]+/[A-Za-z0-9._-]+$ ]] || [[ "$GH_SPLIT_NAME" =~ ^\.\.?$ ]] \
     || { [ "$GH_SPLIT_SSH" = true ] && [ "$GH_SPLIT_HOST" != 'github.com' ]; }; then
    [ -z "${2:-}" ]
    return
  fi
  GH_REPO_PATH="$GH_SPLIT_OWNER/$GH_SPLIT_NAME"
  # A text that is only owner/repo names no host: gh takes its own.
  case "$text" in */*/* | *@*:*) ;; *) return 0 ;; esac
  if [ "$GH_SPLIT_HOST" != 'github.com' ] || [ -n "${GH_HOST:-}" ]; then GH_REPO_HOST="$GH_SPLIT_HOST"; fi
}

# gh_api <dir> <hint or ''> <endpoint> [<arguments of gh api>]: the endpoint of a repository (gh_repo),
# asked as an account of it. Sets what gh_as_owner sets.
gh_api() {
  local dir="$1" hint="$2" endpoint="$3"
  shift 3
  if [ -n "${GH_OFFLINE:-}" ]; then
    [ -z "$hint" ] || gh_offline "$dir" "repos/$hint"
    gh_offline "$dir" "$endpoint" "$@"
    return
  fi
  if ! gh_repo "$dir" "$hint"; then
    GH_AS_OUT=''
    GH_AS_ERR="$hint names no repository"
    GH_AS_ACCOUNT='the active account'
    return 1
  fi
  gh_as_owner "$dir" "$(gh_owner "$dir" "$hint")" api "repos/$GH_REPO_PATH/$endpoint" \
    ${GH_REPO_HOST:+--hostname "$GH_REPO_HOST"} "$@"
}

# gh_search <dir> <hint or ''> <words>: what a search finds in the issues of a repository, open and closed,
# in GH_AS_OUT: how many, and one line for each.
gh_search() {
  gh_repo "$1" "$2" || true
  gh_as_owner "$1" "$(gh_owner "$1" "$2")" api search/issues -X GET ${GH_REPO_HOST:+--hostname "$GH_REPO_HOST"} \
    -F "q=repo:$GH_REPO_PATH is:issue $3" -F per_page=100 \
    --jq '"\(.total_count) match(es)", (.items[] | "#\(.number) \(.state) \(.title)")'
}

# gh_label <dir> <hint or ''> <name> <colour> <description>: makes sure the repository has the label.
# GitHub compares the names of labels without case.
gh_label() {
  if [ -n "${GH_OFFLINE:-}" ]; then
    gh_offline "$1" --label "$3" "$4" "$5"
    return
  fi
  gh_api "$1" "$2" 'labels?per_page=100' --paginate --jq '.[].name' || return 1
  printf '%s\n' "$GH_AS_OUT" | grep -qix -- "$3" && return 0
  gh_api "$1" "$2" labels -f "name=$3" -f "color=$4" -f "description=$5"
}

# gh_user <dir>: the login of the account a call in <dir> asks as, in GH_AS_OUT.
gh_user() {
  if [ -n "${GH_OFFLINE:-}" ]; then
    gh_offline "$1" user --jq .login
    return
  fi
  gh_repo "$1" '' || true
  gh_as_owner "$1" "$(gh_owner "$1" '')" api user ${GH_REPO_HOST:+--hostname "$GH_REPO_HOST"} --jq .login
}

# gh_offline <dir> <endpoint or --label> [<arguments>]: the call answered by the folder of GH_OFFLINE.
gh_offline() {
  local dir="$1" lib status
  shift
  lib="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  GH_AS_ACCOUNT="the folder $GH_OFFLINE"
  GH_AS_ERR=''
  GH_AS_OUT="$(cd "$dir" 2>/dev/null && node "$lib/gh-offline.mjs" "$GH_OFFLINE" "$@")"
  status=$?
  [ "$status" -ne 2 ] || exit 2
  return "$status"
}

# gh_cached <cache> <key>: the value of the record of <key>, in GH_HIT. Returns 1 without one.
gh_cached() {
  local rest="$1" record
  GH_HIT=''
  while [ -n "$rest" ]; do
    record="${rest%%$'\n'*}"
    rest="${rest#*$'\n'}"
    if [ -n "$record" ] && [ "${record%%$'\001'*}" = "$2" ]; then
      GH_HIT="${record#*$'\001'}"
      return 0
    fi
  done
  return 1
}

# Sets GH_TOK to the token of <account> on GH_AS_HOST when gh holds one (empty otherwise), from the cache
# after the first lookup. Not run in a command substitution: the cache would be lost with the subshell.
gh_token_of() {
  local account="$1" key="$GH_AS_HOST/$1" tok
  if gh_cached "$GH_TOKEN_CACHE" "$key"; then
    GH_TOK="$GH_HIT"
    return 0
  fi
  tok="$(GH_PROMPT_DISABLED=1 gh auth token -h "$GH_AS_HOST" -u "$account" 2>/dev/null </dev/null)" || tok=''
  GH_TOKEN_CACHE="$GH_TOKEN_CACHE$key"$'\001'"$tok"$'\n'
  GH_TOK="$tok"
}

gh_lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# The accounts gh is signed in to on GH_AS_HOST, one per line, the active one first: asked first, it is
# the one kept for a repository every account sees. `gh auth status` fails when any account has a
# problem and still lists the rest, so its exit status says nothing.
gh_accounts() {
  GH_PROMPT_DISABLED=1 gh auth status --hostname "$GH_AS_HOST" 2>&1 </dev/null | awk '
    function keep() { if (name != "") { if (active) first = first name "\n"; else others = others name "\n" } name = ""; active = 0 }
    /Logged in to|Failed to log in to/ {
      keep()
      if ($0 ~ /Logged in to/) for (i = 1; i < NF; i++) if ($i == "account") name = $(i + 1)
    }
    /Active account: true/ { active = 1 }
    END { keep(); printf "%s%s", first, others }
  '
}

# gh_find_account <owner>: the first signed-in account that the repository of GH_REPO_PATH (gh_repo, which
# every caller runs first) answers, in GH_FOUND (empty with none), kept per repository: two of one owner
# may be seen by different accounts. Nothing is tried when that path is not one of <owner>. A try refused
# with HTTP 401, 403 or 404 goes on to the next account. Any other failure, a rate limit too, does not
# say what that account sees: no other is tried, so that none answers in its place, and nothing is kept.
gh_find_account() {
  local owner="$1" account key refusal
  GH_FOUND=''
  [ "$(gh_lower "${GH_REPO_PATH%%/*}")" = "$(gh_lower "$owner")" ] || return 0
  key="$GH_AS_HOST/$(gh_lower "$GH_REPO_PATH")"
  if gh_cached "$GH_FOUND_CACHE" "$key"; then
    GH_FOUND="$GH_HIT"
    return 0
  fi
  # The list is read on its own descriptor, so that no gh call can read it.
  while IFS= read -r account <&3; do
    [ -n "$account" ] || continue
    gh_token_of "$account"
    [ -n "$GH_TOK" ] || continue
    # What the try says is only matched here, never printed: it may hold the token.
    if refusal="$(gh_with "$GH_TOK" api "repos/$GH_REPO_PATH" \
         ${GH_REPO_HOST:+--hostname "$GH_REPO_HOST"} 2>&1 >/dev/null </dev/null)"; then
      GH_FOUND="$account"
      break
    fi
    case "$refusal" in
      *'rate limit'*) return 0 ;;
      *'HTTP 401'* | *'HTTP 403'* | *'HTTP 404'*) ;;
      *) return 0 ;;
    esac
  done 3<<< "$(gh_accounts)"
  GH_FOUND_CACHE="$GH_FOUND_CACHE$key"$'\001'"$GH_FOUND"$'\n'
}

# gh_account_for <dir> <owner>: the account a call about a repository of <owner> borrows (the head of
# this file says which), its token in GH_TOK (empty for the active one) and its name in GH_AS_ACCOUNT.
gh_account_for() {
  local dir="$1" owner="$2" named origin
  named="$(cd "$dir" 2>/dev/null && tc_get tracker.account)"
  origin="$(git -C "$dir" remote get-url origin 2>/dev/null)" || origin=''
  gh_split "$origin"
  if [ -n "$named" ] && [ "$GH_SPLIT_HOST" = "$GH_AS_HOST" ] \
     && [ "$(gh_lower "$(gh_owner "$dir")")" = "$(gh_lower "$owner")" ]; then
    gh_token_of "$named"
    if [ -n "$GH_TOK" ]; then
      GH_AS_ACCOUNT="the account of tracker.account ($named)"
      return 0
    fi
  fi
  gh_token_of "$owner"
  if [ -n "$GH_TOK" ]; then
    GH_AS_ACCOUNT="the owner's account ($owner)"
    return 0
  fi
  gh_find_account "$owner"
  # The tries leave their last token in GH_TOK: without an account found, none is borrowed.
  GH_TOK=''
  [ -n "$GH_FOUND" ] || return 0
  gh_token_of "$GH_FOUND"
  [ -z "$GH_TOK" ] || GH_AS_ACCOUNT="the signed-in account ($GH_FOUND)"
}

# gh_as_owner <dir> <owner> <gh arguments>: runs gh in <dir>, as an account of a repository of <owner>
# when it can. gh_repo is run before it, for the same repository.
gh_as_owner() {
  local dir="$1" owner="$2" tok='' errfile status line=''
  shift 2
  GH_AS_OUT=''
  GH_AS_ERR=''
  GH_AS_ACCOUNT='the active account'
  GH_AS_HOST="$(gh_lower "${GH_REPO_HOST:-github.com}")"
  GH_AS_VAR="$(gh_token_var "$GH_AS_HOST")"
  local chosen="${GH_TOKEN:-}${GITHUB_TOKEN:-}${GH_HOST:-}${GH_REPO:-}"
  [ "$GH_AS_VAR" = GH_TOKEN ] || chosen="$chosen${GH_ENTERPRISE_TOKEN:-}${GITHUB_ENTERPRISE_TOKEN:-}"
  if [ -z "$chosen" ] && [ -n "$owner" ] && command -v gh >/dev/null 2>&1; then
    gh_account_for "$dir" "$owner"
    tok="$GH_TOK"
  fi
  errfile="$(mktemp "${TMPDIR:-/tmp}/trellis-gh.XXXXXX" 2>/dev/null)" || errfile=
  if [ -n "$tok" ]; then
    GH_AS_OUT="$(cd "$dir" 2>/dev/null && gh_with "$tok" "$@" 2>"${errfile:-/dev/null}" </dev/null)"
  else
    GH_AS_OUT="$(cd "$dir" 2>/dev/null && GH_PROMPT_DISABLED=1 gh "$@" 2>"${errfile:-/dev/null}" </dev/null)"
  fi
  status=$?
  if [ -n "$errfile" ]; then IFS= read -r line < "$errfile" 2>/dev/null || true; rm -f "$errfile"; fi
  [ -n "$tok" ] && line="${line//"$tok"/***}"
  GH_AS_ERR="$line"
  return "$status"
}
