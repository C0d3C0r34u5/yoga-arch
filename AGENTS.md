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

## Fresh-session quick reference (installed laptop)

If OpenCode is started on the installed laptop, read this file, `README.md`,
`docs/COMMANDS.md`, and `docs/AI.md`. The repo is copied to
`~/yoga-arch` by the installer.

- **Install (from Arch ISO, UEFI, network):**
  ```bash
  pacman -Sy --needed git
  git clone https://github.com/C0d3C0r34u5/yoga-arch.git ~/yoga-arch
  cd ~/yoga-arch
  sudo ./scripts/install.sh
  ```
  Prompts: pick disk (or `--disk /dev/nvme0n1`), type `ERASE`, LUKS passphrase
  twice, user password twice. Optional flags `--hostname`, `--username`,
  `--timezone`. Post-install runs automatically inside arch-chroot.
- **Passwords:** LUKS passphrase is prompted first; user password later; root
  is locked and sudo uses the user password. Never commit secrets.
- **Normal use:** `sudo pacman -Syu` (snap-pac snapshots automatically),
  reboot; GNOME Software/Flatpak; `paru -Syu` (AUR Chrome updates);
  `powerprofilesctl`, `fwupdmgr`, `gufw`/`ufw`; Showtime/mpv playback;
  `opencode`, `nvim`.
- **Helpers in `/usr/bin`:** `yoga-ai` (see `docs/AI.md`), `rollback.sh`
  (snapshot rollback; must be run booted into a GRUB snapshot; tests/refuses on
  normal boot). `paru` in `/usr/bin`, Chrome launcher
  `/usr/bin/google-chrome-stable`.
- **Re-run config after `git pull`:** `sudo ~/yoga-arch/scripts/post-install.sh --user brett`.
  Package-list changes (`packages/pacman-minimal.txt`) are only applied by a
  fresh installer run or manual `sudo pacman -S ...`; post-install does not
  install pacman packages beyond its pinned/AUR steps.
- **Snapshot rollback:** GRUB -> `Arch Linux snapshots` -> date submenu ->
  `vmlinuz-linux & initramfs-linux.img`; log in, run `rollback.sh`, reboot
  normal Arch entry. Manual equivalent in `docs/COMMANDS.md`.
- **Firewall:** UFW enabled default deny incoming/allow outgoing. SSH is
  installed but blocked until `sudo ufw allow ssh` or a GUFW rule.
- **VM testing notes:** in QEMU power-profiles-daemon only shows balanced +
  power-saver (no real CPU power hardware); virt-manager UEFI needs Secure Boot
  **off** (`OVMF_CODE_4M.qcow2`) for unsigned Arch ISO.
- **Known pending:** bare-metal hardware validation on the Lenovo Yoga Pro 14
  ASP9 (Wi-Fi/Bluetooth, suspend, audio, VA-API, GPU containers, firmware
  updates); Secure Boot signing deferred (currently off).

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

Installer + post-install are built and **tested end-to-end in QEMU/KVM** with
Arch ISO 2026.12.01/UEFI (latest full install/rollback test was `arch-test9`,
which verified paru/Chrome, yoga-ai, prompt, snapshot boot + rollback.sh; UFW,
power-profiles/fwupd, and the expanded media/codecs package list were added
after that QEMU run and still need a fresh QEMU/hardware pass):

- `scripts/install.sh`:
  - optional interactive disk picker (lists disks with model/size/transport/
    hotplug, filters loop/sr/zram/ram/fd + read-only ISO); `--disk DEV` skips it
  - GPT: 1 GiB EFI + LUKS2 (Argon2id) -> Btrfs subvolumes `@`, `@home`,
    `@snapshots`, `@var_log`, `@var_cache_pacman`
  - minimal GNOME packages from `packages/pacman-minimal.txt` (not full gnome group)
  - GRUB UEFI (`--bootloader-id=GRUB` + `--removable` fallback)
  - Plymouth graphical LUKS passphrase prompt (`plymouth` hook + `splash`)
  - user in `wheel,video,render` with sudo, root locked; NetworkManager/gdm/
    sshd/timesyncd/fstrim enabled; post-install also `usermod -aG video,render`
  - copies repo to `/home/<user>/yoga-arch`; runs `scripts/post-install.sh` in chroot
  - QEMU tests use env `YOGA_LUKS_PASSPHRASE` / `YOGA_USER_PASSWORD` (never commit)
