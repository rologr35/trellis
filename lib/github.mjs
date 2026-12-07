// What is read from an object of GitHub's REST interface, shared by the scripts and lib/gh-offline.mjs.

/** The owner/repo of an issue, from its repository_url (github.com's, or the /api/v3 of GitHub Enterprise), or '' when it names none. */
export const repoOfIssue = issue => /^https:\/\/(?:api\.github\.com|[^/\s]+\/api\/v3)\/repos\/([\w.-]+\/[\w.-]+)$/.exec(issue?.repository_url ?? '')?.[1] ?? '';
