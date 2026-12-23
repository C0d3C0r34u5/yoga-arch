#!/usr/bin/env bash
# rollback.sh - permanently roll back yoga-arch to a Btrfs snapshot.
#
# Run this while booted into the snapshot you want to restore (GRUB ->
# "Arch Linux snapshots" -> date -> kernel/initramfs entry). The snapshot mode
# itself is an ephemeral OverlayFS; this script creates a writable Btrfs
# snapshot of the selected snapshot as the new @ root subvolume, keeping the
# old root as @.broken-<timestamp>.
set -euo pipefail

PROG="rollback.sh"
ASSUME_YES=0
REBOOT=0
SNAP_ARG=""

usage() {
  cat <<'USAGE'
Usage: rollback.sh [SNAPSHOT_NUMBER] [options]

Permanently restore the root (@) from a Snapper snapshot. Must be run while
booted into a snapshot (GRUB -> Arch Linux snapshots -> ...). If no snapshot
number is given and the booted snapshot can be detected from /proc/cmdline, it
is used; otherwise available snapshots are listed and you are prompted.

Options:
  -y, --yes      Skip the "Type ROLLBACK" confirmation
  --reboot       Reboot after the rollback succeeds
  -h, --help     Show this help

The old root subvolume is kept as @.broken-<timestamp>; delete it later once
you have verified the restored system.
USAGE
}

die() { echo "[$PROG] error: $*" >&2; exit 1; }
log() { echo "[$PROG] $*"; }

while [ $# -gt 0 ]; do
  case "$1" in
    -y|--yes) ASSUME_YES=1; shift ;;
    --reboot) REBOOT=1; shift ;;
    -h|--help) usage; exit 0 ;;
    --) shift; break ;;
    -*) die "unknown option: $1 (try --help)" ;;
    *)
      if [[ "$1" =~ ^[0-9]+$ ]] && [ -z "$SNAP_ARG" ]; then
        SNAP_ARG="$1"; shift
      else
        die "unexpected argument: $1 (try --help)"
      fi
      ;;
  esac
done

if [ "$(id -u)" -ne 0 ]; then
  exec sudo -- "$0" "$@"
fi

ROOT_FSTYPE="$(findmnt -no FSTYPE / 2>/dev/null || true)"
if [ "$ROOT_FSTYPE" != "overlay" ]; then
  die "this must be run while booted into a snapshot, not the normal system (root filesystem is '$ROOT_FSTYPE'). Reboot, choose 'Arch Linux snapshots' in GRUB, boot the snapshot you want, then run rollback.sh again."
fi

CMDLINE="$(cat /proc/cmdline)"
ROOT_MAPPER=""
for tok in $CMDLINE; do
  case "$tok" in
    root=*) ROOT_MAPPER="${tok#root=}" ;;
  esac
done
if [ -z "$ROOT_MAPPER" ] || [ ! -b "$ROOT_MAPPER" ]; then
  if [ -b /dev/mapper/cryptroot ]; then
    ROOT_MAPPER="/dev/mapper/cryptroot"
  else
    die "could not determine underlying root block device (looked for root= in /proc/cmdline and /dev/mapper/cryptroot)"
  fi
fi

if [ -z "$SNAP_ARG" ]; then
  if [[ "$CMDLINE" =~ subvol=\"?@snapshots/([0-9]+)/snapshot\"? ]]; then
    SNAP_ARG="${BASH_REMATCH[1]}"
  fi
fi

MNT="$(mktemp -d /run/yoga-rollback.XXXXXX)"
cleanup() {
  if mountpoint -q "$MNT" 2>/dev/null; then
    umount "$MNT" 2>/dev/null || true
  fi
  rmdir "$MNT" 2>/dev/null || true
}
trap cleanup EXIT

log "Mounting top-level Btrfs volume from $ROOT_MAPPER at $MNT"
mount "$ROOT_MAPPER" "$MNT" || die "failed to mount $ROOT_MAPPER"

if [ -z "$SNAP_ARG" ]; then
  mapfile -t snaps < <(
    for d in "$MNT"/@snapshots/*/snapshot; do
      [ -d "$d" ] || continue
      n="$(basename "$(dirname "$d")")"
      [[ "$n" =~ ^[0-9]+$ ]] && printf '%s\n' "$n"
    done | sort -n
  )
  [ "${#snaps[@]}" -gt 0 ] || die "no snapshots found under @snapshots"
  echo "Available snapshots:"
  for i in "${!snaps[@]}"; do
    n="${snaps[$i]}"
    desc=""
    info="$MNT/@snapshots/$n/info.xml"
    if [ -r "$info" ]; then
      desc="$(sed -n 's:.*<description>\(.*\)</description>.*:\1:p' "$info" | head -n1)"
    fi
    printf '  [%d] snapshot %s %s\n' "$((i + 1))" "$n" "$desc"
  done
  read -r -p "Select snapshot number to roll back to: " SNAP_ARG
  [[ "$SNAP_ARG" =~ ^[0-9]+$ ]] || die "invalid snapshot number: $SNAP_ARG"
fi

SNAP_DIR="$MNT/@snapshots/$SNAP_ARG/snapshot"
[ -d "$SNAP_DIR" ] || die "snapshot $SNAP_ARG not found at $SNAP_DIR"
[ -d "$MNT/@" ] || die "current root subvolume $MNT/@ not found"

desc=""
if [ -r "$MNT/@snapshots/$SNAP_ARG/info.xml" ]; then
  desc="$(sed -n 's:.*<description>\(.*\)</description>.*:\1:p' "$MNT/@snapshots/$SNAP_ARG/info.xml" | head -n1)"
fi
log "Selected snapshot #$SNAP_ARG${desc:+ ($desc)}"

if [ "$ASSUME_YES" -ne 1 ]; then
  echo
  echo "This will replace the current root subvolume @ with snapshot #$SNAP_ARG."
  echo "The current @ will be kept as @.broken-<timestamp>."
  read -r -p "Type ROLLBACK to continue: " confirm
  [ "$confirm" = "ROLLBACK" ] || die "aborted"
fi

TS="$(date +%Y%m%d-%H%M%S)"
OLD="@.broken-$TS"
log "Moving current @ to $OLD"
mv "$MNT/@" "$MNT/$OLD"

log "Creating read-write root @ from snapshot #$SNAP_ARG"
if ! btrfs subvolume snapshot "$SNAP_DIR" "$MNT/@"; then
  log "snapshot creation failed; restoring previous root"
  mv "$MNT/$OLD" "$MNT/@" 2>/dev/null || true
  die "rollback failed; previous root restored (if not, move $MNT/$OLD back to $MNT/@ manually)"
fi

sync
umount "$MNT"
rmdir "$MNT" 2>/dev/null || true
trap - EXIT

log "Rollback complete: new @ is a read-write snapshot of snapshot #$SNAP_ARG."
log "Old root kept as @.broken-$TS inside the top-level Btrfs volume."
log "Reboot and choose the normal Arch Linux GRUB entry."
if [ "$REBOOT" -eq 1 ]; then
  log "Rebooting..."
  systemctl reboot || reboot
fi
