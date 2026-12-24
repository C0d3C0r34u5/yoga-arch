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
- Install from Arch live ISO via `scripts/install.sh` incl. disk picker and
  automatic `scripts/post-install.sh` inside arch-chroot
- Plymouth graphical LUKS prompt -> GDM -> GNOME desktop; SSH login
- All 5 GNOME extensions enabled/loaded (Dash to Panel + ArcMenu visible,
  GSConnect daemon running, no shell errors)
- Theming service active: gtk-theme `adw-gtk3`, icon theme
  `Wallpaper-Folders-blue-v2`, accent blue, Qt configs generated
- OpenCode v2.6.6 works; Nerd Font files + LazyVim starter installed;
  `gh`/`git`/`gnome-control-center`/`ptyxis`/podman/distrobox present
- Flathub remote present; first-boot `flatpak-preinstall.service` installed
  `com.mattjakeman.ExtensionManager`
- **AUR:** `paru-bin 2.2.1` bootstrapped as user; `paru -S google-chrome`
  installed AUR `google-chrome 159.0.8154.112` (`google-chrome-stable --version`
  works); temporary NOPASSWD sudoers rule for the install user removed after
- **Media/codecs:** full GStreamer plugin stack + libav + VA/PipeWire plugins +
  OpenH264 + FFmpeg + DVD CSS + Showtime/mpv; image loaders WebP/HEIF/AVIF/JXL/
  RAW; `vainfo`/`vulkaninfo` included for hardware checks.
- **Menu editor:** `alacarte` included to hide/show app launchers.
- **Firewall:** `ufw` + `gufw` packages; UFW default deny incoming/allow
  outgoing, enabled via service/config; managed in GUI with GUFW or CLI.
- **Laptop packages/groups:** `power-profiles-daemon` + `fwupd` added and
  services enabled (`powerprofilesctl set balanced`, `fwupdmgr update`); user
  groups include `wheel,video,render`.
- **Papirus theming:** `papirus-icon-theme` package; `wallpaper-theme-sync`
  generates `Wallpaper-Papirus-<accent>-v1` overlay inheriting Papirus-Dark
  with accent-colored folders; fallback Adwaita theme `Wallpaper-Folders-*`.
- **Prompt:** colored bash prompt with Nerd Font glyphs loaded from
  `/etc/bash/yoga-prompt.bash` via `.bashrc`/profile.d (verified UTF-8 glyphs);
  `eza` installed and `ls` aliased to eza with folder/file icons for `ls`/`ls -a`/`ls -la`
- **AI helper:** `yoga-ai toolbox -- echo TOOLBOX_OK` created Ubuntu 24.04
  Distrobox `ai` and ran command inside; `yoga-ai ollama start` pulled
  `ollama/ollama:latest`, created Podman container + volume, API reachable at
  `127.0.0.1:11434/api/tags` (CPU fallback in QEMU; GPU flags activate when
  `/dev/kfd` + `/dev/dri` exist)
- **Snapshot boot/rollback:** `snapper create -d baseline`, marker added after;
  GRUB `Arch Linux snapshots` nested menu booted snapshot via overlayfs
  (`rootfs overlay`, marker absent); manual rollback moved `@` aside and created
  writable snapshot from `@snapshots/1/snapshot`; rebooted normal entry:
  marker absent persistently, root `/dev/mapper/cryptroot[/@] btrfs rw`,
  `ro=false`, old broken subvolume deleted
- Removable fallback boots with fresh/empty UEFI NVRAM vars

Next: hardware testing on the laptop (suspend/Wi-Fi/VA-API/GPU containers),
optional Secure Boot signing.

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
