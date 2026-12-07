// GitHub from a folder, for a session that has no gh (lib/gh.sh, GH_OFFLINE, holds the contract).
//   node gh-offline.mjs <dir> <endpoint> [<arguments of gh api>]
//   node gh-offline.mjs <dir> --label <name> <colour> <description>
// A read is answered from the folder, as `gh api` with its --jq would print it:
//   user                   user.json, the REST object of `user`
//   issues/<n>             issue.json, the REST object of `issues/<n>`, whose number is <n>
//   issues/<n>/comments    comments.json, the REST array of its comments, every page joined
//   pulls                  pulls.json, the REST array of the open pull requests of the repository
// A write (a method other than GET, or fields) is appended to <dir>/writes.jsonl, one JSON object per
// line: {method, path, fields, bodyFile}, with path repos/<owner>/<repo>/<endpoint>. A field read from a
// file (`-F body=@<file>`) is copied into the folder, and bodyFile is its absolute path. --label writes
// the read of the labels with the creation it gates: {method: "GET", path, absent: <name>, then: <the
// write>, paginate: true}, which the session makes only when the answer, every page joined, has no label
// of that name (without case). <owner>/<repo> is the one of the repository_url of issue.json, never
// the origin remote, which a proxy can hide: without it, a write exits 2.
// GH_OFFLINE_UNASSIGNED=<n> gives the write a precondition: {method: "GET", path: issues/<n>, expect:
// {assignees: []}}, which the session reads first, and it makes the write only when it holds; and a
// postcondition, the same read expecting {assignees: [{login}, ...]} of the ones written, which it reads
// after, with onFail: {method: "DELETE", path, fields: {assignees: [<login>, ...]}}. An expect is read
// with each array as the set of its logins, compared without case: the other fields of the answer do not
// count. A precondition or a postcondition that does not hold ends the run: the assignment did not hold.
// The session makes no further write of writes.jsonl and no `trellis issue stop`; after a postcondition
// it first sends onFail, and when that fails too it ends the same way, saying the assignment is left.
// Exit 0 with the answer, 2 when the folder cannot answer: a file missing, a field missing (named with
// its file), another endpoint.

import {appendFileSync, copyFileSync, existsSync, readFileSync} from 'node:fs';
import path from 'node:path';
import {repoOfIssue} from './github.mjs';

const [, , dir, ...args] = process.argv;

function fail(text) {
  console.error(`offline: ${text}`);
  process.exit(2);
}

function load(file) {
  const at = path.join(dir, file);
  if (!existsSync(at)) fail(`${at} is missing: the session saves it from its tool`);
  try {
    return JSON.parse(readFileSync(at, 'utf8'));
  } catch (error) {
    return fail(`${at} is not JSON: ${error.message}`);
  }
}

/** Each field of `fields` that `object` lacks is an error naming the file and the field. */
function want(object, fields, file, what = 'the object') {
  if (object === null || typeof object !== 'object' || Array.isArray(object)) fail(`${file}: ${what} is not an object`);
  const missing = fields.filter(f => !(f in object));
  if (missing.length) fail(`${file}: ${what} has no ${missing.join(', ')}`);
}

function list(file, fields, what) {
  const value = load(file);
  if (!Array.isArray(value)) fail(`${file} is not an array`);
  value.forEach((item, i) => want(item, fields, file, `${what} ${i + 1}`));
  return value;
}

function repo() {
  const at = path.join(dir, 'issue.json');
  let named = '';
  try {
    named = existsSync(at) ? repoOfIssue(JSON.parse(readFileSync(at, 'utf8'))) : '';
  } catch {
    // A broken issue.json names no repository.
  }
  return named || fail('the repository is unknown: the repository_url of issue.json in the folder gives it');
}

function record(write) {
  appendFileSync(path.join(dir, 'writes.jsonl'), `${JSON.stringify(write)}\n`);
}

const writesSoFar = () => (existsSync(path.join(dir, 'writes.jsonl')) ? readFileSync(path.join(dir, 'writes.jsonl'), 'utf8').split('\n').filter(Boolean).length : 0);

if (args[0] === '--label') {
  const [, name, color, description] = args;
  const base = `repos/${repo()}/labels`;
  record({method: 'GET', path: `${base}?per_page=100`, paginate: true, absent: name, then: {method: 'POST', path: base, fields: {name, color, description}}});
  process.exit(0);
}

const [endpoint, ...rest] = args;
let method = '';
let jq = '';
let bodyFile = '';
const fields = {};
for (let i = 0; i < rest.length; i++) {
  const a = rest[i];
  if (a === '-X' || a === '--method') method = rest[++i];
  else if (a === '--jq') jq = rest[++i];
  else if (a === '--paginate') continue;
  else if (a === '-f' || a === '-F') {
    const pair = rest[++i];
    const at = pair.indexOf('=');
    const key = pair.slice(0, at);
    const value = pair.slice(at + 1);
    if (a === '-F' && value.startsWith('@')) {
      bodyFile = path.join(path.resolve(dir), `write-${writesSoFar() + 1}-${key}.md`);
      copyFileSync(value.slice(1), bodyFile);
    } else if (key.endsWith('[]')) {
      (fields[key.slice(0, -2)] ||= []).push(value);
    } else {
      fields[key] = value;
    }
  } else fail(`gh api ${a} is not served offline`);
}
method ||= Object.keys(fields).length || bodyFile ? 'POST' : 'GET';

if (method !== 'GET') {
  const n = process.env.GH_OFFLINE_UNASSIGNED;
  const read = expect => ({method: 'GET', path: `repos/${repo()}/issues/${n}`, expect});
  const gated = () => {
    const logins = fields.assignees ?? [];
    const onFail = {method: 'DELETE', path: `repos/${repo()}/issues/${n}/assignees`, fields: {assignees: logins}};
    return {precondition: read({assignees: []}), postcondition: {...read({assignees: logins.map(login => ({login}))}), onFail}};
  };
  const precondition = n ? gated() : {};
  record({method, path: `repos/${repo()}/${endpoint}`, fields, ...(bodyFile ? {bodyFile} : {}), ...precondition});
  process.exit(0);
}

/** Prints a value as gh api does with the filter of the caller. */
function answer(value) {
  const filters = {'': v => [v], '.login': v => [v.login], '.state': v => [v.state], '.[]': v => v};
  const filter = filters[jq];
  if (!filter) fail(`the filter ${jq} is not served offline`);
  for (const v of filter(value)) console.log(typeof v === 'string' ? v : JSON.stringify(v));
  process.exit(0);
}

const [where] = endpoint.split('?');
let m;
if (where === 'user') {
  const user = load('user.json');
  want(user, ['login'], 'user.json');
  answer(user);
}
if ((m = /^issues\/(\d+)$/.exec(where))) {
  const issue = load('issue.json');
  want(issue, ['number', 'state', 'labels', 'assignees', 'body', 'author_association', 'created_at', 'user'], 'issue.json');
  if (String(issue.number) !== m[1]) fail(`issue.json is #${issue.number}, not #${m[1]}`);
  answer(issue);
}
if (/^issues\/\d+\/comments$/.test(where)) answer(list('comments.json', ['body', 'author_association', 'created_at', 'user'], 'comment'));
if (where === 'pulls') answer(list('pulls.json', ['number', 'body'], 'pull request'));
fail(`the folder cannot answer GET ${endpoint}`);
