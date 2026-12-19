# simple-homelab

Terraform/OpenTofu-managed infrastructure for the user's Proxmox homelab.

> [!NOTE]
> Version numbers are not tracked in this README. For docker-apps services, check the running
> container directly (Watchtower updates them without committing changes here). For everything
> else, check the pinned version in that module's `main.tf`/`project.auto.tfvars`.

## Modules

<!-- generated:modules-list:start -->
|  |
|---|
| <img src="images/icons/proxmox.svg" width="64" height="64" align="right" alt="Host Setup">**[Host Setup](modules/host/README.md)**<br>This module and its sub-modules setup the Proxmox host. |
| <img src="images/icons/opnsense.svg" width="64" height="64" align="right" alt="OPNsense VM">**[OPNsense VM](modules/opnsense/README.md)**<br>Creates the OPNsense router/firewall VM. WAN attaches untagged to `var.wan_bridge` (gets its address from upstream, e.g. via DHCP during the test phase). LAN attaches untagged/trunk to `var.lan_bridge` - OPNsense itself defines VLAN sub-interfaces on top of that one interface. |
| <img src="images/icons/samba.svg" width="64" height="64" align="right" alt="Samba Setup">**[Samba Setup](modules/samba/README.md)**<br>This module sets up Samba server in an Alpine LXC container using the provided information. |
| <img src="images/icons/step-ca.svg" width="64" height="64" align="right" alt="Step-CA Setup">**[Step-CA Setup](modules/step-ca/README.md)**<br>This module sets up Step-CA in an Alpine LXC container using the provided information. |
| <img src="images/icons/pbs.svg" width="64" height="64" align="right" alt="PBS LXC Setup">**[PBS LXC Setup](modules/pbs-lxc/README.md)**<br>This module sets up Proxmox Backup Server in a Debian LXC container, using /mnt/backup/pbs (bind-mounted from the host) as the datastore location. Replaces modules/pbs-vm as the deployed PBS instance -- that module is kept in the repo as a fallback option, but no longer applied. |
| <img src="images/icons/flatcar.svg" width="64" height="64" align="right" alt="Docker VM Setup">**[Docker VM Setup](modules/docker-vm/README.md)**<br>This module sets up a [Flatcar Linux VM](https://www.flatcar.org/) with Docker. |
| <img src="images/icons/pbs.svg" width="64" height="64" align="right" alt="Backup Jobs">**[Backup Jobs](modules/backup-jobs/README.md)**<br>Registers Proxmox Backup Server as a PVE storage target, creates one dedicated backup job per guest (VM/LXC primary disks), and one host-level folder backup per entry in var.folders (real data the guest-level jobs never touch - bind-mounted LXC state, the family file shares, PVE's own recovery-relevant config). |
<!-- generated:modules-list:end -->

### Hardware

Not Terraform-managed - present on the network, documented here for reference only.

|  |
|---|
| <img src="images/icons/luci.svg" width="64" height="64" align="right" alt="Flint 2"> <img src="images/icons/flint2.svg" width="64" height="64" align="right" alt="Flint 2">**Flint 2 (GL.iNet / LuCI)**<br>A Flint 2 (GL-MT6000) is installed in the network and offers a GLi.net default UI as well as LuCI. The latter can be accessed and customized to meet all the needs (e.g. SNMP, LLDP, VLANs and much more). |
| **Horaco LAN switch** |

### Docker Apps

> [!NOTE]
> Deploying a docker-apps service is two steps: `tofu apply` in the module's own directory, then `docker compose -f docker-compose.yml --env-file stack.env up -d` on the Docker VM.

<!-- generated:docker-apps-list:start -->
|  |
|---|
| <img src="images/icons/docker.svg" width="64" height="64" align="right" alt="External (Docker) resources">**[External (Docker) resources](modules/docker-apps/modules/external-resources/README.md)**<br>This module creates resources, that are not supposed to be part of a `docker-compose.yml`. |
| <img src="images/icons/traefik.svg" width="64" height="64" align="right" alt="Traefik dashboard OIDC">**[Traefik dashboard OIDC](modules/docker-apps/modules/traefik/README.md)**<br>This module uses the [OIDC module](../../../common/modules/oidc/README.md) to create the necessary `client_id` to set up OIDC/OAuth for Traefik (dashboard) with Zitadel. |
| <img src="images/icons/zitadel.svg" width="64" height="64" align="right" alt="Zitadel"> <img src="images/icons/postgres.svg" width="64" height="64" align="right" alt="Zitadel">**[Zitadel](modules/docker-apps/modules/zitadel/README.md)**<br>Identity and access management (SSO/OIDC) used by every other docker-apps service |
| <img src="images/icons/portainer.svg" width="64" height="64" align="right" alt="Portainer OIDC">**[Portainer OIDC](modules/docker-apps/modules/portainer/README.md)**<br>This module uses the [OIDC module](../../../common/modules/oidc/README.md) to create the necessary `client_id` and `client_secret` to set up OIDC/OAuth in Portainer with Zitadel. |
| <img src="images/icons/gitea.svg" width="64" height="64" align="right" alt="Gitea OIDC"> <img src="images/icons/postgres.svg" width="64" height="64" align="right" alt="Gitea OIDC">**[Gitea OIDC](modules/docker-apps/modules/gitea/README.md)**<br>Creates the necessary Zitadel resources (project, OIDC app, roles, user grants) for Gitea to authenticate via Zitadel SSO. |
| <img src="images/icons/grafana-alloy.svg" width="64" height="64" align="right" alt="Grafana Alloy and Prometheus OIDC"> <img src="images/icons/prometheus.svg" width="64" height="64" align="right" alt="Grafana Alloy and Prometheus OIDC"> <img src="images/icons/loki.svg" width="64" height="64" align="right" alt="Grafana Alloy and Prometheus OIDC">**[Grafana Alloy and Prometheus OIDC](modules/docker-apps/modules/monitoring/README.md)**<br>This module uses the [OIDC module](../../../common/modules/oidc/README.md) to create the necessary `client_id` to set up OIDC/OAuth for Grafana Alloy and Prometheus with Zitadel. |
| <img src="images/icons/grafana.svg" width="64" height="64" align="right" alt="Grafana OIDC">**[Grafana OIDC](modules/docker-apps/modules/grafana/README.md)**<br>This module uses the [OIDC module](../../../common/modules/oidc/README.md) to create the necessary `client_id` to set up OIDC/OAuth in Grafana with Zitadel. |
| <img src="images/icons/outline.svg" width="64" height="64" align="right" alt="Outline OIDC"> <img src="images/icons/postgres.svg" width="64" height="64" align="right" alt="Outline OIDC"> <img src="images/icons/redis.svg" width="64" height="64" align="right" alt="Outline OIDC">**[Outline OIDC](modules/docker-apps/modules/outline/README.md)**<br>This module uses the [OIDC module](../../../common/modules/oidc/README.md) to create the necessary `client_id` and `client_secret` to set up OIDC/OAuth in Outline with Zitadel. |
| <img src="images/icons/jellyfin.svg" width="64" height="64" align="right" alt="Jellyfin Web UI OIDC">**[Jellyfin Web UI OIDC](modules/docker-apps/modules/jellyfin/README.md)**<br>This module uses the [OIDC module](../../../common/modules/oidc/README.md) to create the necessary `client_id` to set up OIDC/OAuth for Jellyfin (dashboard) with Zitadel. |
| <img src="images/icons/grist.svg" width="64" height="64" align="right" alt="Grist OIDC"> <img src="images/icons/postgres.svg" width="64" height="64" align="right" alt="Grist OIDC"> <img src="images/icons/redis.svg" width="64" height="64" align="right" alt="Grist OIDC">**[Grist OIDC](modules/docker-apps/modules/grist/README.md)**<br>This module uses the [OIDC module](../../../common/modules/oidc/README.md) to create the necessary `client_id` and `client_secret` to set up OIDC/OAuth in Grist with Zitadel. |
| <img src="images/icons/watchtower.svg" width="64" height="64" align="right" alt="Watchtower">**[Watchtower](modules/docker-apps/modules/watchtower/README.md)**<br>Automatically restarts containers when a newer image is pushed |
| <img src="images/icons/mosquitto.svg" width="64" height="64" align="right" alt="MQTT">**[MQTT](modules/docker-apps/modules/mqtt/README.md)**<br>Mosquitto broker for Tasmota smart plugs, exported to Prometheus via mqtt-exporter |
| <img src="images/icons/scanopy.svg" width="64" height="64" align="right" alt="Scanopy"> <img src="images/icons/postgres.svg" width="64" height="64" align="right" alt="Scanopy">**[Scanopy](modules/docker-apps/modules/scanopy/README.md)**<br>Automated network topology mapping (L2/L3/workloads) - experimental, unfamiliar tool, evaluate before trusting |
| <img src="images/icons/homarr.svg" width="64" height="64" align="right" alt="Homarr">**[Homarr](modules/docker-apps/modules/homarr/README.md)**<br>Unified dashboard - container/hardware overview, service bookmarks, per-group boards via SSO |
| <img src="images/icons/artifact-keeper.svg" width="64" height="64" align="right" alt="Artifact Keeper"> <img src="images/icons/postgres.svg" width="64" height="64" align="right" alt="Artifact Keeper">**[Artifact Keeper](modules/docker-apps/modules/artifact-keeper/README.md)**<br>Artifact registry and pull-through cache (GitHub files, PyPI, Docker Hub, ...) for faster, offline-tolerant builds |
<!-- generated:docker-apps-list:end -->

### Other modules

<!-- generated:appendix-list:start -->
|  |
|---|
| **[common](modules/common/README.md)** |
| **[Pi-hole Setup](modules/pihole/README.md)**<br>Not currently in use - superseded by OPNsense's Unbound DNS (blocklists, host overrides, reporting). Kept in the repo as a fallback option, not applied. |
| **[Scanopy Daemon (standalone LXC)](modules/scanopy-daemon/README.md)**<br>Runs a standalone `scanopy-daemon` in a Debian LXC container, dual-homed onto every VLAN (`vmbr1.5/10/20/30/40`) so it has genuine ARP-level presence on each subnet - unlike SNMP-relayed discovery (via OPNsense's ARP/routing tables), this catches hosts with no open ports and gets real MACs directly. |
<!-- generated:appendix-list:end -->