- `scripts/post-install.sh` (also re-runnable on installed system):
  - installs `files/rootfs/` (tar with forced owner 0:0 + readable perms) and
    `files/skel/`; copies LazyVim starter to `/etc/skel` and user `~/.config/nvim`
    with correct user ownership
  - pinned OpenCode `v2.6.6` (`/usr/bin/opencode`) and JetBrainsMono Nerd Font
    `v3.5.1` from `config/apps.conf` (SHA256 verified)
  - rootfs includes ported theming service (`wallpaper-theme-sync`), Ptyxis dconf
    font, 5 GNOME extensions (AppIndicator, ArcMenu, Caffeine, Dash to Panel,
    GSConnect + fixed system paths/schema/D-Bus/desktop/icons/firewalld),
    dconf profile `user-db:user + system-db:local`, Flathub remote file and
    first-boot `flatpak-preinstall.service` for ExtensionManager
  - Snapper root config (`/etc/snapper/configs/root`), `/etc/conf.d/snapper`
    `SNAPPER_CONFIGS="root"`, `snap-pac` pre/post hooks, `grub-btrfsd`/cleanup
    timers, GRUB refresh
- Verified in QEMU: Plymouth prompt -> GDM -> GNOME desktop all extensions loaded
  (Dash to Panel + ArcMenu visible; theming gtk-theme `adw-gtk3`, icon theme
  `Wallpaper-Folders-blue-v2`, accent blue; GSConnect daemon running), `opencode
  v2.6.6` works, Extension Manager installed by first-boot service, snap-pac
  created pre/post snapshots on pacman install, `grub-mkconfig` found snapshots.
- **Papirus icon theme:** `papirus-icon-theme` added to `packages/pacman-minimal.txt`.
  `wallpaper-theme-sync` now prefers Papirus-Dark when installed and builds a
  user overlay theme `~/.local/share/icons/Wallpaper-Papirus-<accent>-v2`
  inheriting `Papirus-Dark`; it symlinks all folder/user folder aliases from
  each `*/places` size dir to the accent-mapped Papirus color
  (`PAPIRUS_COLOR_MAP`: blue, teal, green, yellow, orange, red, pink, purple→violet,
  slate→bluegrey) without modifying root-owned `/usr/share/icons`. Falls back to
  the Adwaita-generated `Wallpaper-Folders-<accent>-v2` when Papirus absent.
  Verified on Fedora dev host: icon-theme switched to
  `Wallpaper-Papirus-orange-v2`, GTK lookup for folder/folder-documents/user-home
  resolves into overlay symlinks; app icons inherit from Papirus-Dark. The
  overlay also overrides `org.gnome.Ptyxis.svg`/`-symbolic.svg` in each `*/apps`
  dir with the Fedora dark Ptyxis icon from `/usr/share/icons/hicolor/...` so
  Papirus's own terminal icon does not replace it.
- **Ptyxis icon:** Arch `ptyxis 50.1` package ships an older green leaf icon;
  Fedora 45 ptyxis ships the newer dark terminal (`>_`) icon. The repo carries
  Fedora's `org.gnome.Ptyxis.svg` + `org.gnome.Ptyxis-symbolic.svg` under
  `files/rootfs/usr/share/icons/hicolor/{scalable,symbolic}/apps/`, which
  post-install copies over `/usr/share/icons/hicolor` and refreshes with
  `gtk-update-icon-cache`. (Source file hashes: scalable
  `7d740c12023a50e2ef19779b64f8c0f6effee59c89caccdcf092e5ec17545c92`.)
- **Media/codecs:** packages `gstreamer`, `gst-plugins-{base,good,bad,ugly}`,
  `gst-libav`, `gst-plugin-va`, `gst-plugin-pipewire`, `openh264`, `ffmpeg`,
  `libdvdread`, `libdvdcss`, `showtime`, `mpv`; image loaders `gdk-pixbuf2`,
  `webp-pixbuf-loader`, `libwebp`, `libraw`, `imagemagick`, `libheif`,
  `libavif`, `libjxl`; `libva-utils`, `vulkan-tools` for `vainfo`/`vulkaninfo`.
