#!/bin/sh
# Runs inside the live system, started by tests/use.py from a second CD.
# shellcheck disable=SC1091,SC2016
# Lines on the serial port: "ok ...", "FAIL ...", "SHOT name" (the test takes a picture), "END".
here=$(dirname "$0")
sudo chmod 666 /dev/ttyS0
say() { printf '%s\r\n' "$*" > /dev/ttyS0; }
check() { what=$1; shift; if "$@" > /tmp/check 2>&1; then say "ok   $what"; else say "FAIL $what"; sed 's/^/     /;s/$/\r/' /tmp/check | tail -n 15 > /dev/ttyS0; fi; }
shot() { say "SHOT $1"; sleep 6; }
window() { for _ in $(seq 60); do pgrep -f "$1" > /dev/null && return 0; sleep 1; done; return 1; }

say "START $(. /etc/os-release; echo "$PRETTY_NAME"), session $XDG_SESSION_TYPE $XDG_CURRENT_DESKTOP, language $LANG"
check "the firewall is on" sh -c 'sudo ufw status | tee /dev/stderr | grep -q "Status: active"'
check "nothing listens to the network" sh -c '! sudo ss -Hltnup | grep -vE "127\.|\[::1\]|%lo|:(68|546|5353) " | tee /dev/stderr | grep .'
check "no service has failed" sh -c 'systemctl --failed --plain --no-legend | tee /dev/stderr | (! grep -q .)'
check "no program has crashed" sh -c 'journalctl -b -q --no-pager -g "segfault|dumped core" | tee /dev/stderr | (! grep -q .)'
check "the files in the list of the dock exist" sh -c 'for f in org.kde.dolphin firefox-esr org.kde.discover org.kde.kate org.kde.konsole systemsettings; do ls /usr/share/applications/$f.desktop || exit 1; done'

for bits in 64 32; do
    cp "$here/hello$bits.exe" "$HOME/hello$bits.exe"
done
check "exe files belong to MekOS" sh -c 'test "$(xdg-mime query default "$(xdg-mime query filetype "$HOME/hello64.exe")")" = mekos-open-exe.desktop || { xdg-mime query filetype "$HOME/hello64.exe"; false; }'

# The question before the first start
kioclient exec "$HOME/hello64.exe" > /tmp/open 2>&1 &
check "it asks before a new program runs" window "kdialog.*hello64.exe"
sleep 3; shot question
pkill kdialog
sleep 2
check "nothing ran without a yes" test ! -e "$HOME/.local/share/mekos/windows/drive_c/hello64.txt"

mkdir -p "$HOME/.config/mekos"
for bits in 64 32; do
    sha256sum "$HOME/hello$bits.exe" | cut -d ' ' -f 1 >> "$HOME/.config/mekos/trusted-programs"
    kioclient exec "$HOME/hello$bits.exe" > /tmp/open 2>&1 &
    file="$HOME/.local/share/mekos/windows/drive_c/hello$bits.txt"
    for _ in $(seq 240); do [ -e "$file" ] && break; sleep 1; done
    check "a $bits-bit Windows program runs" test -e "$file"
    sleep 4; shot "windows-$bits"
    WINEPREFIX="$HOME/.local/share/mekos/windows" wineserver -k
    sleep 2
done
check "the system has its own name" grep -qx 'NAME="MekOS"' /etc/os-release
check "there is an entry for the installer" grep -qx 'Name=Install MekOS' /usr/share/applications/calamares-install-debian.desktop
say "SHORTCUT"
check "Meta+Space opens the search" window krunner
sleep 2; shot search
say "     $(free -m | sed -n 2p)"
say "     $(dpkg-query -Wf '${Installed-Size} ${Package}\n' | sort -rn | head -n 30 | tr '\n' ',')"
say "END"
