#!/usr/bin/env bash
# yoga-arch installer - run from the Arch Linux live ISO (UEFI mode).
#
# Creates:
#   p1: 1 GiB FAT32 EFI System Partition (/boot)
#   p2: LUKS2 container -> Btrfs subvolumes
#        @                  /
#        @home              /home
#        @snapshots         /.snapshots
#        @var_log           /var/log
#        @var_cache_pacman  /var/cache/pacman/pkg
#
# Installs packages listed in packages/pacman-minimal.txt, configures GRUB
# (UEFI), mkinitcpio encrypt hook, a sudo user, GDM/NetworkManager/sshd, and
# copies this repo to ~/yoga-arch in the new user's home.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGE_FILE="$REPO_ROOT/packages/pacman-minimal.txt"

DISK=""
HOSTNAME_DEFAULT="yoga"
USERNAME_DEFAULT="brett"
TIMEZONE_DEFAULT="UTC"
ASSUME_YES=0

usage() {
  cat <<'USAGE'
Usage: sudo ./scripts/install.sh [--disk /dev/nvme0n1] [options]

Options:
  --disk DEV        Target disk to erase and install to. If omitted, the
                    installer lists detected disks and asks you to choose one.
  --hostname NAME   Hostname (default: yoga)
  --username NAME   Admin user to create (default: brett)
  --timezone TZ     Timezone, e.g. Europe/London (default: UTC)
  --yes             Skip the interactive ERASE confirmation
  -h, --help        Show this help

Prompts for the LUKS passphrase and user password. For automated QEMU tests,
YOGA_LUKS_PASSPHRASE and YOGA_USER_PASSWORD may be set in the environment.
USAGE
}

die() { echo "error: $*" >&2; exit 1; }
log() { echo; echo "==> $*"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --disk) DISK="${2:-}"; shift 2 ;;
    --hostname) HOSTNAME_DEFAULT="${2:-}"; shift 2 ;;
    --username) USERNAME_DEFAULT="${2:-}"; shift 2 ;;
    --timezone) TIMEZONE_DEFAULT="${2:-}"; shift 2 ;;
    --yes) ASSUME_YES=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown argument: $1 (try --help)" ;;
  esac
done

[ "$(id -u)" -eq 0 ] || die "must be run as root (from the Arch live ISO)"

# If no disk was supplied, show detected disks and let the user choose.
if [ -z "$DISK" ]; then
  if [ ! -t 0 ]; then
    die "--disk is required when not running interactively"
  fi
  echo "Detected disks:"
  disks=()
  while IFS= read -r line; do
    eval "$line" 2>/dev/null || continue
    [ -b "${NAME:-}" ] || continue
    case "$NAME" in /dev/loop*|/dev/sr*|/dev/zram*|/dev/ram*|/dev/fd*) continue ;; esac
    [ "${RO:-0}" = "1" ] && continue
    model="${MODEL:-}"; [ -n "$model" ] || model="-"
    disks+=("$NAME")
    printf '  [%d] %-14s %-6s %-24s %-8s hotplug=%s\n' \
      "${#disks[@]}" "$NAME" "$SIZE" "$model" "${TRAN:--}" "${HOTPLUG:-0}"
  done < <(lsblk -d -n -p -P -o NAME,SIZE,MODEL,TRAN,HOTPLUG,RO)
  [ "${#disks[@]}" -gt 0 ] || die "no installable disks detected"
  echo
  while :; do
    read -r -p "Select target disk [1-${#disks[@]}]: " choice
    if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#disks[@]}" ]; then
      DISK="${disks[$((choice - 1))]}"
      break
    fi
    echo "Enter a number between 1 and ${#disks[@]}."
  done
fi
[ -b "$DISK" ] || die "$DISK is not a block device"
[ -f "$PACKAGE_FILE" ] || die "missing package list: $PACKAGE_FILE"
[ -d /sys/firmware/efi ] || die "boot the Arch ISO in UEFI mode (no /sys/firmware/efi)"

HOSTNAME="$HOSTNAME_DEFAULT"
USERNAME="$USERNAME_DEFAULT"
TIMEZONE="$TIMEZONE_DEFAULT"
[ -f "/usr/share/zoneinfo/$TIMEZONE" ] || die "unknown timezone: $TIMEZONE"
[[ "$HOSTNAME" =~ ^[A-Za-z0-9][A-Za-z0-9-]*$ ]] || die "invalid hostname: $HOSTNAME"
[[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]*$ ]] || die "invalid username: $USERNAME"

echo "Target disk: $DISK"
lsblk -o NAME,SIZE,TYPE,MODEL,FSTYPE "$DISK" || true
if [ "$ASSUME_YES" -ne 1 ]; then
  echo
  read -r -p "This will ERASE ALL DATA on $DISK. Type ERASE to continue: " confirm
  [ "$confirm" = "ERASE" ] || die "aborted"
