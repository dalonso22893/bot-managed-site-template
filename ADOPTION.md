# Adopt this setup for an existing site

Use this checklist when a site already has a repository, a build, and a host. The goal is to keep the current site serving until a reviewed `main` deploy has replaced it, and to be able to put the old host back.

Placeholders: the live domain is `{{SITE_DOMAIN}}`, the preview hostname is `preview.{{SITE_DOMAIN}}`. Do not commit the real domain until you mean the repository to show it, and do not commit secrets at all.

## Pick a home for the files

- **New repository from this template.** Copy the existing site's source into it. The old repository stays as the rollback copy until you archive it.
- **Existing repository.** Copy in `.github/`, `bot/`, `scripts/`, `wrangler.jsonc`, `config/site.json`, `package.json`, and the lockfile. Keep the existing source layout. Set `BUILD_COMMAND` so the current generator writes `dist/`.

Do either copy on a branch, and review it like any other change. Do not point production DNS at a new host in the same step as the copy.

## Checklist

1. Write down the current build command, the directory it writes, and the current host (VPS path, FTP directory, or Cloudflare project). You will need those for the rollback.
2. Lower the DNS TTL on the records you might change, at least a day before the cutover, so a rollback is not stuck on a long cache.
3. Put this template's workflows on `main` of the chosen repository, with `DEPLOY_TARGET` still empty. Merges build and do not publish.
4. Make the current site's build write `dist/index.html`. Set `BUILD_COMMAND` if it is not `npm run build`. Confirm the CI `build` check passes on a pull request.
5. Replace the `CODEOWNERS` placeholder with the reviewer's GitHub username. Leave the site bot off that file.
6. Create the `preview` branch from `main` if it does not exist, and push it.
7. Add the zone, the preview Worker, and both Access layers in [the README](README.md#cloudflare-setup). The preview stays private.
8. Create the Cloudflare tokens and the GitHub environments with `I_UNDERSTAND=1 bash scripts/github-setup.sh`. Confirm the required check name is `build` before you rely on the ruleset.
9. Store preview secrets. Push a small, reversible content change to `preview`. Confirm the preview URL asks for Access and then shows the change.
10. Give the bot `bot/ROLE.md`. Ask it for a trivial preview change and confirm it does not touch `main`.
11. Choose `DEPLOY_TARGET` only when the production host is ready. Store that target's secrets on the `production` environment.
12. Open the real cutover as a pull request. Review the preview. Merge. Confirm the production workflow deployed the new host.
13. Move DNS to the new host if it is not already there. For a Cloudflare production target, attach the custom domain and remove the old origin record. For a VPS or FTP target, point the record at that host.
14. Watch a full request: change, preview, approval, merge, production. Then raise TTL again if you had lowered it.
15. Keep the old host and the old repository available until that cycle has worked. Then retire them.

## Rollback

- **Bad deploy, same host.** Revert the merge on `main` with a new pull request. The production workflow deploys the reverted tree. For a Worker, a person can also run `npx wrangler rollback --env production` from a trusted machine. The bot does not run that.
- **Bad DNS cutover.** Put the records back to the old origin. A low TTL makes this take effect quickly. The old host must still be running, which is why it stays up through the first good cycle.
- **Preview is wrong.** More commits on `preview` update the same pull request. Closing the pull request without merging leaves production where it was.
- **Ruleset or Access mis-set.** Delete or disable the ruleset in GitHub settings, or disable the Worker Access rule in the dashboard. Do not publish the preview Worker on `workers.dev` to "get around" Access.
- **Secret pasted into chat or git.** Revoke the token in Cloudflare or remove the key from the server, store a new one in GitHub, and purge the value from git history before the repository is public. The bot must not repeat the value.

## What not to migrate in the same change

- Do not turn off the old host first.
- Do not set `DEPLOY_TARGET` until a successful preview exists.
- Do not put production behind Access unless the existing site was already private.
- Do not copy the old repository's `.env` or hosting passwords into this one. Recreate them as Actions secrets.
