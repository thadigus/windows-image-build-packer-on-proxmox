# Windows Base Image Build with HashiCorp Packer

> [!NOTE]
> **Canonical source:** This repository lives on our self-hosted (not public) Forgejo instance at **`git.turnerservices.cloud`**. Public mirrors on **GitHub**, **GitLab**, and **Codeberg** are **read-only**.

This is a fully automated installation of Windows Server 2025 for Proxmox hypervisor hosts, using HashiCorp Packer. This will install, configure and save to template a VM with Windows installed and ready to be cloned and used. Most of the template level configuration is done through the sensitive vars file which must be copied. The post-clone Windows configuration relies heavily on the cloud-init drive, which cloudbase-init reads.

The installation defaults to Secure Boot enabled, UEFI installs, and secure user provisioning. Windows is installed with a randomized build password for the Administrator account, which Packer uses over WinRM HTTPS. The VirtIO drivers, the QEMU guest agent, the latest Windows updates and cloudbase-init are installed, and the build ends by generalizing the VM with sysprep. Therefore Proxmox's cloud-init drive feature must be used to set the Administrator password, hostname and network once the machine has been cloned.

## Packer Configuration

A Proxmox API token is required, and Packer will instruct Proxmox to download the pinned Windows Server 2025 evaluation ISO and VirtIO driver ISO to the Proxmox host in order to install. We have employed a Renovate config to try to keep the VirtIO drivers and cloudbase-init at their latest releases.

### Requirements

The machine running Packer must be able to reach the VM that is being installed over WinRM HTTPS (port 5986). The machine running Packer must also have line of sight to the Proxmox API.

- **Packer Version:** exactly the version in `required_version` in the `windows-base-install.pkr.hcl` file
- **Other Packages:** `openssl`, plus one of `xorriso`, `mkisofs`, `hdiutil` (macOS) or `oscdimg` (Windows) to build the answer file CD

Proxmox hosts must be able to reach the internet in order to download the ISOs, and the VM must be able to reach Windows Update and GitHub in order to download the updates and cloudbase-init.

### Sample Secure Vars

```hcl
// Copy in windows-packer-install-sensitive.auto.pkrvars.hcl, or set as Packer environment variables.
proxmox_url    = "https://pve.example.cloud:8006/api2/json"
proxmox_user   = "packer@pve!build"
proxmox_apikey = "00000000-0000-0000-0000-000000000000"
proxmox_node   = "pve1"

storage_pool     = "local-lvm"
iso_storage_pool = "local"
vlan_tag         = ""

// Optional overrides, shown with their defaults.
// insecure_skip_tls_verify = true
// vm_id                    = 996
// vm_name                  = "windows-base-image"
// bridge                   = "vmbr0"
// cores                    = 2
// memory                   = 4096
// disk_size                = "40G"

// Optional, the Proxmox resource pool to create the VM in.
// pool = "templates"
```

A sample of the answer file can be found at `autounattend.xml` in this repo.

### Cloning the Template

cloudbase-init reads the Proxmox cloud-init drive on the first boot of each clone. It sets the Administrator password from the cloud-init password, the hostname from the VM name, and the network from the IP config, and it extends the system volume to fill the disk. It also replaces the WinRM HTTPS listener with one that has its own certificate. The disk stays on `sata0`, so clones must keep it there.

### Script for Packer Build processes

A build script has been included, which will automatically generate a throwaway Administrator password, run `packer init` and then `packer build -force` with any extra Packer arguments provided. Note that `-force` is used in order to replace an existing VM or template with the same VM ID or name. This is done purposefully to allow automation to run the build routinely so you always have an up to date template.

```shell
./windows-packer-build.sh [packer build options]
```

### AI Disclosure

This project is written with the help of a hosted AI coding agent. While AI writes much of the code, all comments and documentation are written by me. I use natural language to prescribe code implementations, review every change before it merges, and use search enabled models to research better solutions where possible. It is my goal to responsibly use and disclose the use of LLMs in projects that I make available to the community.
