#!/usr/bin/env bash
# yoga-arch post-install setup. Run as root on the installed system (or from
# install.sh inside arch-chroot). Idempotent-ish; safe to re-run after updates.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APPS_CONF="$REPO_ROOT/config/apps.conf"
USER_NAME=""

usage() {
  cat <<'USAGE'
Usage: sudo ./scripts/post-install.sh --user NAME

Installs/updates:
  - Wallpaper/GTK/Qt/Flatpak theming service and defaults
  - GNOME extensions (AppIndicator, ArcMenu, Caffeine, Dash to Panel, GSConnect)
    system-wide, including GSConnect schema/D-Bus/desktop integration
  - Ptyxis font / dconf defaults; LazyVim starter
  - Pinned OpenCode binary (/usr/bin/opencode) and JetBrainsMono Nerd Font
  - Flathub remote + first-boot Extension Manager preinstall service
  - Snapper config (root, snap-pac) + grub-btrfsd for bootable snapshots
USAGE
}

while [ $# -gt 0 ]; do
  case "$1" in
    --user) USER_NAME="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "error: unknown argument: $1" >&2; exit 1 ;;
  esac
done

[ "$(id -u)" -eq 0 ] || { echo "error: must run as root" >&2; exit 1; }
[ -f "$APPS_CONF" ] || { echo "error: missing $APPS_CONF" >&2; exit 1; }
if [ -z "$USER_NAME" ]; then
  USER_NAME="${SUDO_USER:-}"
  [ -n "$USER_NAME" ] && [ "$USER_NAME" != "root" ] || {
    echo "error: pass --user NAME (admin user to configure)" >&2; exit 1;
  }
fi
id "$USER_NAME" >/dev/null 2>&1 || { echo "error: user not found: $USER_NAME" >&2; exit 1; }
USER_HOME="$(getent passwd "$USER_NAME" | cut -d: -f6)"
USER_GROUP="$(id -gn "$USER_NAME")"
# shellcheck disable=SC1090
source "$APPS_CONF"

log() { echo; echo "==> $*"; }

log "Installing rootfs files (theming, extensions, dconf, Flatpak preinstall, services)"
# Use tar with forced root ownership so system dirs (/ /etc /usr) stay root-owned.
tar -C "$REPO_ROOT/files/rootfs" --owner=0 --group=0 --numeric-owner -cf - . \
  | tar -C / --numeric-owner -xpf -
chmod 0755 /usr/bin/wallpaper-theme-sync
chmod -R u+rwX,go+rX \
  /etc/bash /etc/profile.d \
  /usr/share/gnome-shell/extensions \
  /usr/share/glib-2.0/schemas/org.gnome.Shell.Extensions.GSConnect.gschema.xml \
  /usr/share/dbus-1/services/org.gnome.Shell.Extensions.GSConnect.service \
  /usr/share/applications/org.gnome.Shell.Extensions.GSConnect*.desktop \
  /usr/share/icons/hicolor/scalable/apps/org.gnome.Shell.Extensions.GSConnect*.svg \
  /usr/share/icons/hicolor/scalable/apps/org.gnome.Ptyxis.svg \
  /usr/share/icons/hicolor/symbolic/apps/org.gnome.Ptyxis-symbolic.svg \
  /usr/lib/firewalld/services/gsconnect.xml \
  /usr/lib/systemd/system/flatpak-preinstall.service \
  /etc/dconf /etc/flatpak /etc/environment.d \
  /usr/share/flatpak/preinstall.d

log "Installing LazyVim starter to /etc/skel and $USER_HOME"
install -d /etc/skel
install -d -o "$USER_NAME" -g "$USER_GROUP" "$USER_HOME/.config"
tar -C "$REPO_ROOT/files/skel" --owner=0 --group=0 --numeric-owner -cf - . \
  | tar -C /etc/skel --numeric-owner -xpf -
if [ ! -d "$USER_HOME/.config/nvim" ]; then
  cp -a /etc/skel/.config/nvim "$USER_HOME/.config/nvim"
fi
chown "$USER_NAME:$USER_GROUP" "$USER_HOME/.config"
chown -R "$USER_NAME:$USER_GROUP" "$USER_HOME/.config/nvim"

