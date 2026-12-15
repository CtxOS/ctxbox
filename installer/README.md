# CtxOS Installer

Phase 1 deliverable: bootable Arch ISO + automated installation to an
encrypted Btrfs system.

## Layout

```text
installer/
├── bin/ctxos-install.sh      Automated installer (runs inside live ISO)
├── build-iso.sh              Assemble profile + mkarchiso wrapper
└── archiso/ctxos/            archiso profile
    ├── profiledef.sh
    ├── packages.x86_64       Live-environment package list
    ├── pacman.conf           Build-time pacman config (+ mirror hooks)
    └── airootfs/             Overlay copied into the live image
```

## Build

On an Arch Linux host:

```bash
sudo pacman -S archiso

# 1. Build the ctxos packages first (from repo root):
for p in packaging/*/ packages/*/; do (cd "$p" && makepkg -f); done
mkdir -p ~/ctxos-packages && mv packaging/*/*.pkg.tar.zst ~/ctxos-packages/

# 2. Build the ISO:
installer/build-iso.sh --packages ~/ctxos-packages --output ~/ctxos-iso
```

## Install

Boot the ISO, log in as `root` (no password on live media), then:

```bash
ctxos-install --disk /dev/nvme0n1 --user alice --tpm
```

What it does:

1. GPT partitioning: 512 MiB ESP + LUKS2-encrypted partition.
2. btrfs filesystem with `@`, `@home`, `@snapshots` subvolumes.
3. `pacstrap` base system + `pacman -U` the ctxos packages.
4. systemd-boot via `bootctl`, mkinitcpio with `encrypt` + btrfs hooks,
   kernel entries via `kernel-install`.
5. User creation (wheel), UFW enabled, sshd disabled, zram-generator,
   snapper root config, ctxos services enabled.
6. Optional `--tpm` LUKS2 TPM2 enrollment (passphrase remains valid) and
   `--secure-boot` sbctl preparation.

## Not yet implemented (Phase 1.5+)

- Secure Boot signing/enrollment automation (sbctl keys + MOK flow is
  scaffolded but requires a manual firmware step).
- AUR helper integration in `ctxos update`.
- Hardware-tethered quirks beyond the `hardware/` module stubs.
- Tested only as scripts; the ISO build and install path need a real
  Arch ISO build + VM/hardware validation before release.
