# Artifact Keeper OIDC

This module uses the [OIDC module](../../../common/modules/oidc/README.md) to create the necessary `client_id` and `client_secret` to set up OIDC/OAuth in Artifact Keeper with Zitadel.

[Artifact Keeper](https://github.com/artifact-keeper/artifact-keeper) is an artifact registry with remote (pull-through cache) and
virtual repositories for most package formats, Docker included. Served at `https://artifacts.my.world`.

## Deployment order

  1. `cd ../external-resources && tofu apply` - creates `artifact-keeper-network`, `artifact-keeper-data`, `artifact-keeper-db-data`
  2. In the Docker VM: `sudo mkdir -p /mnt/temp/ak-cache && sudo chown 1001:0 /mnt/temp/ak-cache` (the backend runs as `1001:0`)
  3. OPNsense Unbound: add `artifacts` as a Host Alias on the `docker-services.my.world` Host Override
  4. `tofu apply -show-sensitive` here; paste the `artifact_keeper_oidc_env_vars` output into `stack.env`
  5. Fill the remaining `<...>` values in `stack.env` (`POSTGRES_PASSWORD`, `JWT_SECRET`, `SSO_ENCRYPTION_KEY`,
     `ADMIN_PASSWORD`) - before the first boot, `SSO_ENCRYPTION_KEY` encrypts the stored OIDC secret

`ADMIN_PASSWORD`, not `INITIAL_ADMIN_PASSWORD`: the latter flags `admin` as "must change password", which locks the whole API
(SSO admins included - Zitadel sign-in bounces back to `/login`) until that change is made by hand. Both only apply on the
first boot; to switch on a running instance, wipe `artifact-keeper-db-data` and redeploy.
  6. `docker compose -f ./docker-compose.yml --env-file ./stack.env up -d`

## Storage

  - `/data/storage` (artifacts, i.e. the proxy cache) is a bind mount of `/mnt/temp/ak-cache` - virtiofs, host side
    `/mnt/storage/temp/ak-cache`. Losing it only costs re-downloads, so it stays off the Docker disk. Local (uploaded,
    not proxied) repositories would store there too - move them elsewhere before relying on any.
  - `/data` (backups, plugins) and the Postgres data stay on the `artifact-keeper-data` / `artifact-keeper-db-data` volumes.

## Routing

  Two Traefik routers on one host, like upstream's Caddyfile: API, health and package-format paths (`/api/`, `/v2/`,
  `/pypi/`, `/general/`, ...) go to the backend (`artifact-keeper:8080`), everything else to the web UI
  (`artifact-keeper-web:3000`). A format prefix added upstream must be added to the backend router's rule too, or its
  requests get the web UI's HTML 404.

## Role mapping (via the `flatRoles` Zitadel Action)

  `OIDC_GROUPS_CLAIM=roles` reads the flat `roles` claim; `artifact_keeper_admin` becomes an Artifact Keeper admin,
  any other signed-in user gets `OIDC_DEFAULT_ROLE` (`user`). With SSO on, the local `admin` keeps a break-glass login.

## Logout

  Silent SSO (`prompt=none`) signs a visitor in automatically while their Zitadel session lives - so a plain local
  logout gets undone at once. RP-initiated logout (ends the Zitadel session too) fixes that, but no env var exists for
  it: after a fresh database, set it once as admin under Settings -> SSO -> Zitadel (RP-initiated logout on,
  post-logout redirect `https://artifacts.my.world/`, registered below). It is stored in the database and kept across
  restarts - the env sync at boot only owns the keys set via `OIDC_*`. It applies to sessions signed in after it.
  It also needs a web UI newer than release 1.12.2 (hence `artifact-keeper-web:main` in the compose file for now).

  `ALLOW_LOCAL_ADMIN_LOGIN=true` keeps the username/password form on `/login` next to the Zitadel button (hidden by
  default while SSO is on; `/login?fallback=local` always shows it).

## Left out for the trial

  OpenSearch (search index), Trivy and OpenSCAP (scanners), Dependency-Track (SBOM analysis). The backend runs without
  them (their URLs are optional); add them from upstream's compose file when needed.

<!-- docs-meta: order=240 icon=artifact-keeper,postgres -->

## Contents

<blockquote><!-- contents:start -->

- [Providers](#providers)
- [Modules](#modules) _(nested and adjacent)_
  - [artifact_keeper_web_ui_oidc](#artifact_keeper_web_ui_oidc)
- [Variables](#variables)
- [Outputs](#outputs)
  - [artifact_keeper_oidc_env_vars](#artifact_keeper_oidc_env_vars)
  - [client_id](#client_id)
  - [client_secret](#client_secret)
</blockquote><!-- contents:end -->

## Providers
![OpenTofu](https://img.shields.io/badge/OpenTofu->=1.10.5-d3287d?logo=opentofu)
![zitadel](https://img.shields.io/badge/zitadel->=2.5.0-ee4398?logo=zitadel)

## Modules
  
<blockquote><!-- module:"artifact_keeper_web_ui_oidc":start -->

### `artifact_keeper_web_ui_oidc`

Call to the [OIDC module](../../../common/modules/oidc/README.md) to create the necessary resources in Zitadel. Artifact Keeper is env-var driven; no post-boot API setup is needed.
  <table>
    <tr>
      <td>Module location</td>
      <td><code>../../../common/modules/oidc</code></td>
    </tr>
    <tr>
      <td>In file</td>
      <td><a href="./main.tf#L88"><code>main.tf#L88</code></a></td>
    </tr>
    <tr>
      <td colspan="2"><a href="../../../common/modules/oidc/README.md">README.md</a> <em>(experimental)</em></td>
    </tr>
  </table>
</blockquote><!-- module:"artifact_keeper_web_ui_oidc":end -->

## Outputs
  
<blockquote><!-- output:"artifact_keeper_oidc_env_vars":start -->

#### `artifact_keeper_oidc_env_vars`

Copy and paste these into the `stack.env` file

In file: <a href="./main.tf#L131"><code>main.tf#L131</code></a>
</blockquote><!-- output:"artifact_keeper_oidc_env_vars":end -->
<blockquote><!-- output:"client_id":start -->

#### `client_id`

Artifact Keeper Client ID

In file: <a href="./main.tf#L147"><code>main.tf#L147</code></a>
</blockquote><!-- output:"client_id":end -->
<blockquote><!-- output:"client_secret":start -->

#### `client_secret`

Artifact Keeper Client Secret

In file: <a href="./main.tf#L154"><code>main.tf#L154</code></a>
</blockquote><!-- output:"client_secret":end -->