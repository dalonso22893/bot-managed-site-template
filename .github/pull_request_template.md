## Summary

<!-- What changed, in plain language. -->

## Preview

- URL:
- Cloudflare Access prompted for sign-in before the site was shown.
- Preview workflow: <!-- link the successful run, or say it has not been configured yet -->

## Checks

- [ ] `build` passed
- [ ] No secrets, tokens, or account identifiers in the diff
- [ ] `config/site.json` still has `preview.protected` set to `true`, or this pull request is the intentional change that documents a public preview

## Production

Merging deploys only when `DEPLOY_TARGET` is `vps`, `cloudflare`, or `ftp`.

- [ ] The production target is the one we expect
