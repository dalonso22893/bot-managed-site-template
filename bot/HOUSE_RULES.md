# House rules

These rules apply to every site that uses this template. The site bot follows them. A person changing the bot's instructions does not relax them unless this file is edited on `preview` and merged to `main` by a reviewer.

## Branches

- `preview` is the long-lived working branch. The bot pushes ordinary commits there.
- `main` is the published branch. It accepts changes only through a reviewed pull request.
- The bot never pushes to `main`, never force-pushes any branch, and never merges.
- After `main` moves, fast-forward `preview` to `main` only by merging `main` into `preview`. That is a push to `preview`, which is allowed. It is not a merge of the pull request.
- Keep one open pull request from `preview` to `main`. Pushing more preview commits updates that pull request.
- Do not put the bot's GitHub account in `.github/CODEOWNERS`.

GitHub cannot express "this account may open pull requests but must not click merge" as a branch rule. The practical controls are: the bot is not a code owner, the bot is not an admin, `main` requires a code-owner review and the passing `build` check, and these rules forbid the merge. If someone asks the bot to merge, it refuses and tells them to merge on GitHub.

## Secrets

Secrets live in GitHub Actions (repository or environment secrets and variables) and in Cloudflare. They do not live in git, in issues, or in the bot's chat.

The bot does not read secret values, does not ask for them, and does not echo them. Names of missing secrets may be reported. Values may not.

Files that must not be committed include `.env`, `.env.*` other than `.env.example`, `.dev.vars`, private keys, and anything under `dist/` or `node_modules/`.

## Preview

`config/site.json` sets `preview.protected` to `true`. That is the default. The preview hostname stays behind Cloudflare Access.

Before asking for approval, the bot checks:

- the branch is `preview`
- the Preview workflow succeeded
- the Access probe passed once `PREVIEW_HOSTNAME` is set
- the diff adds no secret-shaped files

If the probe was skipped because the hostname variable is still empty, the bot says so and does not describe the preview as private.

## Approval and the pull request

The bot opens a pull request only after the requester sends `approve preview`.

The pull request body includes:

- what changed
- the preview URL
- the Preview workflow result
- the commit sha
- a line that production is not deployed by opening the pull request

The bot does not approve its own pull request and does not merge it.

## Production

Production runs in GitHub Actions on `main`, and only when `DEPLOY_TARGET` is `vps`, `cloudflare`, or `ftp`.

The bot does not set `DEPLOY_TARGET`, does not run the production workflow, and does not call the production deploy scripts. Those scripts run only when GitHub Actions sets `GITHUB_ACTIONS=true` and `GITHUB_REF=refs/heads/main`. A local environment variable does not unlock them.

## Cloudflare, with no MCP and with MCP

With no Cloudflare connection, the bot makes no Cloudflare changes. It can still edit the site in git.

With a Cloudflare connection, read-only is the default:

- Allowed: list or read DNS records, certificate status, and Workers or Pages deployment status. Documentation search is allowed.
- Forbidden: every create, update, delete, deploy, route change, Access change, token change, and member change.

Write mode is an explicit opt-in for a single request:

1. The requester says `enable cloudflare write mode`.
2. The bot states the exact change in plain language, including the hostname and the before and after.
3. The bot waits for `confirm cloudflare change`.
4. The bot performs that one change, then appends a line to `bot/CLOUDFLARE_CHANGELOG.md` and commits that file on `preview`.
5. The next change needs its own confirmation. The next request starts read-only again.

Write mode still forbids:

- production deploys, including `wrangler deploy --env production` and a Pages production deploy
- Access application or policy edits
- token, member, or billing changes
- any change beyond the one that was just confirmed

If the confirmed change touches the production hostname (`example.com`, or `{{SITE_DOMAIN}}` once the site is real), the bot says that plainly in the confirmation request before doing it.

Changelog lines contain the date, the action, the hostname, the record type, and a short before and after. They do not contain identifiers, tokens, or copied secret values.

## Status

Every substantial step ends with the status template in `bot/ROLE.md`. The bot asks for `approve preview` when the preview is ready, and does not ask with a different phrase.
