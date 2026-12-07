# Cloudflare MCP

This is the optional Cloudflare connection for the site bot. The website pipeline does not need it. Preview and production deploys already run in GitHub Actions.

Read-only is the default. Write mode is a separate token and a separate opt-in.

The bot's behavior is defined in `bot/HOUSE_RULES.md`. This file is how a person connects the server and which token scopes to grant. The bot does not choose scopes and does not handle the token value.

## Connect

Cloudflare's API server is remote and speaks streamable HTTP.

- Server URL: `https://mcp.cloudflare.com/mcp`
- Human at a keyboard: connect with OAuth and grant only the read permissions below. OAuth is the preferred interactive setup.
- A bot that cannot complete a browser login: create an API token and give it to the MCP client as a bearer token. Store that token in the client's secret store. Do not commit it, and do not paste it into chat.

A typical client entry, without a token in the file:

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

If the client asks for a bearer token, set the `Authorization` header to the API token in the client's own secret field. The header value never goes in the repository.

Official reference: `https://developers.cloudflare.com/agents/model-context-protocol/cloudflare/servers-for-cloudflare/`

The server can call any endpoint the token allows. Bot manners are not the control. The token scopes are the control. Use a dedicated token for this connection. Do not reuse the GitHub Actions deploy token.

Do not enable client IP address filtering on this token. The MCP server does not support those tokens today.

Account tokens need permission to see the account, or the server cannot tell which account it is in. Limit the token to one account and one zone.

## Read-only token

Create this token for the default mode.

| Permission group | Access | Why |
| --- | --- | --- |
| Account / Account Settings | Read | Lets the server see the account. |
| Account / Workers Scripts | Read | Deployment status for the preview and production Workers. |
| Account / Cloudflare Pages | Read | Status only, for a site that still has a Pages project. |
| Zone / Zone | Read | Confirms the zone exists. |
| Zone / DNS | Read | Lists records. |
| Zone / SSL and Certificates | Read | Certificate status for the hostnames. |

Zone resource: include the one zone for `{{SITE_DOMAIN}}`. Account resource: include the one account. No edit permission of any kind.

### Bot rules in read-only mode

- May use documentation search and account identity lookup.
- May run read requests: DNS records, certificate status, Workers deployment status, Pages deployment status.
- Must not create, update, delete, deploy, or purge.
- Must not change Access, tokens, members, or billing.
- If a tool result includes a secret or a token, the bot does not copy it into chat or git.

## Write token

Create a second token only if you want write mode. Do not add edit permissions to the read-only token. When write mode is off, the client should be using the read-only token. Swap tokens on purpose. Swap back when you are done.

| Permission group | Access | Why |
| --- | --- | --- |
| Everything in the read-only table | Read | So the bot can show before and after. |
| Preview Worker | Editor, that Worker only | Preview changes, if you allow the bot to publish them. |
| Zone / DNS | Edit | Record edits in this zone. |
| Zone / Workers Routes | Edit | Route edits, if you allow them. |

The legacy account-level **Workers Scripts Edit** permission can publish the production Worker. It is not a preview-only scope. Do not grant it on this token. Use the per-Worker Editor role scoped to the preview Worker only.

Still one account and one zone. Do not grant zone delete, member edit, API token edit, billing, firewall, Zero Trust, Access, R2, D1, or KV.

### Risks

A write token can publish a bad Worker script, point a hostname at the wrong place, or take the preview offline. A stolen token is usable until you revoke it. The blast radius is one zone only if you scoped the token that way.

### Safeguards

- Separate token from the read-only token and from the Actions deploy token.
- Scoped to one account and one zone.
- The bot starts every request in read-only mode.
- The requester enables write mode for that request with `enable cloudflare write mode`.
- Every mutating call waits for `confirm cloudflare change` after the bot states the hostname and the before and after.
- Production deploys stay on GitHub Actions. The bot does not deploy the production Worker and does not deploy Pages production, even in write mode.
- The bot does not edit Access.
- Each change is committed to `bot/CLOUDFLARE_CHANGELOG.md` on `preview`, without identifiers or secret values.
- Write mode dies at the end of the request.

### Revoke

1. In the Cloudflare dashboard, open the API tokens page and revoke the write token.
2. Remove the token from the MCP client's secret store.
3. Tell the bot `disable cloudflare write mode`.
4. Point the client back at the read-only token, or disconnect the server.

Revoking the token is what actually stops a leaked credential. Telling the bot to stop is not enough if the token is still installed.
