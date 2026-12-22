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

Scaffold repository — installer and configuration are being built and tested in
QEMU before installing on the laptop.

## Layout (planned)

```
docs/PLAN.md                 # architecture and decisions
packages/pacman-minimal.txt  # draft package list
scripts/                     # install/bootstrap and post-install scripts
```

## Installing from the Arch ISO

Boot the Arch Linux live ISO, connect to the network, then clone this repo and
run the installer once it is available:

```bash
pacman -Sy --needed git
git clone https://github.com/C0d3C0r34u5/yoga-arch.git ~/yoga-arch
cd ~/yoga-arch
./scripts/install.sh   # placeholder until installer is built
```

This repo is public and contains no secrets/credentials.
