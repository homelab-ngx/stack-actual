# stack-actual

[Actual Budget](https://actualbudget.org), a personal finance app for
envelope budgeting, as a stack for
[homelab-ngx](https://github.com/homelab-ngx/homelab-ngx). This is Actual's
sync server, which also serves the web app. It is built from nixpkgs and
keeps its data in SQLite files.

## Getting started

1. Add the stack: `homelab stacks add github:homelab-ngx/stack-actual`, or
   Add stack on the dashboard's Stacks page.
2. To sign in through your OIDC provider, set its three variables now
   (see below). Otherwise Actual uses a server password.
3. Approve the grants and start the stack.
4. Open `https://budget.<your domain>`. Without OIDC, set the server
   password there. Then make a budget or import one.

Actual needs HTTPS in the browser. The stack's route gives it that through
the host's Caddy, so open it at that address and not at the stack's own.

## Sign in through your OIDC provider

Any provider that serves `/.well-known/openid-configuration` works.

1. In your provider, add a client with a client secret and the redirect URL
   `https://budget.<your domain>/openid/callback`.
2. Actual asks for the scopes `openid email profile`. It names each user
   by the `preferred_username` claim, or `email` when that is missing.
3. Set `OIDC_ISSUER_URL` to the `issuer` its discovery document names
   (such as `https://auth.example.com`),
   `OIDC_CLIENT_ID` and `OIDC_CLIENT_SECRET` on the stack's page, or with
   `homelab stacks var set actual <NAME> --value-stdin` (`--secret` for the
   secret).
4. Restart `actual.service` on the stack's page, or
   `homelab services restart actual-actual`. At each start Actual reads the
   three values and saves them. All three must be set, or Actual starts
   with the settings it had.

The first account to sign in becomes the server's owner, and with a
server password set, that sign-in asks for it once. Actual lets in no
other account until the owner adds its user name under User Directory in
the menu.

Actual can also take these settings in its own pages, under Settings,
Security, Authentication method. Values set there are kept in
`account.sqlite` until the variables are set and the service restarts.

A provider served by the same host, or on the internet, needs no grant.
One elsewhere on your network needs an egress grant:
`homelab stacks egress add actual <address> 443/tcp`.

## Backup and restore

Each SQLite file is backed up as a copy, under `/var/backup/actual/current`,
made with SQLite's backup command while Actual runs: `account.sqlite` (users,
sessions and sign-in settings) and a `group-*.sqlite` per budget (its sync
changes). The live databases are left out, since a file copy of one can
catch a write halfway. The budgets themselves, the `file-*.blob` files in
`user-files`, are copied as they are.

To restore, or to move an existing install in:

1. Stop `actual.service` on the stack's page, or
   `homelab services stop actual-actual`.
2. Restore both folders from your backup. Then copy `server-files` and
   `user-files` from `/var/backup/actual/current` over the ones in
   `/var/lib/private/actual`, keeping the owner of that folder. From an
   existing install, copy its `server-files` and `user-files` there instead.
3. Start the service.

<!-- manifest:start -->
<!-- Made from homelab-stack.json. Change the manifest, not these lines. -->

Actual Budget sync server and web app for envelope budgeting.

## Services

- [Actual Budget](https://actualbudget.org) (`actual.service`): Local-first personal finance app.

## Grants

You approve each of these before the stack starts.

- Route: `budget.<your domain>` to port 5006 in the stack.

## Variables

| Name | Kind | Required | Default | Description |
| --- | --- | --- | --- | --- |
| `OIDC_ISSUER_URL` | env | no |  | Your OIDC provider's issuer URL, such as https://auth.example.com. Set it with the two below to sign in through the provider. |
| `OIDC_CLIENT_ID` | env | no |  | The client ID the provider gave Actual. |
| `OIDC_CLIENT_SECRET` | secret | no |  | The client secret the provider gave Actual. |

## Backup

The stack recommends these folders. None is backed up until you add it to a backup.

- Database copies: `/var/backup/actual` in the stack.
- Actual data: `/var/lib/private/actual` in the stack.
  - Without `**/*.sqlite*`. The live databases. The database copies cover them.

A backup run starts `actual-dump.service` in the stack and waits for it before it copies.

## Health

An update is kept when all of this holds, and rolled back when it does not.

- `actual.service` is active.
- Port 5006 answers at `/health`.

Manifest version 1.1, built with nixpkgs `nixos-unstable`. Runs on [homelab-ngx](https://github.com/homelab-ngx/homelab-ngx).

<!-- manifest:end -->

## License

MIT, see [LICENSE](LICENSE).
