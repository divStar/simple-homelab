/**
 * # Artifact Keeper OIDC
 *
 * This module uses the [OIDC module](../../../common/modules/oidc/README.md) to create the necessary `client_id` and `client_secret` to set up OIDC/OAuth in Artifact Keeper with Zitadel.
 *
 * [Artifact Keeper](https://github.com/artifact-keeper/artifact-keeper) is an artifact registry with remote (pull-through cache) and
 * virtual repositories for most package formats, Docker included. Served at `https://artifacts.my.world`.
 *
 * ## Deployment order
 *
 *   1. `cd ../external-resources && tofu apply` - creates `artifact-keeper-network`, `artifact-keeper-data`, `artifact-keeper-db-data`
 *   2. In the Docker VM: `sudo mkdir -p /mnt/temp/ak-cache && sudo chown 1001:0 /mnt/temp/ak-cache` (the backend runs as `1001:0`)
 *   3. OPNsense Unbound: add `artifacts` as a Host Alias on the `docker-services.my.world` Host Override
 *   4. `tofu apply -show-sensitive` here; paste the `artifact_keeper_oidc_env_vars` output into `stack.env`
 *   5. Fill the remaining `<...>` values in `stack.env` (`POSTGRES_PASSWORD`, `JWT_SECRET`, `SSO_ENCRYPTION_KEY`,
 *      `ADMIN_PASSWORD`) - before the first boot, `SSO_ENCRYPTION_KEY` encrypts the stored OIDC secret
 *
 * `ADMIN_PASSWORD`, not `INITIAL_ADMIN_PASSWORD`: the latter flags `admin` as "must change password", which locks the whole API
 * (SSO admins included - Zitadel sign-in bounces back to `/login`) until that change is made by hand. Both only apply on the
 * first boot; to switch on a running instance, wipe `artifact-keeper-db-data` and redeploy.
 *   6. `docker compose -f ./docker-compose.yml --env-file ./stack.env up -d`
 *
 * ## Storage
 *
 *   - `/data/storage` (artifacts, i.e. the proxy cache) is a bind mount of `/mnt/temp/ak-cache` - virtiofs, host side
 *     `/mnt/storage/temp/ak-cache`. Losing it only costs re-downloads, so it stays off the Docker disk. Local (uploaded,
 *     not proxied) repositories would store there too - move them elsewhere before relying on any.
 *   - `/data` (backups, plugins) and the Postgres data stay on the `artifact-keeper-data` / `artifact-keeper-db-data` volumes.
 *
 * ## Routing
 *
 *   Two Traefik routers on one host, like upstream's Caddyfile: API, health and package-format paths (`/api/`, `/v2/`,
 *   `/pypi/`, `/general/`, ...) go to the backend (`artifact-keeper:8080`), everything else to the web UI
 *   (`artifact-keeper-web:3000`). A format prefix added upstream must be added to the backend router's rule too, or its
 *   requests get the web UI's HTML 404.
 *
 * ## Role mapping (via the `flatRoles` Zitadel Action)
 *
 *   `OIDC_GROUPS_CLAIM=roles` reads the flat `roles` claim; `artifact_keeper_admin` becomes an Artifact Keeper admin,
 *   any other signed-in user gets `OIDC_DEFAULT_ROLE` (`user`). With SSO on, the local `admin` keeps a break-glass login.
 *
 * ## Logout
 *
 *   Silent SSO (`prompt=none`) signs a visitor in automatically while their Zitadel session lives - so a plain local
 *   logout gets undone at once. RP-initiated logout (ends the Zitadel session too) fixes that, but no env var exists for
 *   it: after a fresh database, set it once as admin under Settings -> SSO -> Zitadel (RP-initiated logout on,
 *   post-logout redirect `https://artifacts.my.world/`, registered below). It is stored in the database and kept across
 *   restarts - the env sync at boot only owns the keys set via `OIDC_*`. It applies to sessions signed in after it.
 *   It also needs a web UI newer than release 1.12.2 (hence `artifact-keeper-web:main` in the compose file for now).
 *
 *   `ALLOW_LOCAL_ADMIN_LOGIN=true` keeps the username/password form on `/login` next to the Zitadel button (hidden by
 *   default while SSO is on; `/login?fallback=local` always shows it).
 *
 * ## Left out for the trial
 *
 *   OpenSearch (search index), Trivy and OpenSCAP (scanners), Dependency-Track (SBOM analysis). The backend runs without
 *   them (their URLs are optional); add them from upstream's compose file when needed.
 *
 * <!-- docs-meta: order=240 icon=artifact-keeper,postgres -->
 */

