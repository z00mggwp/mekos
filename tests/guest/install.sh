#!/bin/sh
# Runs inside the live system, started by tests/install.py: opens the installer and tells the
# serial port how it goes. The test itself presses the keys.
log=/root/.cache/calamares/session.log
sudo chmod 666 /dev/ttyS0
calamares-install-debian > /dev/null 2>&1 &
sleep 25
echo SHOWN > /dev/ttyS0
while true; do
    if sudo grep -q "Installation failed" "$log"; then
        sudo grep -v pwquality "$log" | tail -n 60 > /dev/ttyS0
        echo FAILED > /dev/ttyS0
        exit 1
    fi
    if sudo grep -q 'Starting job "Unmounting' "$log"; then
        sleep 15    # until everything is written
        sync
        echo INSTALLED > /dev/ttyS0
        exit 0
    fi
    sleep 3
done
