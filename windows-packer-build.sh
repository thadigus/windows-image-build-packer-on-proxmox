#!/usr/bin/env sh
set -eu
dir=$(dirname "$0")
# Windows wants three character classes in a password; the fixed suffix guarantees them.
PKR_VAR_build_passwd_local="$(openssl rand -base64 24)aA1"
export PKR_VAR_build_passwd_local
packer init "$dir"
packer build -force -warn-on-undeclared-var "$@" "$dir"
