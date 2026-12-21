#!/bin/sh
# Starts the ISO in QEMU, takes screenshots, and fails if the desktop does not appear. Usage: boot.sh ISO
set -eu
iso=$1
here=$(dirname "$0")
mkdir -p screenshots
monitor=$(mktemp -u)
accel=tcg
[ -w /dev/kvm ] && accel=kvm
echo "using $accel"
qemu-system-x86_64 -accel "$accel" -cpu max -m 6144 -smp 4 -cdrom "$iso" -boot d -vga virtio -display none \
    -monitor "unix:$monitor,server,nowait" &
qemu=$!
trap 'kill $qemu 2> /dev/null || true' EXIT
shot() {
    python3 -c "import socket,sys,time; s=socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.sendall(b'screendump '+sys.argv[2].encode()+b'\n'); time.sleep(3)" "$monitor" "$PWD/screenshots/$1.ppm"
    pnmtopng "screenshots/$1.ppm" > "screenshots/$1.png"
}
sleep 4; shot 00-menu
result=1
for i in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16; do
    sleep 27
    kill -0 $qemu
    shot "$i"
    if python3 "$here/desktop.py" screenshots/00-menu.ppm "screenshots/$i.ppm" > screenshots/result.txt; then
        result=0
        sleep 25; shot 99-desktop    # everything has loaded now
        break
    fi
done
cat screenshots/result.txt
rm -f screenshots/*.ppm
[ $result = 0 ] || echo "The desktop did not appear" >&2
exit $result