# Terraform and provider setup.
terraform {
  required_version = ">= 1.10.5"

  required_providers {
    zitadel = {
      source  = "zitadel/zitadel"
      version = ">= 2.5.0"
    }
  }
}

locals {
  base_domain = "my.world"
}

# `zitadel` provider set up.
provider "zitadel" {
  domain           = "zitadel.${local.base_domain}"
  insecure         = "false"
  port             = "443"
  jwt_profile_file = "${path.module}/../../admin_key.json"
}

# Call to the [OIDC module](../../../common/modules/oidc/README.md) to create the necessary resources in Zitadel.
# Artifact Keeper is env-var driven; no post-boot API setup is needed.
module "artifact_keeper_web_ui_oidc" {
  source = "../../../common/modules/oidc"

  org_name         = "Sanctum"
  project_name     = "Artifact Keeper"
  application_name = "Artifact Keeper Web UI"
  app_type         = "OIDC_APP_TYPE_WEB"

  # POST method: Artifact Keeper sends client_secret in the token request body.
  auth_method_type = "OIDC_AUTH_METHOD_TYPE_POST"

  redirect_uris             = ["https://artifacts.${local.base_domain}/api/v1/auth/sso/oidc/callback"]
  response_types            = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types               = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE"]
  post_logout_redirect_uris = ["https://artifacts.${local.base_domain}/"]

  access_token_type           = "OIDC_TOKEN_TYPE_BEARER"
  access_token_role_assertion = true
  id_token_role_assertion     = true
  id_token_userinfo_assertion = true

  # Read via OIDC_GROUPS_CLAIM=roles (the flat `roles` claim of the existing `flatRoles` Zitadel Action);
  # OIDC_ADMIN_GROUP=artifact_keeper_admin grants admin, everyone else gets OIDC_DEFAULT_ROLE.
  project_roles = {
    "artifact_keeper_admin" = {
      display_name = "Artifact Keeper admin"
      group        = "artifact-keeper"
    }
    "artifact_keeper_user" = {
      display_name = "Artifact Keeper user"
      group        = "artifact-keeper"
    }
  }

  user_grants = {
    "igor" = {
      user_name = "igor.voronin@${local.base_domain}"
      role_keys = ["artifact_keeper_admin"]
    }
  }
}

# Snippet for the `stack.env` used by Artifact Keeper's `docker-compose.yml`.
output "artifact_keeper_oidc_env_vars" {
  description = "Copy and paste these into the `stack.env` file"
  value       = <<-EOT
    OIDC_NAME=Zitadel
    OIDC_ISSUER=https://zitadel.${local.base_domain}
    OIDC_CLIENT_ID=${module.artifact_keeper_web_ui_oidc.client_id}
    OIDC_CLIENT_SECRET=${module.artifact_keeper_web_ui_oidc.client_secret}
    OIDC_REDIRECT_URI=https://artifacts.${local.base_domain}/api/v1/auth/sso/oidc/callback
    OIDC_SCOPES=openid profile email
    OIDC_GROUPS_CLAIM=roles
    OIDC_ADMIN_GROUP=artifact_keeper_admin
  EOT
  sensitive   = true
}

# `client_id` for further use.
output "client_id" {
  description = "Artifact Keeper Client ID"
  value       = module.artifact_keeper_web_ui_oidc.client_id
  sensitive   = true
}

# `client_secret` for further use.
output "client_secret" {
  description = "Artifact Keeper Client Secret"
  value       = module.artifact_keeper_web_ui_oidc.client_secret
  sensitive   = true
}
