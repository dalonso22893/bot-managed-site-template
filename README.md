# Bot-managed site template

A private-to-public starting point for a website run by a site bot. The bot edits a long-lived `preview` branch. GitHub Actions publishes that branch to a Cloudflare Worker that sits behind Cloudflare Access. A person reviews a pull request into `main` and merges it. The merge publishes the site to a VPS, to Cloudflare, or over FTP, whichever `DEPLOY_TARGET` selects.

No client names, live domains, tokens, or account identifiers belong in this repository. The domain placeholder is `example.com`. Where a step needs the real domain, the token is `{{SITE_DOMAIN}}`.

This repository does not change its own visibility, rulesets, or secrets. A person does those steps after review. How to report a problem, and what the bot is not allowed to do, is in [SECURITY.md](SECURITY.md).

## Contents

- [Use this template](#use-this-template)
- [Lifecycle](#lifecycle)
- [Repository layout](#repository-layout)
- [Swap the build](#swap-the-build)
- [Branches](#branches)
- [Preview deploy](#preview-deploy)
- [Protected main](#protected-main)
- [Production deploy](#production-deploy)
- [Secrets and variables](#secrets-and-variables)
- [Site bot](#site-bot)
- [Cloudflare MCP](#cloudflare-mcp)
- [Cloudflare setup](#cloudflare-setup)
- [Troubleshooting](#troubleshooting)
- [Decisions](#decisions)
- [License](#license)
- [Security](SECURITY.md)

## Use this template

1. On GitHub, open this repository's settings and mark it as a template repository when you want the **Use this template** button. That checkbox is a human setting. Copying the files into a new private repository works before you flip it.
2. Create the new site repository. Keep it private until the placeholders are gone and you mean to publish the code.
3. Replace `REPLACE_WITH_GITHUB_USERNAME` in `.github/CODEOWNERS` with the GitHub username of the person who reviews `main`. Do not put the site bot there.
4. In `wrangler.jsonc` and `config/site.json`, rename `example-site` and `example-site-preview` if this account will host more than one site. Point the hostnames at `{{SITE_DOMAIN}}` and `preview.{{SITE_DOMAIN}}`. `config/site.json` keeps `"protected": true`.
5. Follow [Cloudflare setup](#cloudflare-setup) and [Secrets and variables](#secrets-and-variables).
6. Run the [branch protection](#protected-main) command after `CODEOWNERS` is real.
7. After this template is on `main`, fast-forward `preview` so the long-lived branch has the workflows:

   ```bash
   git fetch origin
   git checkout preview
   git merge origin/main
   git push origin preview
   ```

   Do that after the preview secrets exist, or the first Preview workflow will fail and name the missing secrets.
8. Give the site bot `bot/ROLE.md` as its instructions. It also follows `bot/HOUSE_RULES.md`.

`preview` on this template repository starts at the stub commit. It does not contain the template until someone merges `main` into it. That is deliberate: the template itself is reviewed through a pull request into `main`.

## Lifecycle

```mermaid
flowchart TD
  req[Change request] --> bot[Bot commits on preview]
  bot --> push[Push to preview]
  push --> build[GitHub Actions builds dist]
  build --> worker[Deploy the preview Worker]
  worker --> access[Cloudflare Access]
  access --> look[Requester reviews the preview]
  look -->|more changes| bot
  look -->|approve preview| pr[Bot opens a pull request]
  pr --> qa[Owner reviews main and merges]
  qa --> prod[Production workflow]
  prod --> choice{DEPLOY_TARGET}
  choice -->|vps| vps[rsync over SSH]
  choice -->|cloudflare| cf[Production Worker]
  choice -->|ftp| ftp[FTP or FTPS]
```

The bot never pushes to `main` and never deploys production. Opening the pull request does not publish the site. Merging it does, and only when a production target is selected.

## Repository layout

| Path | Purpose |
| --- | --- |
| `site/` | Default site. The build copies it to `dist/`. |
| `scripts/` | Build, checks, deploys, Access probe, branch-protection helper. |
| `wrangler.jsonc` | Preview and production Workers. No routes, so deploys do not edit DNS. |
| `config/site.json` | Protected-preview default and the placeholder hostnames. |
| `.github/workflows/ci.yml` | Required check on pull requests to `main`. Builds the site and lints the workflows. |
| `.github/workflows/preview.yml` | Push to `preview`. Deploys the preview Worker. |
| `.github/workflows/production.yml` | Push to `main`. Deploys the selected production target. |
| `.github/rulesets/` | Ruleset JSON a person applies with `gh api`. |
| `.github/CODEOWNERS` | Who must approve `main`. |
| `bot/` | Role prompt, house rules, and the optional Cloudflare MCP guide. |
| `ADOPTION.md` | Checklist for moving an existing site onto this setup. |
| `SECURITY.md` | How to report an issue, where secrets live, and what the bot may not do. |
| `.env.example` | Names only. Real values stay in GitHub or Cloudflare. |

`dist/`, `node_modules/`, `.env`, and `.dev.vars` are gitignored.

## Swap the build

The default build is `npm run build`, which runs `node scripts/build.mjs` and copies `site/` to `dist/`. There is no framework.

To use another static-site tool, set the repository variable `BUILD_COMMAND` to a command that writes `dist/index.html`. The workflows call `scripts/ci-build.sh`, which runs `BUILD_COMMAND` when it is set and `npm run build` otherwise.

Examples, each as the whole value of `BUILD_COMMAND`:

```bash
hugo --destination dist
npx @11ty/eleventy --output=dist
npm run generate && cp -R public/. dist/
```

Leave the output directory as `dist/`. The Worker config and the CI check both expect it. A tool that cannot write there needs the same path changed in `wrangler.jsonc` (`assets.directory` on both environments) and in `scripts/ci-build.sh`.

`BUILD_COMMAND` is a repository variable, so only someone who can edit variables can change what CI runs. The site bot does not set it.

## Branches

| Branch | Who writes | What runs |
| --- | --- | --- |
| `preview` | The site bot, and people when they need to | Preview workflow: build, deploy the preview Worker, probe Access |
| `main` | Nobody directly, once the ruleset is on | Production workflow: build, then the selected deploy |

Pull requests into `main` run the CI workflow. Its job is named `build`. That job is the required status check. It does not deploy.

The Preview workflow is not a required check. It runs on pushes to `preview`, not on every pull request. A required check that never runs will block the merge, so only `build` is required. The bot still has to report the Preview workflow result, and the reviewer looks at the preview before merging.

## Preview deploy

Pushes to `preview` run `.github/workflows/preview.yml` in the GitHub environment named `preview`.

The job builds `dist/` and runs `npx wrangler deploy --env preview`. That publishes the Worker `example-site-preview` (rename it per site). The Worker serves static assets only. There is no Worker script until a later site adds a `main` entry.

`workers_dev` and `preview_urls` are `false` on both environments. A `workers.dev` hostname or a version preview URL would be a second door into the site. Custom domains are attached in the dashboard, not in `wrangler.jsonc`, so a later deploy does not replace them and the deploy token does not need DNS edit.

The first successful deploy creates the Worker even though it has no public hostname yet. Attach the hostname after that.

If `CLOUDFLARE_API_TOKEN` or `CLOUDFLARE_ACCOUNT_ID` is missing, the job fails and names the missing settings. It does not print values. CI on a pull request does not run this job, so a new repository can still pass `build` before Cloudflare is configured.

Do not add required reviewers to the `preview` environment. The bot has to deploy without a click. Required reviewers belong on `production`.

### Protected preview

`config/site.json` sets `preview.protected` to `true`. CI fails if that flag is turned off. Turning the preview into a public site is a deliberate edit of that file and of `scripts/check.mjs` in the same change.

Protection has two layers. Use both.

1. **The preview hostname** gets a self-hosted Access application. This is the URL people open, `preview.example.com` until you replace it.
2. **The preview Worker** is protected for all of its traffic. That covers the hostname, and it also covers `workers.dev` and version URLs if someone turns them on later. On this Worker, choose **All traffic**. The dashboard phrase "Previews only" means Cloudflare's version URLs, not this repository's `preview` branch. This Worker's whole life is the preview.

Do not enable account-wide "Protect all Workers" if the production Worker should be public. Protect `example-site-preview` only. Leave the production Worker unprotected unless the production site itself should require sign-in.

Who may open the preview: the people you list. The default policy is an Allow policy with an Include rule of specific email addresses, or Cloudflare account members. Do not use Everyone. Do not add a Bypass policy. Session duration: 24 hours. One-time PIN is enough when you do not already have an identity provider.

The exact clicks are in [Put the preview behind Access](#put-the-preview-behind-access).

After Access exists, set the repository variable `PREVIEW_HOSTNAME` to the hostname (`preview.example.com` in the sample config). The next preview deploy requests the URL and fails unless the response points at `cloudflareaccess.com`. Until the variable is set, the probe is skipped and the log says so. `PREVIEW_ACCESS_CHECK=false` also skips it. Use that only while bootstrapping, then set it back to `true`. The bot must not treat a skipped probe as a private preview.

## Protected main

The ruleset applies to the default branch (`~DEFAULT_BRANCH`), which is `main`. `main` requires a pull request, one approval from the code owner, resolved review conversations, and a passing `build` check. The branch must be up to date with `main`. New pushes dismiss earlier approvals, and the most recent push must be approved by someone other than the account that pushed it. Force-pushes and deletion are blocked.

The only bypass is the **Repository admin** role, set to **For pull requests only**. Nobody, including the admin, can push or force-push straight to `main`. The bypass exists because a one-person team cannot approve its own pull request: when you pushed the last commit yourself, you merge with **Merge without waiting for requirements to be met**. When the bot pushed the last commit, approve its pull request as the code owner and merge normally. Do not set the admin bypass to **Always allow**, which would let pushes skip the pull request. Do not grant the bot admin.

The bot is not a code owner, so it cannot satisfy the review by itself, and `require_last_push_approval` stops it from approving its own latest push. GitHub will still let any account with write access press merge after that review exists. The bot's rules forbid that press.

If you adopt this template into an existing site that has no `build` job yet, remove the `required_status_checks` rule before you apply the ruleset, and add it back once `ci.yml` is in place. A required check that never runs blocks every merge.

Replace the `CODEOWNERS` placeholder before you apply the ruleset. A placeholder cannot approve anything, and the ruleset would make `main` unmergeable.

Rulesets on a private personal repository need GitHub Pro or a plan that includes them. A public repository includes them. If the API refuses, that is the usual reason. This template does not change repository visibility for you.

Confirm the check name after CI has run once on a pull request:

```bash
gh pr checks
```

The job name in `.github/workflows/ci.yml` is `build`. The ruleset requires the context `build` from GitHub Actions (integration id `15368`). If the check list shows a different string, put that exact string in `.github/rulesets/protect-main.json` before you create the ruleset.

Apply it with the helper, which also creates the `preview` and `production` environments and limits each one to its branch:

```bash
I_UNDERSTAND=1 bash scripts/github-setup.sh
```

Or apply only the main ruleset:

```bash
gh api --method POST \
  -H "Accept: application/vnd.github+json" \
  -H "X-GitHub-Api-Version: 2026-03-10" \
  "/repos/{owner}/{repo}/rulesets" \
  --input .github/rulesets/protect-main.json
```

Replace `{owner}/{repo}` with the repository, or let the helper read it from `gh`. Run the helper from a checkout of the default branch. It refuses to run while `CODEOWNERS` still contains the placeholder, and it will not duplicate a ruleset that already exists.

The helper also creates `.github/rulesets/protect-preview.json`: direct pushes to `preview` stay allowed, force-push and deletion do not. Nobody is on its bypass list, including admins. If `preview` history ever has to be rewritten, disable the ruleset for the push and re-enable it straight after. Skip that file with `SKIP_PREVIEW_RULESET=1`.

The production environment is created without required reviewers. Add yourself in **Settings → Environments → production** if a person should approve the production job itself, in addition to approving the pull request. That gate is optional. Leave the preview environment without required reviewers.

A second click, for the user id of the reviewer:

```bash
gh api user --jq .id
```

Then add that id in the environment settings UI. Re-running the helper does not overwrite an environment that already exists, so adding a reviewer is safe.

## Production deploy

`.github/workflows/production.yml` runs on every push to `main`, including the merge commit. It always builds. It deploys only when the repository variable `DEPLOY_TARGET` is set.

| `DEPLOY_TARGET` | What happens |
| --- | --- |
| unset, or `none` | Build, then skip the deploy. The job does not request the production environment. |
| `vps` | `rsync` over SSH. Missing secrets fail the job by name. |
| `cloudflare` | `wrangler deploy --env production`. Missing secrets fail the job by name. |
| `ftp` | FTP or FTPS via `lftp`. Missing secrets or an unknown protocol fail the job. |
| anything else | The job fails and lists the allowed values. |

When a real target is set, the job uses the GitHub environment `production`. You can require a reviewer on that environment. The environment, once the helper has created it, accepts deployments only from `main`. The workflow also has a job-level condition so a manual run publishes only when the selected ref is `refs/heads/main`, including before that environment policy exists.

`scripts/deploy-production.sh`, `scripts/deploy-vps.sh`, `scripts/deploy-ftp.sh`, and the production path of `scripts/deploy-cloudflare.sh` refuse to run unless `GITHUB_ACTIONS` is `true` and `GITHUB_REF` is `refs/heads/main`. Those values come from GitHub Actions. Setting a local variable does not unlock a production deploy. Preview deploys are a different command and are not covered by this gate.

### VPS

The job syncs `dist/` to `VPS_PATH` and deletes files in that directory that are not in the build. The path must be an absolute directory that holds only this site. `/`, `/var`, `/home`, and similar roots are rejected.

`VPS_KNOWN_HOSTS` is required. On a machine that already trusts the server:

```bash
ssh-keyscan -p 22 -H your.host.example
```

Store the output as the secret. The workflow uses `StrictHostKeyChecking=yes` and does not accept a new host key on its own.

The private key is the PEM text, including the begin and end lines. A key stored as a single line with escaped newlines is accepted. The public key is installed in `authorized_keys` for `VPS_USER`. The job does not print the key.

Uploaded files are mode `644` and directories `755`.

### Cloudflare

`wrangler deploy --env production` publishes the Worker named in `env.production` (`example-site` until you rename it). Attach `example.com` as a custom domain in the dashboard when this is the production host. Do not also point an A record at a VPS.

### FTP

`FTP_PROTOCOL` is `ftps` or `ftp`. FTPS checks the server certificate. Plain `ftp` is allowed and prints a warning that the password is not encrypted. Prefer `ftps`.

`FTP_PATH` follows the same "not the root of the disk" rule as the VPS path. `/public_html` is a normal value.

## Secrets and variables

Set secrets and variables in GitHub. Environment values override repository values of the same name. Use the `preview` environment for the preview Worker token and the `production` environment for production credentials when they differ. The account id can live once at repository scope if both environments should see it.

Nothing in this table is a value. The cells are names.

| Name | Kind | Where | Used by | Purpose |
| --- | --- | --- | --- | --- |
| `CLOUDFLARE_API_TOKEN` | Secret | `preview`, and `production` if the target is `cloudflare` | Preview deploy, production Cloudflare deploy | Wrangler authentication. |
| `CLOUDFLARE_ACCOUNT_ID` | Secret | Repository, or both environments | Both Cloudflare deploys | Selects the account. Stored as a secret so logs mask it. |
| `DEPLOY_TARGET` | Variable | Repository | Production workflow | `vps`, `cloudflare`, `ftp`, or empty. |
| `BUILD_COMMAND` | Variable | Repository | CI, preview, production | Optional replacement for `npm run build`. |
| `PREVIEW_HOSTNAME` | Variable | Repository | Preview Access probe | Hostname only, such as `preview.example.com`. |
| `PREVIEW_ACCESS_CHECK` | Variable | Repository | Preview Access probe | `true` by default. `false` skips the probe during bootstrap. |
| `VPS_HOST` | Secret | `production` | VPS deploy | SSH host. |
| `VPS_USER` | Secret | `production` | VPS deploy | SSH user. |
| `VPS_SSH_KEY` | Secret | `production` | VPS deploy | Private key PEM. |
| `VPS_KNOWN_HOSTS` | Secret | `production` | VPS deploy | `ssh-keyscan` output. |
| `VPS_PORT` | Variable | `production` | VPS deploy | Defaults to `22`. |
| `VPS_PATH` | Secret | `production` | VPS deploy | Absolute site directory. |
| `FTP_HOST` | Secret | `production` | FTP deploy | FTP host. |
| `FTP_USER` | Secret | `production` | FTP deploy | FTP user. |
| `FTP_PASSWORD` | Secret | `production` | FTP deploy | Passed to `lftp` through the environment, not the command line. |
| `FTP_PROTOCOL` | Variable | `production` | FTP deploy | `ftps` or `ftp`. |
| `FTP_PORT` | Variable | `production` | FTP deploy | Defaults to `21`. |
| `FTP_PATH` | Secret | `production` | FTP deploy | Remote directory. |

GitHub records these. Cloudflare holds the tokens themselves, the zone, Access, and the Worker hostnames. Do not commit them.

### Minimum Cloudflare token permissions

Create a custom token. Include one account, and include one zone when a zone permission is present. Do not start from the broad "Edit Cloudflare Workers" template. Do not enable client IP filtering on a token used from GitHub Actions or from the MCP server. Runner addresses change, and the MCP server rejects IP-filtered tokens.

The token screen on some accounts still shows legacy permission groups. On others it shows Workers roles (Admin, Editor). Use the row that matches the screen you see.

| Use | Legacy permission groups | Newer Workers roles | Zone scope |
| --- | --- | --- | --- |
| First deploy, which creates the Workers | Account / Workers Scripts / Edit, Account / Account Settings / Read | Workers Admin on the Workers product | None. This template does not edit DNS. |
| Later production deploys from GitHub Actions | Account Settings Read. Avoid Workers Scripts Edit once the Worker exists. | Workers Editor on the production Worker only | None. |
| MCP read-only | Account Settings Read, Workers Scripts Read, Cloudflare Pages Read, Zone Read, DNS Read, SSL and Certificates Read | A read role is enough if the screen offers one. Do not grant Editor or Admin. | The one zone. |
| MCP write, opt-in | The read-only set, plus DNS Edit and Workers Routes Edit. Do not add Workers Scripts Edit. | Editor on the preview Worker only, plus DNS edit on the zone | The one zone. |

The legacy account-level **Workers Scripts Edit** permission can publish the production Worker. It is not limited to preview. Do not grant it to the site bot or to the MCP token. For that token, use the per-Worker **Editor** role scoped to the preview Worker only (`example-site-preview` until you rename it). The GitHub Actions production token is a different secret, stored on the `production` environment, and it is the automation credential that may publish the production Worker.

Dashboard clicks that attach a custom domain use your user account, not this token. Keep DNS edit off the Actions token so a workflow cannot retarget the zone.

Access, tokens, members, and billing stay off every bot token. Details and the write-mode rules are in [Cloudflare MCP](#cloudflare-mcp) and `bot/MCP.md`.

## Site bot

`bot/ROLE.md` is the prompt. `bot/HOUSE_RULES.md` is the policy that prompt points at. Both are generic.

The bot takes a change request, commits only on `preview`, waits for the Preview workflow, and reports status with the preview URL, the commit, and the workflow result. It asks the requester to reply `approve preview`. That reply opens a pull request to `main`. The bot does not merge, does not deploy production, and does not handle secret values.

Read-only Cloudflare access is the default. Write mode starts only when the requester says `enable cloudflare write mode` for the current request, and each change waits for `confirm cloudflare change`. The next request starts read-only again. Write mode still does not deploy production and does not edit Access.

Give the bot a fine-grained token or a GitHub App on this repository only:

| Permission | Access |
| --- | --- |
| Contents | Read and write, so it can push `preview` |
| Pull requests | Read and write, so it can open the pull request |
| Actions | Read, so it can see the Preview workflow |
| Metadata | Read |

No administration, no secret access, and no bypass of the ruleset. The bot is not a code owner and not an admin.

## Cloudflare MCP

Optional. The deploy pipelines do not use it.

Connect a client to `https://mcp.cloudflare.com/mcp`. A person at a keyboard uses OAuth and grants only the read-only permissions in the table above. A bot that cannot log in uses a bearer token stored in the client's secret store. A client entry without a secret looks like this:

```json
{
  "mcpServers": {
    "cloudflare-api": {
      "type": "http",
      "url": "https://mcp.cloudflare.com/mcp"
    }
  }
}
```

The server can call any endpoint the token allows. The token is the control. Use a different token from the Actions deploy token.

**Read-only, the default.** The bot may check DNS records, certificate status, and Workers or Pages deployment status. It must not change them.

**Write mode, opt-in.** A second token may edit DNS and Workers routes on one zone, and may edit the preview Worker only. The legacy account-level Workers Scripts Edit permission can publish the production Worker, so do not grant it here. Use the per-Worker Editor role scoped to the preview Worker only. Risks: a bad record or a bad preview deploy, and a stolen token that works until you revoke it. Safeguards: one zone, a fresh opt-in on every request, human confirmation of each change, a changelog committed on `preview` with no identifiers, no production deploy, and no Access edits. Revoke the token in the Cloudflare API tokens page, remove it from the client, and tell the bot `disable cloudflare write mode`.

`bot/MCP.md` is the copy the bot and a person can both keep open.

## Cloudflare setup

A person does every step in this section. The site bot does not.

Official references, if a label has moved: [custom domains](https://developers.cloudflare.com/workers/configuration/routing/custom-domains/), [Access on Workers](https://developers.cloudflare.com/workers/configuration/cloudflare-access/), [self-hosted Access](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/self-hosted-public-app/), [API tokens](https://developers.cloudflare.com/fundamentals/api/get-started/create-token/).

### Add the zone

1. In the Cloudflare dashboard, add a site for `{{SITE_DOMAIN}}`.
2. Pick the plan you want. The free plan is enough for this template.
3. Review the imported DNS records. Keep mail records you still need. Do not proxy MX records.
4. At the registrar, replace the nameservers with the pair Cloudflare shows. This repository cannot do that.
5. Wait until the zone status is Active.
6. Open **SSL/TLS**. For a Worker custom domain, Cloudflare terminates TLS. Full is appropriate. For a VPS or FTP host, install a certificate on that origin and use **Full (strict)**.
7. Turn on **Always Use HTTPS**. Add HSTS only after HTTPS works on the real hostname.

### API tokens

1. Create a token with the [deploy permissions](#minimum-cloudflare-token-permissions). Name it for the preview deploy.
2. Copy the account id from the dashboard overview. It is not a token, but it still does not belong in git.
3. Store `CLOUDFLARE_API_TOKEN` on the `preview` environment and `CLOUDFLARE_ACCOUNT_ID` as a repository secret.
4. If production will also be a Worker, create a second token and store it on the `production` environment. Editor on the existing production Worker is enough after the first create.
5. To confirm a token locally, export it as `CLOUDFLARE_API_TOKEN` for one shell, run `npx wrangler whoami`, then unset it. Do not put the token in the command line.

### Preview Worker

1. Put the preview token and account id in GitHub.
2. Merge `main` into `preview` and push, or push any commit on `preview`.
3. The Preview workflow's deploy step creates `example-site-preview`. The Worker has no public URL yet, because `workers_dev` is off and no hostname is attached. That is the intended gap.
4. In **Workers & Pages**, open the preview Worker. **Settings → Domains & Routes → Add → Custom Domain**. Enter `preview.{{SITE_DOMAIN}}`.
5. Cloudflare creates the DNS record and the certificate. A conflicting CNAME on that hostname must be removed first.

### Put the preview behind Access

Zero Trust has to be enabled once on the account. If the dashboard asks you to set it up, finish that and come back. The team name you choose is the name in the Access login host.

**Worker layer**, so no second hostname can skip the login:

1. **Workers & Pages →** the preview Worker **→ Access**.
2. **Protect this Worker behind Access**.
3. Choose **All traffic**.
4. Authentication policy: Cloudflare account members, or an email domain you control if everyone at that domain should see previews. Prefer account members when the group is small.
5. Session duration: 24 hours.
6. **Apply Access**.

**Hostname layer**, which is the application people see at the preview URL:

1. **Zero Trust → Access controls → Applications → Create new application → Self-hosted**.
2. Add a public hostname. Domain: the zone. Subdomain: `preview`. The result is `preview.{{SITE_DOMAIN}}`.
3. Identity provider: One-time PIN, unless you already use another provider. If you only allow one provider, instant authentication skips the extra Access chooser page.
4. Add a policy. Name it something like `Preview readers`. Action: **Allow**. Include rule: **Emails**, and list the specific people who may open the preview. Do not choose Everyone. Do not add Bypass.
5. Session duration: 24 hours.
6. Create the application.

A hostname rule wins for that hostname when both layers exist. The Worker rule still covers every other URL on that Worker. You should not get two login prompts for the preview hostname.

Then set `PREVIEW_HOSTNAME` to `preview.{{SITE_DOMAIN}}` and push an empty commit to `preview`, or re-run the Preview workflow. The Access probe must pass before you treat the URL as private.

Open the hostname in a private window. You should get an Access login, and the site only after that. A page that renders immediately is not protected.

### Production host

Do this only after a preview deploy has worked.

**`DEPLOY_TARGET=cloudflare`**

1. Store the production token on the `production` environment.
2. Set the variable `DEPLOY_TARGET` to `cloudflare`.
3. Merge a pull request so the production workflow runs, or run the Production workflow from the Actions tab on `main` after the variable is set.
4. **Workers & Pages →** the production Worker **→ Settings → Domains & Routes → Add → Custom Domain**. Enter `{{SITE_DOMAIN}}`.
5. Do not turn on Access for this Worker unless the production site is supposed to be private.
6. `www` is a different hostname. To send `www` to the apex, add a proxied DNS record for `www` and a redirect rule to the apex. Cloudflare's documented originless target for that proxied record is the reserved address `192.0.2.0` (A) or `100::` (AAAA). Traffic does not go there. Cloudflare answers because the record is proxied. Remove any conflicting record first.

**`DEPLOY_TARGET=vps`**

1. Install the deploy public key for the SSH user. Create the site directory, owned so that user can write it.
2. Install a TLS certificate on the VPS if the record will be proxied with Full (strict).
3. Store the VPS secrets and `VPS_PORT` on `production`. Set `DEPLOY_TARGET` to `vps`.
4. In DNS, add an A or AAAA record for `{{SITE_DOMAIN}}` pointing at the VPS. Proxied (orange cloud) if Cloudflare should sit in front. DNS-only if the VPS answers on its own.
5. Merge, then load the site over HTTPS.

**`DEPLOY_TARGET=ftp`**

1. Store the FTP secrets and set `FTP_PROTOCOL` to `ftps` unless the host cannot do TLS.
2. Set `DEPLOY_TARGET` to `ftp`.
3. Point DNS at the web host the FTP account publishes to, the same way as the VPS case.
4. Merge, then load the site over HTTPS.

Leave `DEPLOY_TARGET` empty until one of these is ready. A merge will build and then skip the deploy.

## Troubleshooting

| What you see | What it means |
| --- | --- |
| CI `build` failed on actionlint or shellcheck | A workflow or a script under `scripts/` does not match the linters. The log points at the file. |
| CI failed the forbidden-content scan | An email address, a private key, or a token-like string is in the tree. |
| Preview deploy failed and named `CLOUDFLARE_API_TOKEN` | The `preview` environment does not have the token yet. CI can still be green. |
| Preview deploy succeeded but there is no URL | Expected before you attach the custom domain. `workers_dev` is off on purpose. |
| Access probe failed with HTTP 200 | The hostname is public. Finish both Access layers. A skipped probe means `PREVIEW_HOSTNAME` is still empty. |
| `workers.dev` opens without a login | Turn Worker Access on for all traffic, and keep `workers_dev` false. |
| Ruleset API returns 403 | The plan does not include rulesets on private repositories, or the token cannot administer the repo. |
| Merge button stays disabled | `CODEOWNERS` still has the placeholder, the `build` check has not passed, or the branch is behind `main`. |
| Production job skipped | `DEPLOY_TARGET` is empty or `none`. |
| Production job failed and named `VPS_KNOWN_HOSTS` or another secret | That target is selected and that setting is missing. |
| `rsync` is refused before it connects | `VPS_PATH` is `/` or another rejected root. |
| FTPS fails certificate verification | The host certificate does not match. Fix the certificate. The template does not offer a switch to skip verification. |
| Plain FTP warning | Expected. The password is unencrypted. Move the host to `ftps`. |
| `deploy:production` fails on a laptop | Expected. The production scripts run only in GitHub Actions on `refs/heads/main`. |

## Decisions

**Workers Static Assets, not Pages.** Cloudflare's current guidance for a new site is Workers. Pages remains for projects that already use it. One Wrangler file with `preview` and `production` environments gives two stable Worker names. Production can still be a VPS or an FTP host. The preview Worker does not have to be the same product as production.

**Not Workers Previews (per-branch preview URLs).** Those URLs are a different feature, and they assume the production app is that same Worker. This template's preview is a long-lived branch and a stable hostname behind Access. Production might not be Cloudflare at all.

**No routes in `wrangler.jsonc`.** Custom domains are attached by a person. Deploys then need no DNS write, and they do not replace dashboard hostnames.

**`workers_dev` and preview URLs off.** A hostname-only Access policy does not cover `workers.dev`. The config closes that door. Worker-level Access is still required, so the door stays shut if the setting is flipped later.

**Empty `DEPLOY_TARGET` skips production.** Importing the template cannot publish an empty host. Choosing a target with missing secrets fails that job and names the gaps. Pull-request CI never deploys, so it stays green without those secrets.

**Assets-only Worker.** The sample site is static. Add a `main` script later if the site needs server logic. Keep the build output in `dist/`.

## License

MIT. See `LICENSE`.
