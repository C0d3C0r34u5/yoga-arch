# yoga-arch

Personal **Arch Linux** system for a **Lenovo Yoga Pro 14 ASP9**
(Ryzen AI 9 365 / Radeon 880M / 32 GB RAM / 1 TB NVMe, LUKS), designed to be
installed from the Arch Linux live ISO using the files in this repo.

Goals:

- Minimal GNOME desktop (no full GNOME app suite bloat)
- LUKS2 + Btrfs with Snapper/snap-pac rollback
- System-wide light/dark + wallpaper-accent theming (GTK3/4, Qt5/6, Flatpaks)
- Podman + Distrobox
- OpenCode CLI + AI workloads kept in Distrobox/Podman containers
- Reproducible, scripted install from the Arch ISO

## Status

Installer + post-install setup work and have been tested end-to-end in QEMU/KVM
(Arch ISO 2026.12.01, UEFI):

- UEFI GPT: 1 GiB EFI System Partition + LUKS2 container (Argon2id)
- Btrfs subvolumes (`@`, `@home`, `@snapshots`, `@var_log`, `@var_cache_pacman`)
- Minimal GNOME (curated package list, not the full `gnome` group), GDM, Ptyxis,
  GNOME Settings, GNOME Software + Flatpak, Neovim/LazyVim, Podman, Distrobox,
  `git`, GitHub CLI, OpenSSH, NetworkManager, Bluetooth stack
- **AUR helper `paru`** (`paru-bin`) + **Google Chrome**
  (`google-chrome` AUR package, command `google-chrome-stable`)
- **Colored bash prompt with Nerd Font icons** (`/etc/bash/yoga-prompt.bash`,
  profile.d hook, loaded from `.bashrc`); `eza` installed and `ls` aliased to
  `eza --icons=auto --group-directories-first`, so `ls`, `ls -a`, `ls -la` show
  folder/file/document icons
- **Laptop helpers:** `power-profiles-daemon` (power modes) + `fwupd`
  (firmware updates); admin user added to `wheel`, `video`, and `render` groups
  for GPU/container device access
- **Menu editor:** `alacarte` to hide/show application launcher entries in the
  GNOME app grid / ArcMenu
