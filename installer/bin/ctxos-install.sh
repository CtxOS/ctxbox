#!/usr/bin/env bash
# ctxos-install — automated CtxOS installation (runs from the live ISO).
#
# Partitioning contract (ARCH.md / Phase 1):
#   p1  EFI System Partition (FAT32, 512 MiB, /boot)
#   p2  LUKS2-encrypted partition -> btrfs with subvolumes:
#         @            root filesystem
#         @home        user data (never rolled back by ctxos update)
#         @snapshots   ctxos-pre-*/ctxos-post-* snapshots (@ mounted /.snapshots)
#
# UFW is enabled by default; sshd is never enabled. TPM2/Secure Boot are
# opt-in flags with graceful passphrase fallback.
#
# Usage:
#   ctxos-install --disk /dev/nvme0n1 --user alice [options]
#
# Options:
#   --disk DEV          Target disk (whole-disk; ALL DATA DESTROYED)
#   --user NAME         Primary user (wheel, auto-login group membership)
#   --hostname NAME     System hostname (default: ctxos)
#   --esp-size SIZE     EFI partition size (default: 512M)
#   --tpm               Enroll LUKS2 with TPM2 after install (passphrase kept)
#   --secure-boot       Prepare sbctl Secure Boot enrollment (manual MOK step)
#   --packages DIR      Directory of built .pkg.tar.zst ctxos packages
#   --arm64             Allow installation on aarch64 (experimental Tier 3)
#   --dry-run           Print the plan without touching disks
set -Eeuo pipefail

# --------------------------------------------------------------------------
# Argument parsing
# --------------------------------------------------------------------------
DISK="" USER_NAME="" HOSTNAME="ctxos" ESP_SIZE="512M"
ENABLE_TPM=0 ENABLE_SB=0 DRY_RUN=0 PACKAGES_DIR="/packages" ALLOW_ARM64=0

usage() {
    cat <<'EOF'
ctxos-install — automated CtxOS installation (runs from the live ISO)

  ctxos-install --disk /dev/nvme0n1 --user alice [options]

Options:
  --disk DEV          Target disk (whole-disk; ALL DATA DESTROYED)
  --user NAME         Primary user (wheel group)
  --hostname NAME     System hostname (default: ctxos)
  --esp-size SIZE     EFI partition size (default: 512M)
  --tpm               Enroll LUKS2 with TPM2 after install (passphrase kept)
  --secure-boot       Prepare sbctl Secure Boot enrollment (manual MOK step)
  --packages DIR      Directory of built .pkg.tar.zst ctxos packages
  --arm64             Allow installation on aarch64 (experimental Tier 3)
  --dry-run           Print the plan without touching disks
EOF
    exit "${1:-0}"
}

while (($#)); do
    case "$1" in
        --disk)        DISK="${2:?}"; shift 2 ;;
        --user)        USER_NAME="${2:?}"; shift 2 ;;
        --hostname)    HOSTNAME="${2:?}"; shift 2 ;;
        --esp-size)    ESP_SIZE="${2:?}"; shift 2 ;;
        --tpm)         ENABLE_TPM=1; shift ;;
        --secure-boot) ENABLE_SB=1; shift ;;
        --packages)    PACKAGES_DIR="${2:?}"; shift 2 ;;
        --arm64)       ALLOW_ARM64=1; shift ;;
        --dry-run)     DRY_RUN=1; shift ;;
        -h|--help)     usage 0 ;;
        *) printf 'unknown argument: %s\n' "$1" >&2; usage 2 ;;
    esac
done

[[ -n "$DISK" && -n "$USER_NAME" ]] || usage 2
[[ "$DISK" =~ ^/dev/ ]] || { printf 'invalid disk: %s\n' "$DISK" >&2; exit 2; }
[[ "$USER_NAME" =~ ^[a-z_][a-z0-9_-]*$ ]] || { printf 'invalid username\n' >&2; exit 2; }
[[ "$HOSTNAME" =~ ^[a-zA-Z0-9-]+$ ]] || { printf 'invalid hostname\n' >&2; exit 2; }

