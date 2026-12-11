packer {
  # renovate: datasource=github-releases depName=hashicorp/packer
  required_version = "= 1.16.3"
  required_plugins {
    proxmox = {
      # renovate: datasource=github-releases depName=hashicorp/packer-plugin-proxmox
      version = "= 1.2.4"
      source  = "github.com/hashicorp/proxmox"
    }
    windows-update = {
      # renovate: datasource=github-releases depName=rgl/packer-plugin-windows-update
      version = "= 0.18.6"
      source  = "github.com/rgl/windows-update"
    }
  }
}

variable "proxmox_url" {
  type = string
}

variable "proxmox_node" {
  type = string
}

variable "proxmox_user" {
  type = string
}

variable "proxmox_apikey" {
  type      = string
  sensitive = true
}

variable "insecure_skip_tls_verify" {
  type    = bool
  default = true
}

variable "vm_id" {
  type    = number
  default = 996
}

variable "vm_name" {
  type    = string
  default = "windows-base-image"
}

variable "pool" {
  type    = string
  default = ""
}

variable "bridge" {
  type    = string
  default = "vmbr0"
}

variable "vlan_tag" {
  type    = string
  default = ""
}

variable "storage_pool" {
  type    = string
  default = "local-lvm"
}

variable "iso_storage_pool" {
  type    = string
  default = "local"
}

variable "cores" {
  type    = number
  default = 2
}

variable "memory" {
  type    = number
  default = 4096
}

variable "disk_size" {
  type    = string
  default = "40G"
}

variable "cloudbase_init_user" {
  type    = string
  default = "Administrator"
}

variable "build_passwd_local" {
  type      = string
  sensitive = true
}

locals {
  # Microsoft's evaluation ISO has no version listing for Renovate to follow. https://aka.ms/WinServ2025iso-enus redirects to the current one.
  windows_iso_url      = "https://software-static.download.prss.microsoft.com/dbazure/998969d5-f34g-4e03-ac9d-1f9786c66749/26100.32230.260111-0550.lt_release_svc_refresh_SERVER_EVAL_x64FRE_en-us.iso"
  windows_iso_checksum = "sha256:7b052573ba7894c9924e3e87ba732ccd354d18cb75a883efa9b900ea125bfd51"

  # renovate: datasource=custom.virtio-win depName=virtio-win
  virtio_version      = "0.1.302-1"
  virtio_iso_checksum = "sha256:303f7ae40dad495d6ae474fdc571df58958a4dbc5c37a522d80f9a203867949d"

  # renovate: datasource=github-releases depName=cloudbase/cloudbase-init
  cloudbase_init_version  = "1.1.9"
  cloudbase_init_checksum = "ffbf80515a7311ed00800276a6af7aab23b41d7acf13e79ce3d2d56844f638f7"
  cloudbase_init_dir      = "$env:ProgramFiles\\Cloudbase Solutions\\Cloudbase-Init"
}

source "proxmox-iso" "windows" {
  proxmox_url              = var.proxmox_url
  username                 = var.proxmox_user
  token                    = var.proxmox_apikey
  insecure_skip_tls_verify = var.insecure_skip_tls_verify
  node                     = var.proxmox_node
  # Proxmox downloads each ISO in one API task, which can outlast the plugin's 1-minute default.
  task_timeout = "60m"

  vm_id   = var.vm_id
  vm_name = var.vm_name
  pool    = var.pool
  os      = "win11"
  bios    = "ovmf"
  machine = "q35"
  efi_config {
    efi_storage_pool  = var.storage_pool
    pre_enrolled_keys = true
    efi_format        = "raw"
    efi_type          = "4m"
  }
  tpm_config {
    tpm_version      = "v2.0"
    tpm_storage_pool = var.storage_pool
  }
  qemu_agent      = true
  cpu_type        = "host"
  cores           = var.cores
  memory          = var.memory
  scsi_controller = "virtio-scsi-pci"
  # Windows setup has no VirtIO storage driver, so the disk is SATA, and clones keep it on sata0.
  disks {
    type         = "sata"
    disk_size    = var.disk_size
    storage_pool = var.storage_pool
    format       = "raw"
  }
  network_adapters {
    bridge   = var.bridge
    vlan_tag = var.vlan_tag
    model    = "virtio"
  }
  cloud_init              = true
  cloud_init_storage_pool = var.storage_pool

  boot_iso {
    type             = "sata"
    index            = 1
    iso_url          = local.windows_iso_url
    iso_checksum     = local.windows_iso_checksum
    iso_storage_pool = var.iso_storage_pool
    iso_download_pve = true
    unmount          = true
  }
  additional_iso_files {
    type     = "sata"
    index    = 2
    cd_label = "Unattend"
    cd_content = {
      "autounattend.xml" = templatefile("${abspath(path.root)}/autounattend.xml", { build_passwd = var.build_passwd_local })
      "setup.ps1"        = file("${abspath(path.root)}/setup.ps1")
    }
    iso_storage_pool = var.iso_storage_pool
    unmount          = true
  }
  additional_iso_files {
    type             = "sata"
    index            = 3
    iso_url          = "https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/archive-virtio/virtio-win-${local.virtio_version}/virtio-win-${split("-", local.virtio_version)[0]}.iso"
    iso_checksum     = local.virtio_iso_checksum
    iso_storage_pool = var.iso_storage_pool
    iso_download_pve = true
    unmount          = true
  }
  # Windows setup boots from the ISO only after a key press, and its prompt can come several seconds into boot.
  boot_wait    = "2s"
  boot_command = ["<enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter><wait><enter>"]

  communicator   = "winrm"
  winrm_username = "Administrator"
  winrm_password = var.build_passwd_local
  winrm_port     = 5986
  winrm_use_ssl  = true
  winrm_insecure = true
  winrm_use_ntlm = true
  winrm_timeout  = "1h"
}