- **Menu editor:** `alacarte` included for hiding/unhiding application
  launchers in the GNOME app grid / ArcMenu (writes reversible user overrides
  in `~/.local/share/applications/`).
- **Firewall:** packages `ufw` + `gufw` (GUI). Post-install sets `ufw default
  deny incoming`, `ufw default allow outgoing`, runs `ufw --force enable`,
  ensures `/etc/ufw/ufw.conf` `ENABLED=yes`, enables `ufw.service`. SSH is
  installed but blocked inbound by default until `ufw allow ssh`.
- **Laptop extras:** packages `power-profiles-daemon` and `fwupd`; post-install
  enables `power-profiles-daemon.service`, `fwupd.service`,
  `fwupd-refresh.timer`; user in `video,render` groups for `/dev/kfd` +
  `/dev/dri` / container GPU access (groups created if absent before useradd).
- **AUR / Chrome:** post-install bootstraps `paru-bin` from AUR as the user
  (`git clone`, `makepkg --noconfirm --nodeps`, `pacman -U`) and installs AUR
  `google-chrome` (package name; launcher `/usr/bin/google-chrome-stable`) with
  `paru -S --noconfirm --needed google-chrome` as the user. A temporary
  `/etc/sudoers.d/99-yoga-postinstall` grants NOPASSWD during paru and is
  removed by trap; first attempt hung because the temporary rule only allowed
  `/usr/bin/pacman` and paru's `sudo -v` waited on a background tty.
- **AI helper:** `scripts/ai-helper.sh` installed to `/usr/bin/yoga-ai`;
  docs in `docs/AI.md`. Commands: `status`, `toolbox` (Distrobox, default
  `docker.io/ubuntu:24.04`, `--rocm` = `docker.io/rocm/dev-ubuntu-24.04:latest`,
  `--image`, `--name`, `--recreate`, `-- CMD`), `ollama start|run|pull|status|logs|stop|rm`
  (Podman `docker.io/ollama/ollama:latest`, volume `yoga-ollama-data`, port
  127.0.0.1:11434). GPU flags `--device /dev/kfd --device /dev/dri
  --group-add keep-groups` only when those devices exist; CPU fallback tested
  in QEMU (toolbox created + ran command; Ollama start pulled image and API
  responded).
- **Colored prompt + ls icons:** `files/rootfs/etc/bash/yoga-prompt.bash` +
  `/etc/profile.d/yoga-prompt.sh`; post-install appends a source line to
  `/etc/skel/.bashrc` and user's `~/.bashrc`. Uses literal UTF-8 Nerd Font
  glyphs (not `$'\uf303'`, which produced literal text under non-UTF-8 locale/
  SSH test). `eza` is in package list; interactive bash aliases `ls`/`ll`/`la`/`l`
  to `eza --icons=auto --group-directories-first --color=auto` so `ls -a` /
  `ls -la` show folder/file/document icons (GNU ls lacks icons).
