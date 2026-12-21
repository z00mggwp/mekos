#!/bin/sh
# Builds the ISO. Run as root on Debian 13 with the package "live-build" installed.
set -e
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Run this as root" >&2; exit 1; }
chmod +x auto/* config/hooks/normal/*.chroot config/includes.chroot/usr/bin/*
# The wallpaper is kept in artwork/ and copied, so that there is only one source
cp artwork/wallpaper.svg config/includes.chroot/usr/share/mekos/wallpaper.svg
# The menu that appears first. Our copy of the menu from live-build, so that new versions of it are used.
menu=config/bootloaders/grub-pc
rm -rf config/bootloaders
mkdir -p config/bootloaders
cp -r /usr/share/live/build/bootloaders/grub-pc "$menu"
[ -f "$menu/config.cfg" ] || { echo "live-build has no grub-pc/config.cfg any more" >&2; exit 1; }
# Without a timeout, the computer waits in the menu forever
printf '\nset default=0\nset timeout=5\n' >> "$menu/config.cfg"
rm -f "$menu"/splash.*
cp artwork/boot-menu.svg "$menu/splash.svg.in"
lb clean
lb config
lb build