# Architecture gate: x86_64 is the supported tier; aarch64 is experimental
# Tier 3 and requires the explicit --arm64 opt-in.
ARCH="$(uname -m)"
case "$ARCH" in
    x86_64|amd64) ;;
    aarch64|arm64)
        (( ALLOW_ARM64 )) || {
            printf 'ctxos-install: aarch64 is experimental Tier 3 — pass --arm64 to proceed.\n' >&2
            exit 2
        }
        printf 'warning: experimental aarch64 install (Asahi/Snapdragon/NVIDIA-ARM quirks apply)\n' >&2
        ;;
    *)
        printf 'ctxos-install: unsupported architecture: %s\n' "$ARCH" >&2
        exit 2 ;;
esac

log() { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

for cmd in lsblk parted cryptsetup mkfs.btrfs mount umount genfstab \
           pacstrap arch-chroot mkinitcpio bootctl kernel-install \
           useradd passwd timedatectl localectl systemctl; do
    command -v "$cmd" >/dev/null || die "required tool missing: $cmd"
done

[[ -b "$DISK" ]] || die "$DISK is not a block device"

# Refuse to install onto the live medium or a disk with mounted partitions.
if lsblk -no MOUNTPOINT "$DISK" | grep -q .; then
    die "$DISK has mounted partitions; unmount or choose another disk"
fi

if (( DRY_RUN )); then
    cat <<EOF
DRY RUN — would install CtxOS to $DISK
  partitions:  p1 EFI ${ESP_SIZE} (FAT32)   p2 LUKS2 -> btrfs
  subvolumes:  @, @home, @snapshots
  user:        $USER_NAME (wheel)
  hostname:    $HOSTNAME
  packages:    $PACKAGES_DIR/*.pkg.tar.zst + ctxos-profile-core
  security:    UFW on, sshd off, TPM=$ENABLE_TPM, secure-boot=$ENABLE_SB
EOF
    exit 0
fi

# --------------------------------------------------------------------------
# Partitioning
# --------------------------------------------------------------------------
log "Partitioning $DISK (ALL DATA ON THIS DISK WILL BE DESTROYED)"
read -r -p "Type 'yes' to continue: " confirm
[[ "$confirm" == "yes" ]] || die "aborted"

parted -s "$DISK" mklabel gpt
parted -s "$DISK" mkpart ESP fat32 1MiB "$ESP_SIZE"
parted -s "$DISK" set 1 esp on
parted -s "$DISK" mkpart CTXOS luks  "$ESP_SIZE" 100%
partprobe "$DISK" || true
sleep 2

ESP_PART="${DISK}1"
CRYPT_PART="${DISK}2"
[[ -b "$ESP_PART" && -b "$CRYPT_PART" ]] || die "partition nodes did not appear"

ESP_UUID="$(blkid -s UUID -o value "$ESP_PART")"

# --------------------------------------------------------------------------
# LUKS2 + filesystems
# --------------------------------------------------------------------------
log "Creating LUKS2 container on $CRYPT_PART"
cryptsetup luksFormat --type luks2 --hash sha256 --key-size 512 "$CRYPT_PART"
cryptsetup open "$CRYPT_PART" ctxos

CRYPTO_DEV="/dev/mapper/ctxos"
CRYPTO_UUID="$(blkid -s UUID -o value "$CRYPTO_DEV")"

log "Creating btrfs filesystem"
mkfs.btrfs -f -L ctxos_os "$CRYPTO_DEV" >/dev/null

MNT=/mnt
mkdir -p "$MNT"
mount "$CRYPTO_DEV" "$MNT"
btrfs subvolume create "$MNT/@"
btrfs subvolume create "$MNT/@home"
btrfs subvolume create "$MNT/@snapshots"
umount "$MNT"

mount -o subvol=@ "$CRYPTO_DEV" "$MNT"
mkdir -p "$MNT/home" "$MNT/.snapshots" "$MNT/boot"
mount -o subvol=@home "$CRYPTO_DEV" "$MNT/home"
mount -o subvol=@snapshots "$CRYPTO_DEV" "$MNT/.snapshots"
mount "$ESP_PART" "$MNT/boot"

# --------------------------------------------------------------------------
# Base system
# --------------------------------------------------------------------------
log "Installing base system (pacstrap)"
pacstrap -K "$MNT" base base-devel linux linux-firmware \
    btrfs-progs snapper zram-generator ufw \
    networkmanager iw wpa_supplicant \
    sudo git curl openssh \
    tmux fzf ripgrep bat eza zoxide btop \
    foot hyprland quickshell xdg-desktop-portal-hyprland \
    xdg-desktop-portal-gtk uwsm polkit-gnome \
    mako wl-clipboard power-profiles-daemon bluez bluez-utils \
    ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji \
    sof-firmware inxi

# --------------------------------------------------------------------------
# CtxOS packages (pre-built .pkg.tar.zst from this repo)
# --------------------------------------------------------------------------
shopt -s nullglob
pkg_files=("$PACKAGES_DIR"/*.pkg.tar.zst)
if ((${#pkg_files[@]})); then
    log "Installing CtxOS packages from $PACKAGES_DIR"
    cp "${pkg_files[@]}" "$MNT/tmp/"
    arch-chroot "$MNT" pacman -U --needed --noconfirm /tmp/*.pkg.tar.zst
    arch-chroot "$MNT" rm -f /tmp/*.pkg.tar.zst
else
    log "WARNING: no packages in $PACKAGES_DIR — installing base only"
    log "         build them with: for p in packaging/*/; do (cd \$p && makepkg -f); done"
fi

# --------------------------------------------------------------------------
# fstab / crypttab
# --------------------------------------------------------------------------
log "Writing fstab and crypttab"
ESP_UUID="$(blkid -s UUID -o value "$ESP_PART")"
CRYPTO_UUID="$(blkid -s UUID -o value "$CRYPTO_DEV")"
cat > "$MNT/etc/fstab" <<EOF
# ctxos fstab — subvolume layout: @ root, @home, @snapshots
UUID=$ESP_UUID  /boot          vfat  rw,relatime,fmask=0077,dmask=0077,codepage=437,iocharset=ascii,shortname=mixed,utf8,errors=remount-ro  0 2
UUID=$CRYPTO_UUID /            btrfs rw,relatime,compress=zstd:1,space_cache=v2,subvol=@  0 0
UUID=$CRYPTO_UUID /home        btrfs rw,relatime,compress=zstd:1,space_cache=v2,subvol=@home  0 0
UUID=$CRYPTO_UUID /.snapshots btrfs rw,relatime,compress=zstd:1,space_cache=v2,subvol=@snapshots  0 0
EOF

cat > "$MNT/etc/crypttab" <<EOF
# ctxos LUKS2 device — unlock with passphrase (TPM2 token added with --tpm)
ctxos UUID=$CRYPTO_UUID none discard
EOF

# --------------------------------------------------------------------------
# Bootloader: systemd-boot + UKI-less kernel entries via kernel-install
# --------------------------------------------------------------------------
log "Installing systemd-boot"
arch-chroot "$MNT" bootctl install
# ESP was mounted at /boot inside the chroot path already.

# mkinitcpio hooks: encrypt for LUKS, btrfs for the root fs.
arch-chroot "$MNT" bash -c '
    sed -i "s/^HOOKS=.*/HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block encrypt filesystems fsck)/" /etc/mkinitcpio.conf
    mkinitcpio -P
'

# kernel-install creates boot loader entries + UKIs when supported.
arch-chroot "$MNT" kernel-install add ctxos-linux vmlinuz-linux initramfs-linux.img || \
    log "warning: kernel-install failed; create boot entries manually"

# --------------------------------------------------------------------------
# System configuration
# --------------------------------------------------------------------------
log "Configuring system ($HOSTNAME, user $USER_NAME)"
arch-chroot "$MNT" bash -c "
    set -e
    echo '$HOSTNAME' > /etc/hostname
    ln -sf /usr/share/zoneinfo/UTC /etc/localtime
    echo 'en_US.UTF-8 UTF-8' > /etc/locale.gen
    locale-gen
    echo 'LANG=en_US.UTF-8' > /etc/locale.conf
    echo 'KEYMAP=us' > /etc/vconsole.conf

    # Primary user in wheel (sudo) — password set interactively below.
    useradd -m -G \"wheel,audio,video,storage,network\" \"$USER_NAME\"
    passwd '$USER_NAME'
    echo '%wheel ALL=(ALL) ALL' > /etc/sudoers.d/90-wheel
    chmod 440 /etc/sudoers.d/90-wheel

    # Firewall on, sshd off (contract).
    ufw --force enable
    systemctl disable sshd.service 2>/dev/null || true
    systemctl disable systemd-networkd-wait-online.service 2>/dev/null || true

    # CtxOS services.
    systemctl enable NetworkManager.service
    systemctl enable ctxos-hw-probe.service 2>/dev/null || true
    systemctl enable ctxos-provision-user.service 2>/dev/null || \
        systemctl --global enable ctxos-provision-user.service 2>/dev/null || true
    systemctl --global enable ctxos-shell.service 2>/dev/null || true

    # zram swap for <=8 GB devices (hardware probe may refine later).
    cat > /etc/systemd/zram-generator.conf <<'ZRAM'
[zram0]
zram-size = min(ram / 2, 4096)
compression-algorithm = zstd
swap-priority = 100
ZRAM

    # Snapper root config for the @ layout (timeline limits conservative).
    if command -v snapper >/dev/null; then
        snapper -c root create-config / 2>/dev/null || true
        sed -i 's|^SUBVOLUME=.*|SUBVOLUME=\"/@\"|' /etc/snapper/configs/root 2>/dev/null || true
    fi

    timedatectl set-ntp true || true
"

# --------------------------------------------------------------------------
# Optional: TPM2 LUKS enrollment (passphrase remains valid)
# --------------------------------------------------------------------------
if (( ENABLE_TPM )); then
    log "Enrolling TPM2 for LUKS2 (passphrase still works)"
    if arch-chroot "$MNT" bash -c '
        command -v systemd-cryptenroll >/dev/null &&
        systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 \
            /dev/disk/by-uuid/'"$CRYPTO_UUID"'' ; then
        # Allow TPM unlock alongside the passphrase.
        sed -i "s|^ctxos UUID=$CRYPTO_UUID none|ctxos UUID=$CRYPTO_UUID none tpm2-device=auto|" \
            "$MNT/etc/crypttab"
        log "TPM2 enrolled; crypttab updated"
    else
        log "WARNING: TPM2 enrollment failed — passphrase-only unlock remains"
    fi
fi

# --------------------------------------------------------------------------
# Optional: Secure Boot preparation
# --------------------------------------------------------------------------
if (( ENABLE_SB )); then
    log "Installing sbctl for Secure Boot enrollment"
    arch-chroot "$MNT" pacman -S --needed --noconfirm sbctl || true
    cat <<'EOF'
Secure Boot: after first boot run, as root:
    sbctl create-keys
    sbctl enroll-keys
    sbctl sign-all        # or sign individual UKIs/kernel images
    reboot and confirm the MOK/key enrollment in firmware setup.
EOF
fi

# --------------------------------------------------------------------------
# Unmount & finish
# --------------------------------------------------------------------------
log "Unmounting and finishing"
umount "$MNT/boot" "$MNT/home" "$MNT/.snapshots" "$MNT" 2>/dev/null || true
cryptsetup close ctxos || true

cat <<EOF

==================================================================
 CtxOS installed successfully.

 Remove the install media and reboot.

 First boot will:
   - enroll the TPM2 token (if --tpm was used)
   - run ctxos-provision-user to seed ~/.config/ctxos/
   - start NetworkManager, Hyprland (ctxos session), and ctxos-shell

 Default session: choose "CtxOS" on the greetd/SDDM login screen,
 or run: exec uwsm start hyprland
==================================================================
EOF
