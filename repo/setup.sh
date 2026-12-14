#!/bin/bash
# Ark Linux: turn on the Ark Linux repository on a system installed from version 0.3.8 or earlier,
# so Ark Update and the other Ark Linux tools get their fixes through normal updates from now on.
# Systems installed from later versions have it already. Run it once:
#   sudo bash -c "$(curl -fsSL https://abshar1976.github.io/repo/setup.sh)"
# (build.sh repo writes website/repo/setup.sh from this file.)
set -euo pipefail
repo=${ARK_REPO:-https://abshar1976.github.io/repo}   # ARK_REPO: another address, for testing
key=3A2475197DD868D3A19FC35E38AF3144E684B9CF
blue=$'\e[1;34m' red=$'\e[1;31m' off=$'\e[0m'
say() { printf '%s==>%s %s\n' "$blue" "$off" "$*"; }
die() { printf '%serror:%s %s\n' "$red" "$off" "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "run it with sudo"
. /etc/os-release
[ "${ID:-}" = ark ] || die "this is for Ark Linux, not ${PRETTY_NAME:-this system}"
[ ! -d /run/archiso ] || die "this is the live USB: run it on the installed system"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

say "Adding the Ark Linux signing key"
curl -fsSL "$repo/ark.gpg" -o "$tmp/ark.gpg" || die "could not download the key: check the internet connection"
[ "$(gpg --show-keys --with-colons "$tmp/ark.gpg" 2>/dev/null | awk -F: '/^fpr/ { print $10; exit }')" = "$key" ] ||
    die "the downloaded key is not the Ark Linux key"
pacman-key --add "$tmp/ark.gpg" >/dev/null
pacman-key --lsign-key "$key" >/dev/null

if ! grep -q '^\[ark\]' /etc/pacman.conf; then
    say "Adding the Ark Linux repository to /etc/pacman.conf (the old one is kept as pacman.conf.before-ark)"
    cp /etc/pacman.conf /etc/pacman.conf.before-ark
    # Above the first repository. Until ark-keyring brings the mirror list, a direct address.
    awk -v repo="$repo" '
        /^\[/ && $0 != "[options]" && !done { print "[ark]"; print "Server = " repo "/$arch"; print ""; done = 1 }
        { print }
    ' /etc/pacman.conf > "$tmp/pacman.conf"
    install -m644 "$tmp/pacman.conf" /etc/pacman.conf
fi

# The installer copied these tools in without a package: the packages take the files over.
pkgs=(ark-keyring ark-tools)
if pacman -Q hyprland >/dev/null 2>&1; then pkgs+=(ark-hyprland); fi
if pacman -Q xfce4-session >/dev/null 2>&1; then pkgs+=(ark-xfce); fi
if pacman -Q cinnamon >/dev/null 2>&1; then pkgs+=(ark-cinnamon); fi
if pacman -Q plasma-desktop >/dev/null 2>&1; then pkgs+=(ark-kde); fi
overwrite='/etc/pacman.d/ark-mirrorlist,/etc/profile.d/ark-browser-cinnamon.sh,/etc/profile.d/ark-browser-hyprland.sh,/etc/profile.d/ark-browser-xfce.sh,/etc/profile.d/ark-libadwaita.sh,/etc/profile.d/hyprland-gl-fallback.sh,/etc/profile.d/hyprland-vm.sh,/etc/sddm.conf.d/10-ark-theme.conf,/etc/systemd/system/ark-offline-update.service,/etc/systemd/system/system-update.target.wants/ark-offline-update.service,/etc/xdg/autostart/ark-cinnamon-setup.desktop,/etc/xdg/autostart/ark-compositor.desktop,/etc/xdg/autostart/ark-update-notifier.desktop,/etc/xdg/autostart/distro-xfce-setup.desktop,/etc/xdg/fastfetch/config.jsonc,/etc/xdg/mimeapps.list,/etc/xdg/plasma-workspace/env/ark-browser.sh,/etc/xdg/plasma-workspace/env/ark-workspaces.sh,/usr/local/bin/ark-cinnamon-setup,/usr/local/bin/ark-compositor,/usr/local/bin/ark-diskcheck,/usr/local/bin/ark-offline-update,/usr/local/bin/ark-taskmanager,/usr/local/bin/ark-update,/usr/local/bin/ark-update-launch,/usr/local/bin/ark-update-notifier,/usr/local/bin/distro-xfce-setup,/usr/local/bin/fastfetch,/usr/local/bin/hypr-clipboard,/usr/local/bin/hypr-keybinds,/usr/local/bin/hypr-lock-info,/usr/local/bin/hypr-powermenu,/usr/local/bin/hypr-screenshot,/usr/local/bin/hypr-wallpaper,/usr/share/applications/ark-update.desktop,/usr/share/ark/avatar.png,/usr/share/icons/Papirus-Dark-ArkAmoled/*,/usr/share/icons/Papirus-Dark-ArkCyberpunk/*,/usr/share/icons/Papirus-Dark-ArkDesertNight/*,/usr/share/icons/Papirus-Dark-ArkMochaCoffee/*,/usr/share/icons/Papirus-Dark-ArkMonochrome/*,/usr/share/icons/Papirus-Dark-ArkNord/*,/usr/share/pacman/keyrings/ark.gpg,/usr/share/pacman/keyrings/ark-revoked,/usr/share/pacman/keyrings/ark-trusted,/usr/share/plasma/look-and-feel/org.arklinux.amoled.desktop/*,/usr/share/plasma/look-and-feel/org.arklinux.cyberpunk.desktop/*,/usr/share/plasma/look-and-feel/org.arklinux.desertnight.desktop/*,/usr/share/plasma/look-and-feel/org.arklinux.desktop/*,/usr/share/plasma/look-and-feel/org.arklinux.dock.desktop/*,/usr/share/plasma/look-and-feel/org.arklinux.mochacoffee.desktop/*,/usr/share/plasma/look-and-feel/org.arklinux.monochrome.desktop/*,/usr/share/plasma/look-and-feel/org.arklinux.nord.desktop/*,/usr/share/plasma/look-and-feel/org.arklinux.shirayuki.desktop/*,/usr/share/plasma/plasmoids/org.arklinux.workspaces/*,/usr/share/sddm/themes/ark/*,/usr/share/xfce4/helpers/helium.desktop'
confirm=()
[ -t 0 ] || confirm=(--noconfirm)   # piped into bash: pacman can not ask

say "Installing waiting system updates first"
pacman -Syu "${confirm[@]}"

# Old KDE icon themes had a folder named "network", which KDE showed as the network icon.
find /usr/share/icons/Papirus-Dark-Ark* -name network.svg -type l -delete 2>/dev/null || true
say "Installing ${pkgs[*]}"
pacman -S --needed "${confirm[@]}" --overwrite "$overwrite" "${pkgs[@]}"

# From now on the mirror list from ark-keyring says where the repository is.
if [ -z "${ARK_REPO:-}" ]; then
    sed -i "/^\[ark\]/,/^$/ s|^Server = .*|Include = /etc/pacman.d/ark-mirrorlist|" /etc/pacman.conf
fi

say "Done. Ark Update now gets its fixes through normal updates."
if [[ " ${pkgs[*]} " == *" ark-hyprland "* ]]; then
    say "The new login screen shows from the next restart."
fi
if [[ " ${pkgs[*]} " == *" ark-kde "* ]]; then
    say "Log out and back in for the new desktop switcher and network icon."
fi
