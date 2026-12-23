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

Base installer works and has been tested end-to-end in QEMU/KVM:

- UEFI GPT: 1 GiB EFI System Partition + LUKS2 container (Argon2id)
- Btrfs subvolumes (`@`, `@home`, `@snapshots`, `@var_log`, `@var_cache_pacman`)
- Minimal GNOME (curated packages, not the full `gnome` group), GDM, Ptyxis,
  GNOME Settings (`gnome-control-center`), GNOME Software + Flatpak
- Plymouth graphical LUKS passphrase prompt on boot (plus console fallback)
- GRUB UEFI (normal NVRAM entry + removable fallback `/boot/EFI/BOOT/BOOTX64.EFI`)
- Podman, Distrobox, GitHub CLI, `git`, OpenSSH, NetworkManager
- Admin user in `wheel` with sudo; root locked; repo copied to `~/yoga-arch`

Post-install configuration (theming daemon, Nerd Font, extensions, OpenCode
pin, Snapper/bootable snapshots, pinned AI containers) is next.

## Layout

```
docs/PLAN.md                 # architecture, decisions and test notes
packages/pacman-minimal.txt  # curated package list
scripts/install.sh           # installer run from the Arch live ISO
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
For automated QEMU tests only, `YOGA_LUKS_PASSPHRASE` and `YOGA_USER_PASSWORD`
may be set instead of interactive prompts (never commit secrets).

This repo is public and contains no secrets/credentials.
