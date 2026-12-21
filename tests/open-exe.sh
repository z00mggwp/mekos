#!/bin/sh
# Tests mekos-open-exe with stand-ins for wine and kdialog. Needs no Wine and no desktop.
# The stand-ins below are written with single quotes on purpose: their variables are read when they run.
# shellcheck disable=SC2016
set -eu
script=$(realpath "$(dirname "$0")/../config/includes.chroot/usr/bin/mekos-open-exe")
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
mkdir -p "$dir/bin" "$dir/my files"
log="$dir/log"
for tool in wine wineboot wineserver; do
    printf '#!/bin/sh\necho "%s $*" >> "%s"\n[ "%s" = wineboot ] && mkdir -p "$WINEPREFIX/drive_c" && : > "$WINEPREFIX/system.reg"\n[ "%s" != wine ] || exit "${WINE_CODE:-0}"\nexit 0\n' "$tool" "$log" "$tool" "$tool" > "$dir/bin/$tool"
done
printf '#!/bin/sh\nshift\necho "Z:$1"\n' > "$dir/bin/winepath"
printf '#!/bin/sh\necho "kdialog $*" >> "%s"\ncase "$*" in *--warningyesno*|*--warningcontinuecancel*) exit "${ANSWER:-0}";; esac\n' "$log" > "$dir/bin/kdialog"
chmod +x "$dir"/bin/*
export PATH="$dir/bin:$PATH" HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config"
exe="$dir/my files/Setup \$(touch hacked) 1.exe"
echo one > "$exe"
fail() { echo "FAILED: $1"; cat "$log"; exit 1; }
has() { grep -qF -- "$1" "$log" || fail "expected: $1"; }
hasnot() { ! grep -qF -- "$1" "$log" || fail "not expected: $1"; }

: > "$log"; ANSWER=1 sh "$script" "$exe"; has '--warningyesno'; hasnot 'wine start'                      # Cancel
: > "$log"; sh "$script" "$exe"; has 'wineboot --init'; has "wine start /wait /unix $exe"                 # first time
: > "$log"; sh "$script" "$exe"; hasnot '--warningyesno'; hasnot 'wineboot'; has 'wine start'             # known file
echo two > "$exe"
: > "$log"; sh "$script" "$exe"; has '--warningyesno'                                                     # changed file
echo m > "$dir/my files/App.MSI"
: > "$log"; sh "$script" "$dir/my files/App.MSI"; has 'wine msiexec /i Z:'                                # installer
: > "$log"; WINE_CODE=5 sh "$script" "$exe" && fail 'the error code is lost'; has 'ended with an error (5)'
: > "$log"; sh "$script" "$dir/none.exe" 2> /dev/null && fail 'missing file'; has 'does not exist'

# Deleting: only a folder made by Wine, only after asking, and never the home folder or what links point to
mkdir -p "$HOME/drive_c"; : > "$HOME/system.reg"; echo keep > "$HOME/letter.txt"
: > "$log"; MEKOS_WINDOWS="$HOME" sh "$script" --reset 2> /dev/null && fail 'deleting home was allowed'
: > "$log"; MEKOS_WINDOWS="$dir" sh "$script" --reset 2> /dev/null && fail 'deleting a parent of home was allowed'
mkdir -p "$dir/photos"; echo keep > "$dir/photos/a.jpg"
: > "$log"; MEKOS_WINDOWS="$dir/photos" sh "$script" --reset 2> /dev/null && fail 'deleting an unknown folder was allowed'
windows="$dir/data/mekos/windows"
ln -s "$dir/photos" "$windows/drive_c/Pictures" 2> /dev/null || true
: > "$log"; ANSWER=1 sh "$script" --reset; [ -d "$windows" ] || fail 'deleted without permission'
: > "$log"; sh "$script" --reset; [ ! -d "$windows" ] || fail 'not deleted'
[ -f "$HOME/letter.txt" ] && [ -f "$dir/photos/a.jpg" ] || fail 'personal files were deleted'
[ -z "$(find "$dir" -name hacked)" ] || fail 'a file name was run as a command'
echo "open-exe: all tests passed"
