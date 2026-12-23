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

### Permanent rollback ("Arch way")

While booted into the snapshot you want to restore, make a writable snapshot of
it as the new `@` root subvolume:

```bash
sudo mkdir -p /mnt
sudo mount /dev/mapper/cryptroot /mnt
sudo mv /mnt/@ "/mnt/@.broken-$(date +%s)"
sudo btrfs subvolume snapshot /mnt/@snapshots/<N>/snapshot /mnt/@
sync
sudo umount /mnt
sudo reboot
```

Replace `<N>` with the snapshot number (e.g. `1`; see `snapper list` or
`/.snapshots/<N>/info.xml`). After reboot, boot the normal **Arch Linux** entry:
the new `@` is read-write (`findmnt /` shows `btrfs rw ... subvol=/@` and
`btrfs property get /mnt/@ ro` is `false`). Delete the old `@.broken-*`
subvolume once you are happy:

```bash
sudo mount /dev/mapper/cryptroot /mnt
sudo btrfs subvolume delete /mnt/@.broken-*
sudo umount /mnt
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

## Terminal prompt

Bash loads a colored prompt with Nerd Font icons from
`/etc/bash/yoga-prompt.bash` via `~/.bashrc` and `/etc/profile.d/yoga-prompt.sh`.
Ptyxis uses `JetBrainsMono Nerd Font Mono` by default so icons render. Other
terminals need a Nerd Font selected. Test/preview:

```bash
bash -ic 'printf "%s\n" "${PS1@P}"'
```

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
