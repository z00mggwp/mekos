# MekOS

A Linux system for people who like a calm desktop: the menus of the open app at the top, a dock at the bottom, search with one shortcut. It also opens Windows programs with a double click.

> **Status: first draft, not released.** The ISO has not been built or started yet. Until it has been tested, use it only in a virtual machine. **Do not install it on a computer with files you need:** installing can erase the whole disk.

![The wallpaper of MekOS: Mount Nemrut at sunrise](artwork/wallpaper.svg)

## What it is made of

- **Debian 13** underneath, with its security updates and tens of thousands of packages
- **KDE Plasma 6** set up as one desktop: menu bar, floating dock, window buttons on the left, light and dark look
- **Windows programs:** `.exe` and `.msi` files open with [Wine](https://www.winehq.org/). MekOS asks before a new program runs
- Firefox, files, photos, PDF, video, backups (Timeshift), and more apps from Flathub in the software center

| Shortcut | |
| --- | --- |
| `Meta`+`Space` | Search and open anything |
| `Meta`+`Tab` | Switch between windows |
| `Meta`+`Up` | See all windows |
| `Meta`+`Q`, `Meta`+`M` | Close, minimize |
| `Meta`+`Shift`+`3`, `4` | Screenshot of the screen, of a part |

## About Windows programs

Many programs work, but not all. Most online games with anti-cheat, drivers, and apps such as Adobe Creative Cloud usually do not. Windows malware can run too and can reach your files, so only open what you trust. `mekos-open-exe --reset` deletes all Windows programs.

## Build it

You need Debian 13, or Docker:

```sh
docker run --rm --privileged -v "$PWD:/mekos" -w /mekos debian:trixie sh -c \
  'apt-get update && apt-get install -y live-build apt-utils ca-certificates && ./build.sh'
```

`python3 tests/check.py` checks the files and `sh tests/open-exe.sh` tests the Windows program opener. GitHub Actions also builds the ISO and starts it in a virtual machine.

## Not affiliated

MekOS is an independent project. It is not made by or connected with Apple, Microsoft, Debian or KDE, and contains no artwork or code from Apple or Microsoft. Code: MIT. Artwork: CC0.
