$ErrorActionPreference = "Stop"

# The VirtIO ISO's drive letter depends on the order Windows mounts the CDs.
$virtio = (Get-PSDrive -PSProvider FileSystem | Where-Object { Test-Path "$($_.Root)virtio-win-gt-x64.msi" } | Select-Object -First 1).Root
Start-Process msiexec.exe -Wait -ArgumentList "/i `"${virtio}virtio-win-gt-x64.msi`" /qn /norestart ADDLOCAL=ALL"
Start-Process msiexec.exe -Wait -ArgumentList "/i `"${virtio}guest-agent\qemu-ga-x86_64.msi`" /qn /norestart"
Start-Service qemu-ga

# Packer connects over WinRM HTTPS. cloudbase-init replaces this listener and its certificate on every clone.
$cert = New-SelfSignedCertificate -DnsName $env:COMPUTERNAME -CertStoreLocation Cert:\LocalMachine\My
New-Item -Path WSMan:\localhost\Listener -Transport HTTPS -Address * -CertificateThumbPrint $cert.Thumbprint -Force
New-NetFirewallRule -Name WinRM-HTTPS -DisplayName "Windows Remote Management (HTTPS-In)" -Protocol TCP -LocalPort 5986 -Action Allow

Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" -Name AutoLogonCount -Value 0
