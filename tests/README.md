# Tests

These tests check that the Cutefish packages and the anduish ISO are safe to put on an AnduinOS machine. They check two things: that installing Cutefish never takes anything away from AnduinOS, and that the desktop and its login screen actually start.

Every test runs in throwaway containers or a throwaway virtual machine. Nothing is installed on the machine that runs them.

## Quick start

```sh
tests/run.sh                                  # lint + unit tests (Docker only)
tests/run.sh --debs out/<build-id>            # + package checks
GUI_DRM_DEVICE=/dev/dri/card0 \
  tests/run.sh --debs out/<build-id> --iso anduish-….iso   # everything
```

The exit status is 0 only if every test that ran passed. Evidence (reports, logs and screenshots) goes to `tests/results/<time>/`.

## What each test checks

| Test | Checks | Needs | Time |
|---|---|---|---|
| `lint.sh` | shellcheck on every shell script, including the ones the ISO installs | Docker | < 1 min |
| `unit.sh` | The two boot-time scripts the ISO adds (`iso/overlay/usr/libexec/`), case by case: which users get Cutefish as their default session; how GDM's automatic-login setting is copied to Cutefish's login screen | Docker | < 1 min |
| `packages.sh <debs>` | Installs the packages on a copy of a real AnduinOS system. Fails on any of: a lintian error; a file that collides with any AnduinOS/Ubuntu package (installed or in the archive); apt removing or replacing anything; a missing library; GNOME's terminal, session manager or display manager changing; an extra APT source; files left behind or packages lost after a purge | Docker, tools image | ~5 min |
| `release.sh <debs>` | The download users get (`scripts/make-release.sh`, signed with a throwaway key), used as a user would on a fresh AnduinOS system. `install.sh` must refuse a damaged copy and a copy whose checksums were changed without the signature, then install as an administrator with sudo, remove nothing, leave out the development package, and set up the Windows key for existing and new accounts (but not for accounts that chose Mac-style keys, nor service accounts). Running it twice changes nothing more. `uninstall.sh` must remove every Cutefish package and our file in `/etc/skel` and lose no other package | Docker, tools image | ~10 min |
| `gui.sh <debs>` | Starts the Cutefish compositor and shell on a DRM device, opens every Cutefish app, takes a screenshot of each, and checks nothing crashed | Docker, tools image, a free DRM device | ~5 min |
| `iso.sh <iso>` | Boots the ISO twice in QEMU, with the system log on the serial port. **Live boot:** media check passes; our boot services run; Cutefish's login screen logs the live user in to Cutefish; nothing crashes; no systemd unit fails that doesn't also fail on stock AnduinOS; the Windows key opens the app list. **Login-screen boot** (automatic login masked): the login screen comes up and nobody is logged in. | Docker, tools image, `/dev/kvm`, 8 GB memory | ~10 min |

## Requirements

- **Linux with Docker.** The user running the tests must be able to run `docker`.
- **The tools image** `anduish/anduinos-tools:<version>`, for the package, GUI and ISO tests. `scripts/make-base-image.sh` builds it from the official AnduinOS ISO (it downloads the ISO and checks its checksum). It is a container image of an installed AnduinOS system, so packages are tested against exactly what AnduinOS ships. The version comes from `sources.lock`.
- **For `gui.sh`: a DRM device nothing else is using.** Set `GUI_DRM_DEVICE` to it. A virtual machine's virtual GPU works (bochs-drm, virtio-gpu), and so does the kernel's virtual KMS driver (`sudo modprobe vkms`). **Never use the GPU your own desktop is running on.** Without `GUI_DRM_DEVICE` the GUI test is skipped.
- **For `iso.sh`: KVM** (`/dev/kvm`). Without it the ISO test is skipped.
- Network access: the containers install their test tools with apt.

## Known failures on stock AnduinOS

`tests/iso/known-failures.txt` lists the systemd units that also fail when the official AnduinOS ISO boots in the same virtual machine, so they aren't counted against anduish. To check that list against a new AnduinOS release, add the stock ISO:

```sh
tests/iso.sh anduish-….iso AnduinOS-<version>-amd64.iso
```

It boots the stock ISO first and prints the units that failed there.

## What the tests don't cover

These need real hardware and are checked by hand (`install/INSTALL.md`):

- a real GPU, touchpad and keyboard;
- Wi-Fi, Bluetooth, sound and brightness keys;
- suspend and resume;
- installing to disk and booting the installed system;
- switching from a Cutefish session to GNOME without a restart.
