# yoga-arch command cheat sheet

Quick terminal commands for the installed Arch system. Run from a terminal.

## Update the system

```bash
sudo pacman -Syu          # snap-pac automatically creates pre/post snapshots
systemctl reboot
```

Install/remove packages (also snapshotted by snap-pac):

```bash
sudo pacman -S package
sudo pacman -Rns package
```

AUR helper (`paru`/`paru-bin`) and Google Chrome (AUR package `google-chrome`,
command `google-chrome-stable`):

```bash
paru --version
google-chrome-stable --version
paru -Syu                  # update official + AUR packages
paru -S google-chrome      # update/reinstall Chrome from AUR
```

Flatpaks update through GNOME Software or:

```bash
flatpak update
flatpak list
```

## Snapshots and rollback

```bash
snapper list                        # show snapshots
sudo snapper create -d "before change"
sudo snapper list-configs
```

`/.snapshots` holds snapshots; `grub-btrfsd` updates the GRUB menu automatically.
Snapper snapshots are read-only (`btrfs property get ... ro` = `true`).
Regenerate GRUB manually if needed:

```bash
sudo grub-mkconfig -o /boot/grub/grub.cfg
```

### Boot a snapshot (test / ephemeral)

In GRUB choose **Arch Linux snapshots** → snapshot date → **vmlinuz-linux &
initramfs-linux.img**. Because `grub-btrfs-overlayfs` is in the initramfs, the
snapshot boots via OverlayFS: root looks `rw` but changes live in RAM and are
lost on reboot; the snapshot itself is untouched. Enter your LUKS passphrase
and log in as usual if you need to inspect the old state or perform a rollback.

### Permanent rollback (script)

Boot the snapshot you want from GRUB (**Arch Linux snapshots** → date →
kernel/initramfs entry), then run:

```bash
rollback.sh
```

`rollback.sh` is installed in `/usr/bin` (source: `scripts/rollback.sh`). It:

1. Checks that you are booted into a snapshot (OverlayFS root).
2. Detects the booted snapshot number from `/proc/cmdline` (or asks you to pick
   from the list if it cannot detect it; you can also pass a number:
   `rollback.sh 1`).
3. Asks you to type `ROLLBACK` (skip with `--yes`; add `--reboot` to reboot
   automatically).
4. Moves the current `@` to `@.broken-<timestamp>`, creates a read-write Btrfs
   snapshot of `@snapshots/<N>/snapshot` as the new `@`, syncs and unmounts.

Then reboot and choose the normal **Arch Linux** GRUB entry. The restored root
is read-write (`findmnt /` shows `btrfs rw ... subvol=/@`; `btrfs property get
/mnt/@ ro` = `false`). Delete the old `@.broken-*` once happy:

```bash
sudo mount /dev/mapper/cryptroot /mnt
sudo btrfs subvolume delete /mnt/@.broken-*
sudo umount /mnt
```

The manual equivalent if you ever need it:

```bash
sudo mkdir -p /mnt
sudo mount /dev/mapper/cryptroot /mnt
sudo mv /mnt/@ "/mnt/@.broken-$(date +%s)"
sudo btrfs subvolume snapshot /mnt/@snapshots/<N>/snapshot /mnt/@
sync
sudo umount /mnt
sudo reboot
```

## Desktop / theming

```bash
systemctl --user status wallpaper-theme-sync
wallpaper-theme-sync --status      # current accent/theme state
wallpaper-theme-sync --once        # re-apply once
```

The service watches GNOME light/dark mode and wallpaper and updates GTK3/GTK4,
Qt5/Qt6, Flatpak overrides, theming defaults, and an accent-colored folder icon
theme. With Papirus installed it generates
`~/.local/share/icons/Wallpaper-Papirus-<accent>-v1` inheriting `Papirus-Dark`
and recolors folders (blue/teal/green/yellow/orange/red/pink/purple/slate) to
match the wallpaper; without Papirus it falls back to
`Wallpaper-Folders-<accent>-v2` (Adwaita-derived).

GNOME extensions (system-wide): AppIndicator, ArcMenu, Caffeine, Dash to Panel,
GSConnect (configure via Extension Manager or GSConnect preferences).

Ptyxis uses the newer dark terminal icon (`org.gnome.Ptyxis` SVG shipped in
`files/rootfs/usr/share/icons/hicolor/`); re-run post-install (or refresh
`gtk-update-icon-cache /usr/share/icons/hicolor`) after a `git pull` to update
it.

