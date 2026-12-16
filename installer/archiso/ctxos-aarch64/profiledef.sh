#!/usr/bin/env bash
# archiso profile definition for the CtxOS aarch64 (Tier 3 experimental) ISO.
# Targets: Apple Silicon (Asahi/m1n1), Qualcomm Snapdragon, NVIDIA ARM.
# The installed system package set still comes from pacstrap in
# installer/bin/ctxos-install.sh --arm64.

iso_name="ctxos-arm64"
iso_label="CTXOS_ARM64_$(date +%Y%m%d)"
iso_application="CtxOS Installer (aarch64 experimental)"
iso_version="$(git describe --tags --always 2>/dev/null || echo 0.1.0)-$(date +%Y%m%d)"

buildmodes=('iso')
bootmodes=('uefi.systemd-boot')

arch="aarch64"

pacman_conf="pacman.conf"

# packages.aarch64 lists the live-environment packages for the aarch64 ISO.
