# yoga-arch plan

## Target

Lenovo Yoga Pro 14 ASP9 — Ryzen AI 9 365 / Radeon 880M / 32 GB / 1 TB NVMe.
LUKS encryption on the root disk. Secure Boot currently off.

## Base install (from Arch ISO)

1. Boot Arch Linux live ISO, connect network (Wi-Fi via `iwctl`/`nmcli` if needed).
2. Install prerequisites and clone this repo:
   ```bash
   pacman -Sy --needed git
   git clone https://github.com/C0d3C0r34u5/yoga-arch.git ~/yoga-arch
   ```
3. Run the scripted installer (`scripts/install.sh` prompts for a disk choice if
   `--disk` is omitted; tested in QEMU):
   - Partition disk (LUKS2 container + Btrfs inside)
   - Btrfs subvolumes: `@`, `@home`, `@snapshots`, `@var_log`, `@var_cache_pacman`
   - `pacstrap` minimal base + GNOME stack
   - Generate fstab, initramfs (`encrypt` hook + `btrfs`), bootloader
   - Create user, set LUKS/user passwords interactively (never in repo)
   - First-boot setup: Snapper/snap-pac + bootable snapshots, theming,
     extensions, podman/distrobox, opencode, Flatpak remotes/apps

## Test status (QEMU/KVM, Arch ISO 2026.12.01)

Verified end-to-end:
- Install from Arch live ISO via `scripts/install.sh` (packages, LUKS2, Btrfs
  subvolumes, GRUB UEFI, user/sudo, services, repo copy)
- Boot installed disk with LUKS passphrase via **Plymouth graphical prompt**
- GDM login -> minimal GNOME desktop; SSH login; `gnome-control-center`,
  `ptyxis`, `gnome-shell`, `gdm`, `podman`, `distrobox`, `github-cli`,
  `grub-btrfs`, `snapper`, `snap-pac` present/installed
- Removable fallback path boots even with fresh/empty UEFI NVRAM variables
- `grub-btrfs` hook runs at grub-mkconfig (no snapshots yet)

Next: post-install script (Snapper config, theming, extensions, OpenCode,
Nerd Font, Flatpaks, AI containers) and re-test.

## Desktop (minimal GNOME)

Avoid the full `gnome` group. Install a curated minimal set (see
`packages/pacman-minimal.txt`), then add chosen apps/extensions. GNOME Software
+ Flatpak for GUI apps; no Firefox by default if matching yoga-silverblue.
Terminal: **Ptyxis** (`ptyxis`, available in Arch `extra`), matching the Fedora
image and using the Nerd Font/default dconf settings.

## Theming

Port from `yoga-silverblue`:
- `wallpaper-theme-sync` systemd user service (wallpaper accent, GTK3/4 CSS,
  Qt5/6 palettes, folder/Files icons)
- `adw-gtk3`, `qt5ct`, `qt6ct`, Nerd Font (JetBrainsMono)
- Ptyxis font / dconf defaults
- Flatpak overrides (`~/.themes` read-only) and per-app GTK settings

## Dev / AI

- `podman`, `distrobox` (rootless; subuid/subgid configured)
- Pinned OpenCode binary (`/usr/bin/opencode`, SHA256 verified)
- Host media stack: `mesa`, `vulkan-radeon`, `libva-mesa-driver`, `ffmpeg`
- AI/LLM runtimes in Distrobox/Podman containers (ROCm/Ubuntu etc.), with GPU
  device passthrough (`--device /dev/kfd --device /dev/dri`)
- Optional git + GitHub CLI (`gh`)

## Rollback / maintenance

- `snapper` + `snap-pac` pre/post pacman snapshots
- Bootable snapshots via `grub-btrfs` or `limine-snapper-sync`
- Update: `sudo pacman -Syu`, reboot, rollback from snapshot if needed
- Flatpaks update via GNOME Software / `flatpak update`

## Open questions

- systemd-boot vs GRUB/Limine for snapshot boot integration
- Exact minimal GNOME package list
- Whether to build a custom archiso or use official Arch ISO + repo bootstrap
- How much of yoga-silverblue's theming/extension config to port as-is
- Snapshot/rollback test plan in QEMU
