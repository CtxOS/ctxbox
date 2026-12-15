#!/usr/bin/env bash
# archiso profile definition for the CtxOS live/install ISO.
# See https://wiki.archlinux.org/title/Archiso for the profile contract.

iso_name="ctxos"
iso_label="CTXOS_$(date +%Y%m%d)"
iso_application="CtxOS Installer"
iso_version="$(git describe --tags --always 2>/dev/null || echo 0.1.0)-$(date +%Y%m%d)"

buildmodes=('iso')
bootmodes=('bios.syslinux' 'uefi.systemd-boot')

arch="x86_64"

pacman_conf="pacman.conf"

# packages.x86_64 lists the live-environment packages; the target system
# package set is installed by installer/bin/ctxos-install.sh via pacstrap.
