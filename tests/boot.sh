#!/bin/sh
# Starts the ISO in QEMU, takes screenshots, and fails if the desktop does not appear. Usage: boot.sh ISO
set -eu
iso=$1
mkdir -p screenshots
monitor=$(mktemp -u)
accel=tcg
[ -w /dev/kvm ] && accel=kvm
qemu-system-x86_64 -accel "$accel" -m 4096 -smp 2 -cdrom "$iso" -boot d -vga virtio -display none \
    -monitor "unix:$monitor,server,nowait" -serial file:screenshots/serial.log &
qemu=$!
trap 'kill $qemu 2> /dev/null || true' EXIT
shot() {
    python3 -c "import socket,sys,time; s=socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.sendall(b'screendump '+sys.argv[2].encode()+b'\n'); time.sleep(2)" "$monitor" "$PWD/screenshots/$1.ppm"
    pnmtopng "screenshots/$1.ppm" > "screenshots/$1.png"
}
sleep 20; shot 1-start
sleep 160; shot 2-desktop
sleep 30; shot 3-later
kill -0 $qemu
# A black or empty screen has few colours; the wallpaper alone has thousands
colours=$(ppmhist -noheader screenshots/3-later.ppm 2> /dev/null | wc -l)
rm -f screenshots/*.ppm
echo "$colours colours on the screen"
[ "$colours" -gt 2000 ] || { echo "The desktop did not appear" >&2; exit 1; }
