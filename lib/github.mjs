// What is read from an object of GitHub's REST interface, shared by the scripts and lib/gh-offline.mjs.

/** The owner/repo of an issue, from its repository_url, or '' when it names none. */
export const repoOfIssue = issue => /^https:\/\/api\.github\.com\/repos\/([\w.-]+\/[\w.-]+)$/.exec(issue?.repository_url ?? '')?.[1] ?? '';