build {
  sources = ["source.proxmox-iso.windows"]

  provisioner "powershell" {
    inline = [
      "$ErrorActionPreference = 'Stop'",
      # Setup puts a recovery partition after C:, where it would stop clones from extending C: and could leave too little
      # room for updates to WinRE, so WinRE moves onto C: before the updates.
      "reagentc /disable; if ($LASTEXITCODE) { throw \"reagentc /disable exited with $LASTEXITCODE\" }",
      "Get-Partition | Where-Object Type -eq Recovery | Remove-Partition -Confirm:$false",
      "$max = (Get-PartitionSupportedSize -DriveLetter C).SizeMax",
      "if ($max - (Get-Partition -DriveLetter C).Size -ge 1MB) { Resize-Partition -DriveLetter C -Size $max }",
      "reagentc /enable; if ($LASTEXITCODE) { throw \"reagentc /enable exited with $LASTEXITCODE\" }",
    ]
  }

  # Every recommended update, restarting until none are left. Drivers stay those of the pinned VirtIO release.
  provisioner "windows-update" {
    search_criteria = "BrowseOnly=0 and IsInstalled=0 and Type='Software'"
    filters         = ["include:$true"]
  }

  # Removes the components the updates superseded, so clones don't copy them. The updates can't be uninstalled afterwards.
  provisioner "powershell" {
    inline = ["dism.exe /Online /Quiet /NoRestart /Cleanup-Image /StartComponentCleanup /ResetBase; if ($LASTEXITCODE) { throw \"DISM cleanup exited with $LASTEXITCODE\" }"]
  }

  provisioner "powershell" {
    inline = [
      "$ErrorActionPreference = 'Stop'",
      "$msi = \"$env:TEMP\\cloudbase-init.msi\"",
      "Invoke-WebRequest -UseBasicParsing -OutFile $msi -Uri https://github.com/cloudbase/cloudbase-init/releases/download/${local.cloudbase_init_version}/CloudbaseInitSetup_${replace(local.cloudbase_init_version, ".", "_")}_x64.msi",
      "if ((Get-FileHash $msi -Algorithm SHA256).Hash -ne '${local.cloudbase_init_checksum}') { throw 'cloudbase-init checksum mismatch' }",
      "$p = Start-Process msiexec.exe -Wait -PassThru -ArgumentList \"/i $msi /qn /norestart USERNAME=${var.cloudbase_init_user} RUN_SERVICE_AS_LOCAL_SYSTEM=1\"",
      "if ($p.ExitCode -ne 0) { throw \"cloudbase-init install exited with $($p.ExitCode)\" }",
      # Clones read only the Proxmox config drive, keep the password it sets instead of changing it at first logon,
      # and don't ask cloudbase.it for a newer version on every boot. The last check_latest_version line wins.
      "Add-Content \"${local.cloudbase_init_dir}\\conf\\cloudbase-init.conf\" '', 'metadata_services=cloudbaseinit.metadata.services.configdrive.ConfigDriveService', 'first_logon_behaviour=no', 'check_latest_version=false'",
    ]
  }

  provisioner "powershell" {
    inline = [
      "$ErrorActionPreference = 'Stop'",
      "Start-Service sshd",
      "Stop-Service sshd",
      "Remove-Item \"$env:ProgramData\\ssh\\ssh_host_*\"",
      "$config = \"$env:ProgramData\\ssh\\sshd_config\"",
      "(Get-Content $config) -replace '^(Match Group administrators|\\s+AuthorizedKeysFile __PROGRAMDATA__/ssh/administrators_authorized_keys)$', '#$1' | Set-Content -Encoding ascii $config",
      "if (Select-String -Path $config -Pattern '^Match ' -Quiet) { throw 'sshd_config still has a Match block' }",
      "Set-Service sshd -StartupType Automatic",
      "Set-NetFirewallRule -Name OpenSSH-Server-In-TCP -Profile Any",
    ]
  }

  provisioner "powershell" {
    timeout = "30m"
    inline = [
      "$ErrorActionPreference = 'Stop'",
      # cloudbase-init's own step before sysprep: keep its service from starting until Windows setup on the clone is done.
      "& \"${local.cloudbase_init_dir}\\bin\\SetSetupComplete.cmd\"",
      "& \"$env:SystemRoot\\System32\\Sysprep\\Sysprep.exe\" /generalize /oobe /quiet /quit \"/unattend:${local.cloudbase_init_dir}\\conf\\Unattend.xml\"",
      "Wait-Process -Name sysprep -ErrorAction SilentlyContinue",
      "$state = (Get-ItemProperty HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Setup\\State).ImageState",
      "if ($state -ne 'IMAGE_STATE_GENERALIZE_RESEAL_TO_OOBE') { Get-Content \"$env:SystemRoot\\System32\\Sysprep\\Panther\\setuperr.log\"; throw \"sysprep left the image in $state\" }",
    ]
  }
}
