"""A virtual machine that a test can look at and use: screen, keyboard, mouse and serial port."""
import json
import os
import socket
import subprocess
import tempfile
import time

KEYS = {' ': 'spc', '-': 'minus', '=': 'equal', '/': 'slash', '.': 'dot', ',': 'comma', ';': 'semicolon',
        "'": 'apostrophe', '\n': 'ret', '\\': 'backslash', '`': 'grave_accent', '[': 'bracket_left', ']': 'bracket_right'}
SHIFTED = dict(zip('!@#$%^&*()_+{}|:"<>?~', "1234567890-=[]\\;',./`"))


class VM:
    def __init__(self, *arguments, serial='serial.log', pictures='screenshots'):
        os.makedirs(pictures, exist_ok=True)
        self.pictures, self.serial = pictures, serial
        open(serial, 'w').close()
        path = os.path.join(tempfile.mkdtemp(), 'qmp')
        accel = 'kvm' if os.access('/dev/kvm', os.W_OK) else 'tcg'
        print('using', accel, flush=True)
        self.process = subprocess.Popen([
            'qemu-system-x86_64', '-accel', accel, '-cpu', 'max', '-m', '6144', '-smp', '4', '-vga', 'virtio',
            '-display', 'none', '-device', 'qemu-xhci', '-device', 'usb-tablet',
            '-serial', 'file:' + serial, '-qmp', 'unix:%s,server=on,wait=off' % path, *arguments])
        for _ in range(50):
            try:
                self.socket = socket.socket(socket.AF_UNIX)
                self.socket.connect(path)
                break
            except OSError:
                time.sleep(0.2)
        self.lines = self.socket.makefile('r')
        self.lines.readline()
        self.command('qmp_capabilities')

    def command(self, name, **arguments):
        self.socket.sendall((json.dumps({'execute': name, 'arguments': arguments}) + '\n').encode())
        while True:
            answer = json.loads(self.lines.readline())
            if 'error' in answer:
                raise RuntimeError('%s: %s' % (name, answer['error']))
            if 'return' in answer:
                return answer['return']

    def picture(self, name):
        """Takes a screenshot and returns the path of the .ppm file"""
        path = os.path.abspath(os.path.join(self.pictures, name))
        self.command('screendump', filename=path + '.ppm')
        with open(path + '.png', 'wb') as png:
            subprocess.run(['pnmtopng', '-quiet', path + '.ppm'], stdout=png, check=True)
        return path + '.ppm'

    def press(self, *keys):
        # Shorter than the time after which a key repeats, with a pause before the next key
        self.command('send-key', keys=[{'type': 'qcode', 'data': key} for key in keys], **{'hold-time': 40})
        time.sleep(0.15)

    def type(self, text):
        for char in text:
            shift = char.isupper() or char in SHIFTED
            char = SHIFTED.get(char, char).lower()
            key = KEYS.get(char, char)
            self.press(*(['shift', key] if shift else [key]))

    def click(self, x, y, width=1280, height=800, times=1):
        """Clicks on a place of the screen"""
        self.command('input-send-event', events=[
            {'type': 'abs', 'data': {'axis': 'x', 'value': int(x * 32767 / width)}},
            {'type': 'abs', 'data': {'axis': 'y', 'value': int(y * 32767 / height)}}])
        time.sleep(0.3)
        for _ in range(times):
            for down in (True, False):
                self.command('input-send-event', events=[{'type': 'btn', 'data': {'down': down, 'button': 'left'}}])
                time.sleep(0.05)
        time.sleep(0.5)

    def output(self):
        with open(self.serial, encoding='utf-8', errors='replace') as file:
            return file.read()

    def wait_for(self, text, seconds):
        """Waits until the guest has written a line with this text to the serial port"""
        end = time.time() + seconds
        while time.time() < end:
            if text in self.output():
                return True
            if self.process.poll() is not None:
                raise RuntimeError('the virtual machine has ended')
            time.sleep(1)
        return False

    def stop(self):
        self.process.kill()
        self.process.wait()
