/**
 * # Docker VM Setup
 *
 * This module sets up a [Flatcar Linux VM](https://www.flatcar.org/) with Docker.
 *
 * Docker is exposed via TLS on port 2376 through [ghostunnel](https://github.com/ghostunnel/ghostunnel), which proxies to the local
 * Docker socket - certificate renewals reload ghostunnel instead of restarting Docker. Look at the [`./files` folder](./files) for more
 * configuration details.
 *
 * <!-- docs-meta: order=60 icon=flatcar -->
 */
locals {
  ssh_public_key     = trimspace(file(pathexpand("~/.ssh/id_rsa.pub")))
  config_directory   = "${path.module}/files"
  config_file_suffix = ".config.yaml.tftpl"

  # Matched by MAC in the Butane network config, not by in-guest interface name (eth0/eth1/eth2) -
  # that naming is discovery-order-based and reshuffles whenever a NIC is added/removed (confirmed
  # live: removing the old vmbr0 NIC renumbered these two down from eth1/eth2 to eth0/eth1).
  management_mac = "EA:31:0E:A5:D8:53"
  services_mac   = "EA:31:0E:A5:D8:54"
}

# Butane config for Flatcar
data "ct_config" "flatcar" {
  content      = file("${path.module}/files/config.yaml")
  strict       = true
  pretty_print = true

  snippets = [
    file("${local.config_directory}/general-fixes${local.config_file_suffix}"),
    file("${local.config_directory}/fstrim${local.config_file_suffix}"),
    file("${local.config_directory}/locale${local.config_file_suffix}"),
    templatefile("${local.config_directory}/network${local.config_file_suffix}", {
      vm_hostname              = var.vm_hostname
      vm_management_mac        = local.management_mac
      vm_management_ip         = var.vm_management_ip
      vm_management_gateway_ip = var.vm_management_gateway_ip
      vm_services_mac          = local.services_mac
      vm_services_ip           = var.vm_services_ip
      vm_services_gateway_ip   = var.vm_services_gateway_ip
      vm_dns_ip                = var.vm_dns_ip
    }),
    templatefile("${local.config_directory}/ssh-key${local.config_file_suffix}", {
      ssh_public_key = local.ssh_public_key
    }),
    templatefile("${local.config_directory}/disks${local.config_file_suffix}", {
      disks = var.disks
    }),
    templatefile("${local.config_directory}/virtiofs-resources${local.config_file_suffix}", {
      virtiofs_resources = var.viritofs_resources
    }),
    file("${local.config_directory}/aliases${local.config_file_suffix}"),
    templatefile("${local.config_directory}/step-ca${local.config_file_suffix}", {
      step_ca_client_version       = var.step_ca_client_version
      step_ca_domain               = var.step_ca_domain
      step_ca_provisioner_password = var.step_ca_provisioner_password
    }),
    templatefile("${local.config_directory}/docker-cert${local.config_file_suffix}", {
      step_ca_provisioner = var.step_ca_provisioner
      vm_hostname         = var.vm_hostname
      vm_domain           = var.vm_domain
      vm_management_ip    = var.vm_management_ip
    }),
    templatefile("${local.config_directory}/ghostunnel${local.config_file_suffix}", {
      ghostunnel_version = var.ghostunnel_version
      ghostunnel_sha256  = var.ghostunnel_sha256
    }),
    templatefile("${local.config_directory}/docker-service${local.config_file_suffix}", {
      docker_daemon_configuration = var.docker_daemon_configuration
      virtiofs_resources          = var.viritofs_resources
    })
  ]
}

# Upload the transpiled Ignition config as a snippet
resource "proxmox_virtual_environment_file" "ignition_config" {
  node_name    = var.proxmox_node_name
  datastore_id = var.ignition_config_datastore_id
  content_type = "snippets"

  source_raw {
    data      = data.ct_config.flatcar.rendered
    file_name = replace(var.ignition_config_file_name, "VM_ID", var.vm_id)
  }
}

# Download Flatcar stable image
resource "proxmox_download_file" "flatcar_image" {
  node_name           = var.proxmox_node_name
  datastore_id        = var.flatcar_image_datastore_id
  content_type        = "import"
  file_name           = var.flatcar_image_file_name
  url                 = "https://${var.flatcar_image_channel}.release.flatcar-linux.net/amd64-usr/current/flatcar_production_proxmoxve_image.img"
  overwrite           = true
  overwrite_unmanaged = true
  upload_timeout      = 300
}

# Create the Flatcar VM
resource "proxmox_virtual_environment_vm" "flatcar" {
  depends_on     = [proxmox_download_file.flatcar_image, proxmox_virtual_environment_file.ignition_config]
  timeout_create = 1800 // importing the ~80GB docker disk alone takes well over 5 minutes

  name        = var.vm_hostname
  description = "Flatcar Container Linux with Docker (with TLS from the Step CA LXC container) and *virtiofs* mounts for media."
  tags        = ["flatcar", "docker", "pve-resources", "disk-images"]
  node_name   = var.proxmox_node_name
  vm_id       = var.vm_id
  on_boot     = true
  boot_order  = [var.disks[0].interface]

  # On a replace, keep VM 800 in its backup job: the default (true) purges it, and PVE then deletes the emptied job (backup-jobs).
  purge_on_destroy = false

  machine = "q35"
  bios    = "ovmf"

  cpu {
    cores = 8
    type  = "host"
  }

  memory {
    dedicated = 32768 // 32GB RAM
    floating  = 32768 // balloon device for free-page-reporting; equal to dedicated, so no auto-ballooning
  }

  agent {
    enabled = true
  }

  operating_system {
    type = "l26" # Linux kernel 2.6+
  }

  startup {
    order = var.startup_order
  }

  efi_disk {
    datastore_id = var.efi_disk_datastore_id
    file_format  = "raw"
    type         = "4m"
  }

  dynamic "disk" {
    for_each = var.disks
    content {
      aio          = "native"
      datastore_id = disk.value.datastore_id
      import_from  = disk.value.import_from == "FLATCAR_IMAGE" ? proxmox_download_file.flatcar_image.id : disk.value.import_from
      interface    = disk.value.interface
      iothread     = true
      discard      = "on"
      cache        = "none"
      ssd          = false // PVE rejects ssd on virtio-blk disks
      file_format  = disk.value.file_format
      size         = disk.value.size
      serial       = disk.value.serial
    }
  }

  # VirtioFS shared directories
  dynamic "virtiofs" {
    for_each = var.viritofs_resources
    content {
      mapping   = virtiofs.key
      cache     = "never"
      direct_io = true
    }
  }

  # Network configuration
  # Management (VLAN 5) - primary/default interface, matched by MAC in Butane (see locals above)
  network_device {
    bridge      = "vmbr1"
    vlan_id     = 5
    model       = "virtio"
    mac_address = local.management_mac
  }

  # Services (VLAN 10) - secondary interface, source-based routing (no default route of its own)
  network_device {
    bridge      = "vmbr1"
    vlan_id     = 10
    model       = "virtio"
    mac_address = local.services_mac
  }

  # Pass Ignition configuration via cloud-init user-data
  initialization {
    datastore_id      = var.ignition_config_datastore_id
    user_data_file_id = proxmox_virtual_environment_file.ignition_config.id
  }
}