Hide unwanted app launchers in the GNOME app grid / ArcMenu with Alacarte:

```bash
alacarte
```

Untick apps you don't want shown; overrides live in
`~/.local/share/applications/` and are reversible.

## OpenCode / Neovim / AI

```bash
opencode --version
nvim                                # first run downloads LazyVim plugins
```

Re-pin/update OpenCode or Nerd Font: edit `config/apps.conf` in `~/yoga-arch`
then re-run:

```bash
sudo ~/yoga-arch/scripts/post-install.sh --user brett
```

AI/local-LLM stacks are intended for Distrobox/Podman containers, e.g.:

```bash
# example: create a GPU-enabled container (test/verify image tag first)
distrobox create --name ai --image rocm/pytorch:latest \
  --additional-flags "--device /dev/kfd --device /dev/dri --group-add video"
distrobox enter ai
```

## Terminal prompt

Bash loads a colored prompt with Nerd Font icons from
`/etc/bash/yoga-prompt.bash` via `~/.bashrc` and `/etc/profile.d/yoga-prompt.sh`.
Ptyxis uses `JetBrainsMono Nerd Font Mono` by default so icons render. Other
terminals need a Nerd Font selected. `ls` is aliased to `eza` with icons
(`ls`, `ls -a`, `ls -la` show folder/file/document icons; `ll`/`la`/`l` also
work; use `\ls` or `command ls` for GNU ls if needed). Test/preview:

```bash
bash -ic 'printf "%s\n" "${PS1@P}"'
```

## Video / codecs / images

Installed for out-of-box playback: Showtime (GNOME video player), mpv, full
GStreamer plugin stack (base/good/bad/ugly, libav, VA, PipeWire, OpenH264),
FFmpeg, DVD CSS (`libdvdcss`), Mesa VA-API + Vulkan RADV, and image loaders
(WebP/HEIF/AVIF/JXL/RAW).

```bash
showtime video.mp4          # GUI player (or double-click a video)
mpv video.mp4               # CLI player
vainfo                      # check VA-API acceleration
vulkaninfo --summary        # check Vulkan/RADV
ffmpeg -codecs | head
```

## Firewall (UFW / GUFW)

UFW is enabled with default deny incoming / allow outgoing. GUFW is the GUI
front-end (`gufw` from the app grid, or `gufw` in terminal).

```bash
sudo ufw status verbose
sudo ufw allow ssh              # allow incoming SSH if needed (sshd is installed)
sudo ufw allow 8080/tcp
sudo ufw delete allow 8080/tcp
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw disable / sudo ufw enable
sudo systemctl status ufw.service
gufw                            # graphical firewall manager
```

Note: port-published rootless Podman containers listening on `127.0.0.1` are
already localhost-only; exposing a container on `0.0.0.0` would still need a
corresponding UFW rule if you want inbound access from other machines.

## Power profiles and firmware updates

```bash
powerprofilesctl list
powerprofilesctl set balanced        # or power-saver / performance
powerprofilesctl get

fwupdmgr get-devices
fwupdmgr refresh --force
fwupdmgr get-updates
sudo fwupdmgr update
```

GNOME Settings has Power and Firmware pages for the same services. Your user
is in `wheel`, `video`, and `render` groups (log out/in after a change for
group membership in a running session).

## AI helper (`yoga-ai`)

See [`AI.md`](AI.md) for full usage. Quick examples:

```bash
yoga-ai status
yoga-ai toolbox                 # Distrobox "ai" container (Ubuntu 24.04)
yoga-ai toolbox --rocm          # ROCm dev image with AMD GPU passthrough
yoga-ai ollama start            # Podman Ollama on 127.0.0.1:11434
yoga-ai ollama run qwen2.5-coder:7b
```

## GitHub / git

```bash
git --version
gh --version
gh auth login        # only needed if pushing changes from this machine
```

## Re-run post-install setup

```bash
cd ~/yoga-arch
sudo ./scripts/post-install.sh --user brett
```

This re-installs theming/extensions/rootfs files, OpenCode, Nerd Font, Flathub
preinstall config, Snapper config and re-enables services.

## Fresh reinstall from Arch ISO

```bash
pacman -Sy --needed git
git clone https://github.com/C0d3C0r34u5/yoga-arch.git ~/yoga-arch
cd ~/yoga-arch
sudo ./scripts/install.sh            # prompts for disk, LUKS passphrase, user password
```