fi

# Live ISO prerequisites
missing_pkgs=()
for spec in "sgdisk:gptfdisk" "mkfs.fat:dosfstools" "mkfs.btrfs:btrfs-progs" \
            "cryptsetup:cryptsetup" "pacstrap:arch-install-scripts" \
            "genfstab:arch-install-scripts" "arch-chroot:arch-install-scripts"; do
  cmd="${spec%%:*}"
  pkg="${spec##*:}"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    missing_pkgs+=("$pkg")
  fi
done
if [ "${#missing_pkgs[@]}" -gt 0 ]; then
  log "Installing live ISO prerequisites: ${missing_pkgs[*]}"
  pacman -Sy --needed --noconfirm "${missing_pkgs[@]}"
fi

# Secrets
LUKS_PASS="${YOGA_LUKS_PASSPHRASE:-}"
if [ -z "$LUKS_PASS" ]; then
  while :; do
    read -rsp "LUKS passphrase: " LUKS_PASS; echo
    read -rsp "Confirm LUKS passphrase: " LUKS_PASS2; echo
    [ "$LUKS_PASS" = "$LUKS_PASS2" ] && [ -n "$LUKS_PASS" ] && break
    echo "Passphrases did not match or were empty; try again."
  done
  unset LUKS_PASS2
fi
[ -n "$LUKS_PASS" ] || die "LUKS passphrase cannot be empty"

USER_PASS="${YOGA_USER_PASSWORD:-}"
if [ -z "$USER_PASS" ]; then
  while :; do
    read -rsp "Password for $USERNAME: " USER_PASS; echo
    read -rsp "Confirm password: " USER_PASS2; echo
    [ "$USER_PASS" = "$USER_PASS2" ] && [ -n "$USER_PASS" ] && break
    echo "Passwords did not match or were empty; try again."
  done
  unset USER_PASS2
fi
[ -n "$USER_PASS" ] || die "user password cannot be empty"

log "Partitioning $DISK (GPT: 1G EFI + LUKS)"
wipefs -af "$DISK" >/dev/null
sgdisk --zap-all "$DISK" >/dev/null
sgdisk --clear \
  --new=1:0:+1G --typecode=1:ef00 --change-name=1:"EFI" \
  --new=2:0:0 --typecode=2:8309 --change-name=2:"cryptroot" \
  "$DISK" >/dev/null
partprobe "$DISK" || true
udevadm settle

if [[ "$DISK" =~ [0-9]$ ]]; then
  PART1="${DISK}p1"
  PART2="${DISK}p2"
else
  PART1="${DISK}1"
  PART2="${DISK}2"
fi
[ -b "$PART1" ] && [ -b "$PART2" ] || die "partition devices $PART1/$PART2 not found"

log "Creating LUKS2 container on $PART2"
printf '%s' "$LUKS_PASS" | cryptsetup luksFormat \
  --type luks2 --pbkdf argon2id --batch-mode --key-file - "$PART2"
printf '%s' "$LUKS_PASS" | cryptsetup open \
  --key-file - "$PART2" cryptroot
unset LUKS_PASS

LUKS_UUID="$(blkid -s UUID -o value "$PART2")"
[ -n "$LUKS_UUID" ] || die "could not determine LUKS UUID"

log "Formatting EFI and Btrfs"
mkfs.fat -F32 -n EFI "$PART1" >/dev/null
mkfs.btrfs -f -L yoga /dev/mapper/cryptroot >/dev/null

log "Creating Btrfs subvolumes"
mkdir -p /mnt
mount /dev/mapper/cryptroot /mnt
for sub in @ @home @snapshots @var_log @var_cache_pacman; do
  btrfs subvolume create "/mnt/$sub" >/dev/null
done
umount /mnt

MOUNT_OPTS="compress=zstd,noatime"
mount -o "subvol=@,$MOUNT_OPTS" /dev/mapper/cryptroot /mnt
mkdir -p /mnt/{home,.snapshots,boot}
mkdir -p /mnt/var/log /mnt/var/cache/pacman/pkg
mount -o "subvol=@home,$MOUNT_OPTS" /dev/mapper/cryptroot /mnt/home
mount -o "subvol=@snapshots,$MOUNT_OPTS" /dev/mapper/cryptroot /mnt/.snapshots
mount -o "subvol=@var_log,$MOUNT_OPTS" /dev/mapper/cryptroot /mnt/var/log
mount -o "subvol=@var_cache_pacman,$MOUNT_OPTS" /dev/mapper/cryptroot /mnt/var/cache/pacman/pkg
mount "$PART1" /mnt/boot