log "Adding colored prompt with Nerd Font icons to bash"
add_prompt_hook() {
  local file="$1"
  touch "$file"
  if ! grep -q '/etc/bash/yoga-prompt.bash' "$file"; then
    printf '\n# yoga-arch fancy prompt\n[ -r /etc/bash/yoga-prompt.bash ] && . /etc/bash/yoga-prompt.bash\n' >> "$file"
  fi
}
add_prompt_hook /etc/skel/.bashrc
chown root:root /etc/skel/.bashrc
add_prompt_hook "$USER_HOME/.bashrc"
chown "$USER_NAME:$USER_GROUP" "$USER_HOME/.bashrc"

log "Installing OpenCode $OPENCODE_VERSION to /usr/bin/opencode"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
curl -fsSL -o "$TMP/opencode.tar.gz" "$OPENCODE_URL"
echo "$OPENCODE_SHA256  $TMP/opencode.tar.gz" | sha256sum -c -
tar -xzf "$TMP/opencode.tar.gz" -C "$TMP" opencode
install -m 0755 "$TMP/opencode" /usr/bin/opencode
rm -f "$TMP/opencode" "$TMP/opencode.tar.gz"

log "Installing JetBrainsMono Nerd Font $NERD_FONT_VERSION"
mkdir -p "$NERD_FONT_DIR"
curl -fsSL -o "$TMP/nerd-font.zip" "$NERD_FONT_URL"
echo "$NERD_FONT_SHA256  $TMP/nerd-font.zip" | sha256sum -c -
for f in "${NERD_FONT_FILES[@]}"; do
  unzip -j -o "$TMP/nerd-font.zip" "$f" -d "$NERD_FONT_DIR" >/dev/null
done
rm -f "$TMP/nerd-font.zip"
fc-cache -f >/dev/null 2>&1 || true

log "Installing yoga-ai helper to /usr/bin/yoga-ai and rollback.sh to /usr/bin/rollback.sh"
install -m 0755 "$REPO_ROOT/scripts/ai-helper.sh" /usr/bin/yoga-ai
install -m 0755 "$REPO_ROOT/scripts/rollback.sh" /usr/bin/rollback.sh

log "Ensuring user $USER_NAME is in video and render groups for GPU/container access"
for grp in video render; do
  getent group "$grp" >/dev/null 2>&1 || groupadd "$grp"
done
usermod -aG video,render "$USER_NAME"

log "Configuring UFW firewall (deny incoming, allow outgoing)"
if command -v ufw >/dev/null 2>&1; then
  ufw default deny incoming >/dev/null 2>&1 || true
  ufw default allow outgoing >/dev/null 2>&1 || true
  ufw --force enable >/dev/null 2>&1 || true
  if [ -f /etc/ufw/ufw.conf ]; then
    if grep -q '^ENABLED=' /etc/ufw/ufw.conf; then
      sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf || true
    else
      echo 'ENABLED=yes' >> /etc/ufw/ufw.conf
    fi
  fi
  if [ -e /usr/lib/systemd/system/ufw.service ] || [ -e /etc/systemd/system/ufw.service ]; then
    systemctl enable ufw.service >/dev/null 2>&1 || echo "warning: could not enable ufw.service" >&2
  fi
else
  echo "warning: ufw command not found; firewall not configured" >&2
fi

log "Enabling power profiles / firmware update services"
for unit in power-profiles-daemon.service fwupd.service fwupd-refresh.timer; do
  if [ -e "/usr/lib/systemd/system/$unit" ] || [ -e "/etc/systemd/system/$unit" ]; then
    systemctl enable "$unit" >/dev/null 2>&1 || echo "warning: could not enable $unit" >&2
  fi
done

log "Installing paru (AUR helper, paru-bin) and Google Chrome (AUR google-chrome)"
install -d -o "$USER_NAME" -g "$USER_GROUP" "$USER_HOME/.cache"
AUR_TMP="$USER_HOME/.cache/yoga-arch-aur"
if ! command -v paru >/dev/null 2>&1; then
  rm -rf "$AUR_TMP/paru-bin"
  install -d -o "$USER_NAME" -g "$USER_GROUP" "$AUR_TMP"
  runuser -u "$USER_NAME" -- env HOME="$USER_HOME" \
    git clone --depth 1 https://aur.archlinux.org/paru-bin.git "$AUR_TMP/paru-bin"
  runuser -u "$USER_NAME" -- env HOME="$USER_HOME" \
    bash -c "cd '$AUR_TMP/paru-bin' && makepkg --noconfirm --nodeps"
  pacman -U --noconfirm "$AUR_TMP"/paru-bin/paru-bin-*.pkg.tar.zst
  rm -rf "$AUR_TMP/paru-bin"
