#!/bin/sh
# Builds the ISO. Run as root on Debian 13 with the package "live-build" installed.
set -e
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Run this as root" >&2; exit 1; }
chmod +x auto/* config/hooks/normal/*.chroot config/includes.chroot/usr/bin/* config/includes.chroot/usr/lib/live/config/*
# The wallpaper is kept in artwork/ and copied, so that there is only one source
cp artwork/wallpaper.svg config/includes.chroot/usr/share/mekos/wallpaper.svg
# The menu that appears first. The rest comes from live-build.
defaults=/usr/share/live/build/bootloaders/grub-pc/config.cfg
[ -f "$defaults" ] || { echo "live-build has moved $defaults" >&2; exit 1; }
rm -rf config/bootloaders
mkdir -p config/bootloaders/grub-pc
# Without a timeout, the computer waits in the menu forever. The default menu also beeps.
{ grep -v '^play ' "$defaults"; printf '\nset timeout=5\n'; } > config/bootloaders/grub-pc/config.cfg
cp artwork/boot-menu.svg config/bootloaders/splash.svg
# The picture already has a title
mkdir -p config/bootloaders/grub-pc/live-theme
sed 's/^title-text:.*/title-text: ""/' /usr/share/live/build/bootloaders/grub-pc/live-theme/theme.txt > config/bootloaders/grub-pc/live-theme/theme.txt
lb clean
lb config
lb build
