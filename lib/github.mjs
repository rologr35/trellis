// What is read from an object of GitHub's REST interface, shared by the scripts and lib/gh-offline.mjs.
// The hosts read: github.com (API api.github.com), an Enterprise Server (API <host>/api/v3) and Enterprise
// Cloud with data residency (<subdomain>.ghe.com, API api.<subdomain>.ghe.com).

// A repository_url of github.com's API, of a ghe.com subdomain's, or of the /api/v3 of an Enterprise Server.
const REPOSITORY_URL = /^https:\/\/(?:api\.github\.com|api\.([\w-]+\.ghe\.com)|([^/\s]+)\/api\/v3)\/repos\/([\w.-]+\/[\w.-]+)$/;

/** The owner/repo of an issue, from its repository_url, or '' when it names none. */
export const repoOfIssue = issue => REPOSITORY_URL.exec(issue?.repository_url ?? '')?.[3] ?? '';

/** The host of the web pages of an issue's repository: github.com, unless its repository_url names another. */
export function hostOfIssue(issue) {
  const found = REPOSITORY_URL.exec(issue?.repository_url ?? '');
  return found?.[1] ?? found?.[2] ?? 'github.com';
}

/** The host and owner/repo of the web URL of an issue or a pull request, on any host, or null. */
export function repoOfWebUrl(url) {
  const found = /^https:\/\/([^/\s]+)\/([\w.-]+\/[\w.-]+)\/(?:issues|pull)\/\d+$/.exec(url ?? '');
  return found ? {host: found[1], repo: found[2]} : null;
}
