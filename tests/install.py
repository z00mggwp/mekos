"""Installs MekOS on an empty virtual disk, without internet, and starts it from there.

Usage: install.py ISO CD-WITH-THE-FILES-OF-tests/guest bios|uefi
"""
import shutil
import subprocess
import sys
import time

from vm import VM

PASSWORD = 'mekostest'    # only for this virtual machine

iso, files, firmware = sys.argv[1:4]
disk = 'disk-%s.qcow2' % firmware
subprocess.run(['qemu-img', 'create', '-q', '-f', 'qcow2', disk, '40G'], check=True)
machine = ['-nic', 'none', '-drive', 'file=%s,if=virtio' % disk]
if firmware == 'uefi':
    shutil.copy('/usr/share/OVMF/OVMF_VARS_4M.fd', 'vars.fd')
    machine += ['-machine', 'q35', '-drive', 'if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd',
                '-drive', 'if=pflash,format=raw,file=vars.fd']
pictures = 'screenshots/' + firmware


def fail(vm, text):
    vm.picture('failed')
    print(vm.output()[-6000:])
    sys.exit('FAIL %s: %s' % (firmware, text))


vm = VM('-boot', 'd', '-cdrom', iso, '-drive', 'file=%s,media=cdrom,readonly=on' % files, *machine,
        serial='install-%s.log' % firmware, pictures=pictures)
try:
    time.sleep(100)
    vm.press('ctrl', 'alt', 't')
    time.sleep(12)
    vm.type('sudo mount /dev/disk/by-label/MEKTEST /mnt; sh /mnt/install.sh\n')
    if not vm.wait_for('SHOWN', 120):
        fail(vm, 'the installer did not start')
    vm.picture('1-welcome')
    for _ in range(3):    # welcome, location, keyboard
        vm.press('alt', 'n')
        time.sleep(5)
    vm.picture('2-disk')
    vm.click(334, 215)    # erase disk
    time.sleep(3)
    vm.press('alt', 'n')
    time.sleep(5)
    vm.type('Test User')
    for _ in range(3):    # login name, computer, password
        vm.press('tab')
    vm.type(PASSWORD)
    vm.press('tab')
    vm.type(PASSWORD)
    time.sleep(2)
    vm.picture('3-user')
    vm.press('alt', 'n')
    time.sleep(5)
    vm.picture('4-summary')
    vm.press('alt', 'i')
    time.sleep(4)
    vm.press('alt', 'i')    # "Install now" in the question
    time.sleep(30)
    vm.picture('5-installing')
    for _ in range(90):
        if 'INSTALLED' in vm.output() or 'FAILED' in vm.output():
            break
        time.sleep(10)
    vm.picture('6-finished')
    if 'INSTALLED' not in vm.output():
        fail(vm, 'the installation did not finish')
    print('ok   %s: installed without internet' % firmware, flush=True)
    time.sleep(5)
finally:
    vm.stop()

vm = VM(*machine, serial='disk-%s.log' % firmware, pictures=pictures)
try:
    time.sleep(75)
    vm.picture('7-login')
    vm.type(PASSWORD + '\n')
    time.sleep(45)
    vm.picture('8-desktop')
    vm.press('ctrl', 'alt', 't')
    time.sleep(12)
    vm.type('echo %s | sudo -S sh -c "(grep ^NAME /etc/os-release; ufw status; which calamares; '
            'ls -d /sys/firmware/efi; id testu; echo CHECKED) > /dev/ttyS0 2>&1"\n' % PASSWORD)
    if not vm.wait_for('CHECKED', 40):
        fail(vm, 'the installed system does not answer')
    time.sleep(1)
    vm.picture('9-installed')
    output = vm.output()
    print(output)
    for what, ok in [
        ('it is MekOS', 'NAME="MekOS"' in output),
        ('the firewall is on', 'Status: active' in output),
        ('the installer has removed itself', '/calamares' not in output),
        ('it started with ' + firmware, ('\n/sys/firmware/efi' in output) == (firmware == 'uefi')),
        ('the user may administer', '(sudo)' in output),
    ]:
        print('%s %s: %s' % ('ok  ' if ok else 'FAIL', firmware, what))
        if not ok:
            sys.exit(1)
finally:
    vm.stop()
