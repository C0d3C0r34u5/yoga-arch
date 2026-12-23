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
On boot, choose **Arch Linux snapshots** in GRUB to boot a snapshot (read-only
overlay); after booting a snapshot you can roll back with `sudo snapper rollback`.
Regenerate GRUB manually if needed:

```bash
sudo grub-mkconfig -o /boot/grub/grub.cfg
```

## Desktop / theming

```bash
systemctl --user status wallpaper-theme-sync
wallpaper-theme-sync --status      # current accent/theme state
wallpaper-theme-sync --once        # re-apply once
```

The service watches GNOME light/dark mode and wallpaper and updates GTK3/GTK4,
Qt5/Qt6, folder/Files icons, Flatpak overrides, and Ptyxis defaults.

GNOME extensions (system-wide): AppIndicator, ArcMenu, Caffeine, Dash to Panel,
GSConnect (configure via Extension Manager or GSConnect preferences).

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