- **Snapshot boot/rollback:** initramfs HOOKS include `grub-btrfs-overlayfs`
  (end of array, after fsck). Snapper snapshots are read-only (`ro=true`).
  GRUB snapshot menu is nested: `Arch Linux snapshots` -> date submenu ->
  `vmlinuz-linux & initramfs-linux.img` (header row first is a dummy echo entry;
  press Down to the date, Enter, Down to kernel, Enter). Booted snapshot is
  overlayfs (read-only lower snapshot + tmpfs upper; root shows `overlay rw`
  but changes are ephemeral; `snapper list` fails because root isn't btrfs).
  Permanent rollback tested: mount `/dev/mapper/cryptroot` at `/mnt`, move
  `/mnt/@` to `/mnt/@.broken-<ts>`, `btrfs subvolume snapshot
  /mnt/@snapshots/N/snapshot /mnt/@`, unmount, reboot; verify normal boot,
  marker absent persistently, root btrfs rw (`subvol=/@`), `btrfs property get
  /mnt/@ ro` = false; delete `@.broken-*` afterwards.
- **`rollback.sh` helper:** `scripts/rollback.sh` installed to
  `/usr/bin/rollback.sh` (in PATH). Must run while booted into snapshot overlay
  (refuses otherwise); auto-detects snapshot number from `/proc/cmdline`
  (`subvol="@snapshots/N/snapshot"`) or prompts from available snapshots or
  accepts `N`; confirms typing `ROLLBACK` (or `--yes`; `--reboot` available);
  mounts top-level root device (from last `root=` in cmdline or
  `/dev/mapper/cryptroot`), moves `@` to `@.broken-<ts>`, creates writable
  snapshot from `@snapshots/N/snapshot` as `@`, sync/unmount; keeps old root.
  Also re-execs itself via sudo when run as normal user. QEMU tested: booted
  snapshot, ran rollback.sh, rebooted normal entry with marker absent and root
  rw; also tested refusal on normal boot.
- **Firewall:** packages `ufw` + `gufw`; post-install sets deny incoming/allow
  outgoing, enables UFW and `/etc/ufw/ufw.conf` `ENABLED=yes`; SSH blocked
  inbound until allowed.
- **Power/firmware:** `power-profiles-daemon` + `fwupd` packages/services;
  `powerprofilesctl`, `fwupdmgr` documented in `docs/COMMANDS.md`.
- **Media/codecs:** full GStreamer stack + libav/VA/PipeWire/OpenH264, FFmpeg,
  DVD CSS, Showtime + mpv, WebP/HEIF/AVIF/JXL/RAW image loaders, ImageMagick/
  Pillow, libva-utils/vulkan-tools. `packages/pacman-minimal.txt` is the source
  of truth for fresh installs; existing installs need manual pacman for newly
  added packages.
- Not yet decided: Secure Boot signing (Secure Boot off). Hardware tests on the
  laptop still pending.
- Dev test artifacts cleaned; only the Arch ISO + extracted kernel/initrd remain
  in ignored `build/` for future tests.

## Repo layout

```
docs/PLAN.md                  # design/plan/decisions
docs/COMMANDS.md              # command cheat sheet
packages/pacman-minimal.txt   # curated minimal GNOME package list
config/apps.conf              # pinned OpenCode/Nerd Font versions+sha256
scripts/install.sh            # installer run from Arch live ISO
scripts/post-install.sh       # theming/extensions/apps/Snapper setup
files/rootfs/                 # files installed to / (theming, extensions, dconf, services)
files/skel/                   # LazyVim starter -> /etc/skel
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


## Arch-specific gotchas discovered

- **Do not `cp -a` repo rootfs to `/`**: it copies the repo owner onto `/`,
  `/etc`, `/usr` (breaks systemd-tmpfiles, sudo/setuid, etc). Use
  `tar -C files/rootfs --owner=0 --group=0 --numeric-owner -cf - . | tar -C / --numeric-owner -xpf -`.
  Keep repo files world-readable (644/755); files mode 600 caused GNOME Shell
  extension metadata Permission denied.
- **Arch `/` mode is 0555 root:root** via `/usr/lib/tmpfiles.d/root.conf`; leave it.
- **`/etc/conf.d/snapper`** ships `SNAPPER_CONFIGS=""`; must set `"root"` so
  `snap-pac` hooks snapshot; `snapperd` D-Bus service is static/activated and
  caches configs until restart. Snapper config template lives at
  `/usr/share/snapper/config-templates/default` (not `/etc/snapper/...`).
- **Extension deps**: `gnome-menus` provides GMenu typelib for ArcMenu;
  `evolution-data-server` provides libecal for gnome-shell calendar-server.
- **Plymouth graphical LUKS prompt**: include `plymouth` hook after `udev` in
  HOOKS and `splash` in `GRUB_CMDLINE_LINUX_DEFAULT`.
- **UEFI VM/NVRAM**: run `grub-install ... --removable` as well as normal so
  fresh/empty OVMF vars still boot via `/boot/EFI/BOOT/BOOTX64.EFI`.
- **QEMU test recipe**: extract `arch/boot/x86_64/{vmlinuz-linux,initramfs-linux.img}`
  from Arch ISO, boot with `-kernel/-initrd -append "archisobasedir=arch
  archisosearchuuid=2026-12-01-16-10-24-00 console=tty0 console=ttyS0,115200"`,
  attach ISO as virtio-blk readonly (sr0 wasn't detected), serial socket + monitor
  socket (`sendkey`/`screendump`); for installed boot use OVMF_CODE/VARS pflash
  + hostfwd for SSH. Test creds only in QEMU, never repo.
