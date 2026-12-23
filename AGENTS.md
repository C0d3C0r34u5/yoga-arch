# AGENTS.md — context for AI coding agents (OpenCode)

> Project memory. Read this first, then `README.md` and `docs/PLAN.md`.

## Project

Personal **Arch Linux** system for a **Lenovo Yoga Pro 14 ASP9**:

- CPU: AMD Ryzen AI 9 365 (Strix Point)
- GPU: Radeon 880M (integrated)
- RAM: 32 GB
- Disk: 1 TB NVMe, LUKS encrypted
- Target desktop: GNOME (Wayland), minimal install
- Public repo: https://github.com/C0d3C0r34u5/yoga-arch
- Local dev checkout: `~/Projects/yoga-arch`

This is an alternative to the existing Fedora Silverblue bootc image
(`~/Projects/yoga-silverblue`, https://github.com/C0d3C0r34u5/yoga-silverblue).
The Fedora system works; this repo explores Arch Linux with the same goals.

## Requirements / goals

- Installable from the Arch Linux live ISO by cloning this public repo and
  running a scripted installer.
- LUKS2 encryption + Btrfs subvolumes; Snapper + snap-pac snapshots/rollback.
- Minimal GNOME: do NOT install the full `gnome` group (which pulls Maps, Music,
  Games, etc.); install only needed packages. Include **Ptyxis** (`ptyxis`) as the
  terminal.
- System-wide theming across GTK3/4, Qt5/6, icon themes, and Flatpaks
  (port `wallpaper-theme-sync` from yoga-silverblue).
- Podman + Distrobox.
- OpenCode CLI pinned/verified; AI/local-LLM stacks run in Distrobox/Podman
  containers rather than bloating host packages.
- No secrets/credentials in repo. Notifications require optional user context.

## User preferences

- Wants to learn; explain commands/concepts in plain language.
- Do not make surprising destructive changes; explain before big changes.
- Test in QEMU/KVM before bare-metal install.
- Repo is public.

## Current status

- Base installer `scripts/install.sh` written and **tested end-to-end in QEMU/KVM**
  with Arch ISO 2026.12.01:
  - GPT: 1 GiB EFI + LUKS2 (Argon2id) -> Btrfs subvolumes `@`, `@home`,
    `@snapshots`, `@var_log`, `@var_cache_pacman`
  - minimal GNOME packages from `packages/pacman-minimal.txt` (includes
    `gnome-control-center`, `ptyxis`, `plymouth`, `gdm`, GNOME Software,
    Flatpak, podman, distrobox, github-cli, grub-btrfs, snapper, snap-pac)
  - GRUB UEFI (`--bootloader-id=GRUB` + `--removable` fallback)
  - Plymouth graphical LUKS passphrase prompt (`plymouth` hook + `splash`)
  - user in wheel with sudo, root locked, NetworkManager/gdm/sshd/timesyncd/fstrim enabled
  - repo copied to `/home/<user>/yoga-arch`
  - verified: Plymouth LUKS box -> GDM -> GNOME desktop -> SSH login
  - QEMU tests use env `YOGA_LUKS_PASSPHRASE` / `YOGA_USER_PASSWORD` (never commit).
  - `--disk` is optional interactively: omitting it lists detected disks
    (NAME/SIZE/MODEL/TRAN/HOTPLUG, excludes loop/sr/zram/ram/fd and read-only ISO devices) and prompts for a
    numbered choice; `--disk DEV` skips the picker. Non-interactive runs require
    `--disk`.
- Post-install configuration (theming, Nerd Font, extensions, OpenCode pin,
  Snapper/bootable snapshots, AI containers) is NOT built yet — next step.
- Dev test artifacts live in ignored `build/` (Arch ISO, qcow2, screenshots).

## Planned layout

```
docs/PLAN.md                  # design/plan/decisions
packages/pacman-minimal.txt   # draft minimal GNOME package list
scripts/install.sh            # installer run from Arch live ISO (planned)
scripts/post-install.sh       # desktop/theming/dev setup (planned)
configs/                      # dconf, systemd units, theming files (planned)
```

## Decisions so far

- Distribution: Arch Linux (rolling; newest kernel/Mesa for Strix Point/880M).
- Rollback model: Btrfs snapshots + Snapper/snap-pac (+ bootable snapshots via
  grub-btrfs or limine-snapper-sync) rather than bootc/immutable.
- Desktop: minimal GNOME, not the full `gnome` group; add selected apps only.
- Disk: LUKS2 + Btrfs subvolumes (@, @home, @snapshots, @var_log, etc.);
  systemd-boot or GRUB (decide when testing snapshots/rollback).
- Theming: port the verified wallpaper-accent / GTK / Qt / Flatpak theming
  service from yoga-silverblue; install adw-gtk3, qt5ct, qt6ct, Nerd Font.
- Dev/AI: podman, distrobox, pinned opencode binary; AI stacks in containers.
- Test approach: QEMU/KVM VM first (like yoga-silverblue), verify via screenshots
  and/or SSH, then document bare-metal install from Arch ISO.