# Read package list (strip comments/blanks, dedupe preserving order)
mapfile -t PKGS < <(awk '
  /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
  { gsub(/^[[:space:]]+|[[:space:]]+$/, ""); if (!seen[$0]++) print $0 }
' "$PACKAGE_FILE")
[ "${#PKGS[@]}" -gt 0 ] || die "no packages found in $PACKAGE_FILE"

log "Installing packages (${#PKGS[@]}): ${PKGS[*]}"
pacstrap -K /mnt "${PKGS[@]}"

log "Generating fstab"
genfstab -U /mnt >> /mnt/etc/fstab
cat /mnt/etc/fstab

log "Configuring system"
echo "$HOSTNAME" > /mnt/etc/hostname
cat > /mnt/etc/hosts <<HOSTS
127.0.0.1 localhost
::1       localhost
127.0.1.1 $HOSTNAME.localdomain $HOSTNAME
HOSTS

ln -sf "/usr/share/zoneinfo/$TIMEZONE" /mnt/etc/localtime
arch-chroot /mnt hwclock --systohc 2>/dev/null || true

sed -i 's/^#en_US\.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /mnt/etc/locale.gen
echo "LANG=en_US.UTF-8" > /mnt/etc/locale.conf
echo "KEYMAP=us" > /mnt/etc/vconsole.conf
arch-chroot /mnt locale-gen

# initramfs: encrypt hook for LUKS root
python3 - <<'PY' 2>/dev/null || sed -i -E 's/^HOOKS=\(.*\)/HOOKS=(base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block encrypt filesystems fsck grub-btrfs-overlayfs)/' /mnt/etc/mkinitcpio.conf
import re
p = "/mnt/etc/mkinitcpio.conf"
s = open(p).read()
s = re.sub(r"^HOOKS=\(.*\)$", "HOOKS=(base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block encrypt filesystems fsck grub-btrfs-overlayfs)", s, flags=re.M)
open(p, "w").write(s)
PY
grep '^HOOKS=' /mnt/etc/mkinitcpio.conf
arch-chroot /mnt mkinitcpio -P

log "Creating user $USERNAME (groups: wheel, video, render)"
for grp in video render; do
  arch-chroot /mnt getent group "$grp" >/dev/null 2>&1 || arch-chroot /mnt groupadd "$grp"
done
arch-chroot /mnt useradd -m -G wheel,video,render -s /bin/bash "$USERNAME"
arch-chroot /mnt sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers
printf '%s:%s\n' "$USERNAME" "$USER_PASS" | arch-chroot /mnt chpasswd
unset USER_PASS
arch-chroot /mnt passwd -l root >/dev/null

log "Configuring GRUB (UEFI) with LUKS kernel parameters"
sed -i "s|^GRUB_CMDLINE_LINUX_DEFAULT=.*|GRUB_CMDLINE_LINUX_DEFAULT=\"loglevel=3 quiet splash\"|" /mnt/etc/default/grub
sed -i "s|^GRUB_CMDLINE_LINUX=.*|GRUB_CMDLINE_LINUX=\"cryptdevice=UUID=${LUKS_UUID}:cryptroot root=/dev/mapper/cryptroot rootflags=subvol=@ rw\"|" /mnt/etc/default/grub
arch-chroot /mnt grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=GRUB --recheck
# Also install fallback /boot/EFI/BOOT/BOOTX64.EFI so firmware boots even if NVRAM entries are lost
arch-chroot /mnt grub-install --target=x86_64-efi --efi-directory=/boot --removable
arch-chroot /mnt grub-mkconfig -o /boot/grub/grub.cfg
grep -E '^[[:space:]]*linux[[:space:]]' /mnt/boot/grub/grub.cfg | head -3 || true

log "Enabling services"
arch-chroot /mnt systemctl enable NetworkManager gdm sshd systemd-timesyncd fstrim.timer

log "Copying yoga-arch repo to /home/$USERNAME/yoga-arch"
install -d -o "$(arch-chroot /mnt id -u "$USERNAME")" -g "$(arch-chroot /mnt id -g "$USERNAME")" "/mnt/home/$USERNAME/yoga-arch"
tar -C "$REPO_ROOT" --exclude=.git --exclude=build --exclude='*.iso' --exclude='*.qcow2' -cf - . \
  | tar -C "/mnt/home/$USERNAME/yoga-arch" -xf -
arch-chroot /mnt chown -R "$USERNAME:$USERNAME" "/home/$USERNAME/yoga-arch"

log "Running post-install setup (theming, extensions, OpenCode, Nerd Font, Snapper)"
arch-chroot /mnt env YOGA_USER="$USERNAME" "/home/$USERNAME/yoga-arch/scripts/post-install.sh" --user "$USERNAME"

log "Unmounting"
sync
umount -R /mnt
cryptsetup close cryptroot

echo
echo "Install complete. Reboot and remove the installation media."
echo "Login: $USERNAME  |  LUKS passphrase set during install."
