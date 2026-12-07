# Security

## Reporting an issue

Open a GitHub issue and use the bug report template. Say what happened, what you expected, and which branch or workflow was involved.

Do not include secret values, tokens, private keys, or account identifiers in the issue, in a pull request, or in a chat with the site bot. If a secret was exposed, revoke it in GitHub or Cloudflare first, then say that a secret was exposed without repeating the value.

If the repository has private security advisories enabled, use that for a vulnerability report instead of a public issue. This template does not turn that feature on.

## Secrets

Secrets and deploy credentials live in GitHub Actions (repository or environment secrets and variables) and in Cloudflare. `.env.example` lists names only. Do not commit `.env`, `.dev.vars`, private keys, or filled-in tokens.

A leaked credential is replaced at the system that issued it. Deleting it from a commit is not enough if it has already been copied. The site bot does not read, store, or repeat secret values. It may name a missing secret.

Production deploy scripts do not accept a local override. They run only when GitHub Actions sets `GITHUB_ACTIONS` to `true` and `GITHUB_REF` to `refs/heads/main`.

## Bot boundaries

The bot's GitHub access, when you create it, is limited to this repository:

- Contents: read and write, so it can push `preview`
- Pull requests: read and write, so it can open a pull request
- Actions: read, so it can see the Preview workflow
- Metadata: read

It is not an administrator, it is not a code owner, and it has no access to Actions secrets. It commits only to `preview`. It does not push to `main`, force-push, or merge.

It does not deploy production and does not run the production workflow. Cloudflare access is read-only unless a person enables write mode for the current request and confirms each change. Write mode still does not deploy production and does not edit Access, tokens, members, or billing.

The legacy account-level Workers Scripts Edit permission can publish the production Worker. Do not grant it to the bot. Use the per-Worker Editor role scoped to the preview Worker only. The production GitHub Actions token is a separate secret.

The standing rules are `bot/ROLE.md`, `bot/HOUSE_RULES.md`, and `bot/MCP.md`.
