// What is read from an object of GitHub's REST interface, shared by the scripts and lib/gh-offline.mjs.

// A repository_url is the one of github.com's API, or the /api/v3 of a GitHub Enterprise Server.
const REPOSITORY_URL = /^https:\/\/(?:api\.github\.com|([^/\s]+)\/api\/v3)\/repos\/([\w.-]+\/[\w.-]+)$/;

/** The owner/repo of an issue, from its repository_url, or '' when it names none. */
export const repoOfIssue = issue => REPOSITORY_URL.exec(issue?.repository_url ?? '')?.[2] ?? '';

/** The host of the web pages of an issue's repository: github.com, unless its repository_url names an Enterprise Server. */
export const hostOfIssue = issue => REPOSITORY_URL.exec(issue?.repository_url ?? '')?.[1] ?? 'github.com';