- **Ptyxis icon:** uses the upstream/Fedora dark terminal icon (overrides Arch
  ptyxis package's older green icon) via `files/rootfs/usr/share/icons/...`
- **Firewall:** **UFW** + **GUFW** GUI (`gufw`), default deny incoming / allow
  outgoing, ufw.service enabled
- **Media/codecs out of the box:** full GStreamer stack (`base/good/bad/ugly`,
  `gst-libav`, VA plugin, PipeWire plugin, OpenH264), FFmpeg, DVD CSS
  (`libdvdcss`), **Showtime** video player + **mpv**, VA-API via Mesa
  (`vulkan-radeon`, `libva-utils`, `vulkan-tools`), image loaders for
  WebP/HEIF/AVIF/JXL/RAW + `imagemagick`/`python-pillow`
- **Plymouth graphical LUKS passphrase prompt** on boot (plus console fallback)
- **GRUB UEFI** with normal NVRAM entry + removable fallback
  (`/boot/EFI/BOOT/BOOTX64.EFI`)
- **System-wide theming** ported from yoga-silverblue: `wallpaper-theme-sync`
  service (GTK3/4, Qt5/6, accent-colored folders, Flatpak overrides),
  `adw-gtk-theme`, Qt5ct/Qt6ct, Ptyxis Nerd Font default, Nerd Font installed.
  Uses **Papirus-Dark** (`papirus-icon-theme` in `extra`) with an auto-generated
  user overlay theme `Wallpaper-Papirus-<accent>-v2` that recolors folders to
  the wallpaper accent (blue/teal/green/yellow/orange/red/pink/purple→violet/
  slate→bluegrey); falls back to Adwaita-generated folders if Papirus is absent
- **GNOME extensions** enabled system-wide (AppIndicator, ArcMenu, Caffeine,
  Dash to Panel, GSConnect) with GSConnect schema/D-Bus/desktop integration
- **OpenCode `v2.6.6`** pinned (`/usr/bin/opencode`), **JetBrainsMono Nerd Font
  `v3.5.1`**, LazyVim starter in `/etc/skel` + user `~/.config/nvim`
- **Flathub** remote + **Extension Manager** preinstalled on first boot via
  `flatpak-preinstall.service`
- **Snapper** root config + `snap-pac` automatic pre/post pacman snapshots +
  `grub-btrfs` bootable snapshot menu entries + `grub-btrfs-overlayfs` initramfs
  hook (verified: package install created pre/post snapshots; booted a snapshot
  from GRUB via overlayfs; completed a permanent manual rollback and verified
  the restored root is read-write and persistent)
- **AI helper `yoga-ai`** (`/usr/bin/yoga-ai`, source `scripts/ai-helper.sh`,
  docs `docs/AI.md`): Distrobox `ai` toolbox and Podman Ollama container with
  AMD GPU passthrough when `/dev/kfd` + `/dev/dri` exist (CPU fallback tested in
  QEMU)
- Admin user in `wheel` with sudo; root locked; repo copied to `~/yoga-arch`

Verified in QEMU: graphical LUKS prompt -> GDM -> GNOME desktop with all
extensions/theming loaded, OpenCode/gh/nvim/font present, Extension Manager
installed by first-boot service, snap-pac/grub-btrfs working.

Not yet included: Secure Boot signing (Secure Boot currently off). AI/local-LLM
stacks run in Distrobox/Podman containers via `yoga-ai` rather than on the host.

## Layout

```
docs/PLAN.md                 # architecture, decisions and test notes
docs/COMMANDS.md             # terminal cheat sheet (updates, rollback, etc.)
docs/AI.md                   # yoga-ai helper usage (Distrobox/Podman/Ollama)
packages/pacman-minimal.txt  # curated package list
config/apps.conf             # pinned OpenCode & Nerd Font versions/checksums
scripts/install.sh           # installer run from the Arch live ISO
scripts/post-install.sh      # theming, extensions, apps, AUR, Snapper/Flatpak setup
scripts/ai-helper.sh         # yoga-ai helper -> /usr/bin/yoga-ai
scripts/rollback.sh          # snapshot rollback helper -> /usr/bin/rollback.sh
files/rootfs/                # files installed into / (theming, prompt, configs)
files/skel/                  # LazyVim starter -> /etc/skel
```

## Installing from the Arch ISO

Boot the Arch Linux live ISO in **UEFI mode**, connect to the network, then:

```bash
pacman -Sy --needed git
git clone https://github.com/C0d3C0r34u5/yoga-arch.git ~/yoga-arch
cd ~/yoga-arch
sudo ./scripts/install.sh
# or preselect the disk / hostname / username:
sudo ./scripts/install.sh --disk /dev/nvme0n1 --hostname yoga --username brett
```

If `--disk` is omitted, the installer lists all detected disks with size, model,
transport and hotplug/removable flag and asks you to choose one by number. It
then asks for the LUKS passphrase and user password (hidden input, confirmed
twice), and requires typing `ERASE` to confirm wiping the chosen disk (unless
`--yes`). It erases only the selected disk. Reboot and remove the install media;
you will get a graphical Plymouth prompt for the LUKS passphrase, then GDM login.

Optional flags: `--disk DEV`, `--hostname NAME`, `--username NAME`,
`--timezone Europe/London`, `--yes`.

Post-install runs automatically at the end of the installer (theming, extensions,
OpenCode, Nerd Font, paru + Google Chrome from AUR, yoga-ai helper,
rollback.sh helper, colored prompt, Flatpak/Extension Manager preinstall,
Snapper/grub-btrfs).
It can be re-run later as root with:
`sudo ~/yoga-arch/scripts/post-install.sh --user brett`.

This repo is public and contains no secrets/credentials.

## Project memory

For OpenCode/AI agents, `AGENTS.md` contains the full project context and a
fresh-session quick reference; `docs/COMMANDS.md` is the human command cheat
sheet and `docs/AI.md` documents `yoga-ai`. When you clone/pull this repo on the
new laptop, start OpenCode in `~/yoga-arch`.

## Updates and maintenance

```bash
sudo pacman -Syu          # update packages (snap-pac takes pre/post snapshots)
systemctl reboot
```

See [`docs/COMMANDS.md`](docs/COMMANDS.md) for updates, Chrome/paru, snapshot
rollback, Flatpak, prompt, OpenCode/theming, and
[`docs/AI.md`](docs/AI.md) for `yoga-ai`.
