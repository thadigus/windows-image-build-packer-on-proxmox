#!/usr/bin/env sh
# Renovate runs this after bumping virtio_version or cloudbase_init_version, to pin the new download's checksum.
set -eu
template=windows-base-install.pkr.hcl
value() { sed -n "s/^ *$1 *= *\"\([^\"]*\)\".*/\1/p" "$template"; }
case ${1:-} in
virtio-win)
  version=$(value virtio_version)
  url="https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/archive-virtio/virtio-win-$version/virtio-win-${version%-*}.iso"
  key=virtio_iso_checksum prefix=sha256: ;;
cloudbase-init)
  version=$(value cloudbase_init_version)
  url="https://github.com/cloudbase/cloudbase-init/releases/download/$version/CloudbaseInitSetup_$(echo "$version" | tr . _)_x64.msi"
  key=cloudbase_init_checksum prefix= ;;
*) echo "usage: $0 virtio-win|cloudbase-init" >&2; exit 1 ;;
esac
file=$(mktemp)
trap 'rm -f "$file"' EXIT
curl -fsSL -o "$file" "$url"
sum=$(sha256sum "$file" | cut -d " " -f 1)
sed -i.bak "s|^\( *$key *= *\"\)[^\"]*\"|\1$prefix$sum\"|" "$template"
rm -f "$template.bak"
echo "$url -> $prefix$sum"
