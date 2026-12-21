"""Starts the ISO and uses it: opens a terminal, runs tests/guest/guest.sh, opens Windows programs.

Usage: use.py ISO CD-WITH-THE-FILES-OF-tests/guest
"""
import re
import subprocess
import sys
import time

from vm import VM

iso, files = sys.argv[1:3]
subprocess.run(['qemu-img', 'create', '-q', '-f', 'qcow2', 'disk.qcow2', '40G'], check=True)
vm = VM('-boot', 'd', '-cdrom', iso, '-drive', 'file=%s,media=cdrom,readonly=on' % files,
        '-drive', 'file=disk.qcow2,if=virtio')
failed = False
try:
    time.sleep(4)
    menu = vm.picture('00-menu')
    for _ in range(20):
        time.sleep(15)
        now = vm.picture('01-desktop')
        look = subprocess.run([sys.executable, __file__.replace('use.py', 'desktop.py'), menu, now], capture_output=True, text=True)
        if look.returncode == 0:
            break
    print(look.stdout, flush=True)
    if look.returncode:
        sys.exit('The desktop did not appear')
    time.sleep(20)
    vm.picture('02-desktop')
    vm.press('ctrl', 'alt', 't')
    time.sleep(10)
    vm.picture('03-terminal')
    vm.type('sudo mount /dev/disk/by-label/MEKTEST /mnt; sh /mnt/guest.sh\n')
    if not vm.wait_for('START', 40):
        vm.picture('04-no-start')
        sys.exit('The commands did not run')
    taken = set()
    end = time.time() + 900
    while time.time() < end and 'END' not in vm.output():
        if 'SHORTCUT' in vm.output() and 'SHORTCUT' not in taken:
            taken.add('SHORTCUT')
            time.sleep(1)
            vm.press('meta_l', 'spc')
        for name in re.findall(r'SHOT (\S+)', vm.output()):
            if name not in taken:
                taken.add(name)
                time.sleep(1)
                vm.picture('10-' + name)
        time.sleep(1)
    output = vm.output()
    print(output, flush=True)
    failed = 'FAIL' in output or 'END' not in output
finally:
    vm.stop()
sys.exit(1 if failed else 0)