fi
if ! pacman -Q google-chrome >/dev/null 2>&1; then
  SUDOERS_TMP=/etc/sudoers.d/99-yoga-postinstall
  cleanup_aur() { rm -f "$SUDOERS_TMP"; }
  trap cleanup_aur EXIT
  mkdir -p /etc/sudoers.d
  printf '%s ALL=(root) NOPASSWD: ALL\n' "$USER_NAME" > "$SUDOERS_TMP"
  chmod 0440 "$SUDOERS_TMP"
  runuser -u "$USER_NAME" -- env HOME="$USER_HOME" \
    paru -S --noconfirm --needed google-chrome < /dev/null
  rm -f "$SUDOERS_TMP"
  trap - EXIT
fi
rm -rf "$AUR_TMP"

log "Compiling GSettings schemas, dconf databases, desktop/icon caches"
glib-compile-schemas /usr/share/glib-2.0/schemas
[ -d /etc/dconf/db/local.d ] && dconf update
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
fi

log "Configuring Snapper (root config) and bootable snapshots"
install -d -m 0755 /etc/snapper/configs
if [ ! -f /etc/snapper/configs/root ]; then
  cp /usr/share/snapper/config-templates/default /etc/snapper/configs/root
  sed -i 's|^SUBVOLUME=.*|SUBVOLUME="/"|' /etc/snapper/configs/root
  sed -i "s|^ALLOW_USERS=.*|ALLOW_USERS=\"$USER_NAME\"|" /etc/snapper/configs/root
  sed -i 's|^ALLOW_GROUPS=.*|ALLOW_GROUPS="wheel"|' /etc/snapper/configs/root
  sed -i 's|^TIMELINE_CREATE=.*|TIMELINE_CREATE="no"|' /etc/snapper/configs/root
  sed -i 's|^TIMELINE_LIMIT_HOURLY=.*|TIMELINE_LIMIT_HOURLY="5"|' /etc/snapper/configs/root
  chmod 0640 /etc/snapper/configs/root
fi
# snap-pac reads enabled configs from /etc/conf.d/snapper
install -d -m 0755 /etc/conf.d
if [ -f /etc/conf.d/snapper ] && grep -qs '^SNAPPER_CONFIGS=' /etc/conf.d/snapper; then
  sed -i 's|^SNAPPER_CONFIGS=.*|SNAPPER_CONFIGS="root"|' /etc/conf.d/snapper
else
  echo 'SNAPPER_CONFIGS="root"' >> /etc/conf.d/snapper
fi
for unit in snapperd.service snapper-cleanup.timer snapper-timeline.timer grub-btrfsd.service grub-btrfs.path; do
  if [ -e "/usr/lib/systemd/system/$unit" ] || [ -e "/etc/systemd/system/$unit" ]; then
    systemctl enable "$unit" >/dev/null 2>&1 || echo "warning: could not enable $unit" >&2
  fi
done

log "Ensuring grub-btrfs-overlayfs initramfs hook"
if [ -f /etc/mkinitcpio.conf ] && ! grep -q 'grub-btrfs-overlayfs' /etc/mkinitcpio.conf; then
  sed -i -E 's/^(HOOKS=\([^)]*)\)/\1 grub-btrfs-overlayfs)/' /etc/mkinitcpio.conf
  mkinitcpio -P >/dev/null 2>&1 || true
fi

log "Refreshing GRUB configuration (snapshot menu entries)"
if [ -f /etc/default/grub ] && command -v grub-mkconfig >/dev/null 2>&1; then
  grub-mkconfig -o /boot/grub/grub.cfg >/dev/null 2>&1 || true
fi

log "Done"
echo "Post-install complete for user $USER_NAME."
echo "Reboot to start GNOME with theming/extensions; Extension Manager installs on first boot via flatpak-preinstall.service."
