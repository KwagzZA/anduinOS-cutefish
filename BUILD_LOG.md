# Build log

## Upstream docs (read 2026-12-04)

Source: https://github.com/cutefishos/cutefish/blob/main/docs/building.md

Differences from the original build prompt's notes:
- Upstream classes components as required (toolkit, framework, core, compositor, filemanager, icons, wallpapers), recommended (settings, terminal, xdg-desktop-portal-cutefish) and optional (dm, qt-plugins, text-editor, video-player, calendar, calculator, clock, disk-utility, preview, system-monitor, computer-use). We build all of them except `cutefish-dm` and `cutefish-computer-use` (opt-in).
- Upstream's build order includes `cutefish-dm` after `cutefish-core`; we skip it (GDM stays).
- `cutefish-computer-use` is built with Rust/Cargo, not CMake.
- Upstream's uninstall method is `install_manifest.txt`; we replace that with .deb packages.
- Upstream's docs are for Debian 13 only and have no Ubuntu-specific notes; they give pkg-config module names for mapping.

## Base system

- ISO: `AnduinOS-2.0.6-amd64.iso`, 2,402,392,064 bytes
- SHA-256 (published at https://cf.anduinos.com/AnduinOS-2.0.6-amd64.sha256): `14499814d4b45192b03c083df511a001690ff5d3d5c587f283f1516ff83747df`
- No GPG signature is published for the ISO; checksum only.
- Layout: dracut live ISO, single `LiveOS/rootfs.squashfs` (zstd-19, 2.1 GB). No casper, no layers. `.disk/info`: `AnduinOS 2.0.6 resolute - Release amd64 (20261119)`. Kernel 7.0.0-43.
- Live-only packages purged with the installer's own list (`installer_core/live_cleanup.py`: LIVE_ONLY_PACKAGES + VMWARE_GUEST_PACKAGES): anduinos-live-layers, anduinos-rescue-center, discover, laptop-detect, gparted, anduinos-installer-beta, anduinos-live-settings, open-vm-tools-desktop, open-vm-tools, xserver-xorg-video-vmware. `openssh-server` kept (the installer marks it manual). Autoremove also took xserver-xorg-core, zerofree and some gtkmm libraries, as on a real install.
- Images on the VM: `anduish/anduinos:2.0.6` sha256:402fb70a17add7d6906025f90476263cd1583125d598f56829e51316ad59a009, `anduish/anduinos-tools:2.0.6` sha256:9621907983177d6f4cad17656f6b7e556447a01f6f1bd53b9fd4c9a1bc7d35fd
- `/etc/os-release`: `PRETTY_NAME="AnduinOS 2.0.6"`, `UBUNTU_CODENAME=resolute` (Ubuntu 26.04).
- APT sources: archive.ubuntu.com resolute, -updates, -backports, -security (main restricted universe multiverse); packages.anduinos.com/artifacts/anduinos resolute-addon, resolute-webapps (main).
- Work folder on the build machine: `/srv/anduish-cutefish/` (`WORK` in the scripts).

## Phase 0 results (2026-12-04)

Full output: `reports/phase0-checks.md`.

### Versions (candidates in AnduinOS 2.0.6)

| Requirement | Need | Found |
|---|---|---|
| Wayland (libwayland-dev) | ≥ 1.23 | 1.24.0 ✅ |
| wayland-protocols | ≥ 1.39 | 1.47 ✅ |
| PipeWire | ≥ 0.3.65 | 1.6.2 ✅ |
| CMake | ≥ 3.22 | 4.2.3 ✅ |
| GCC with C++20 | C++20 | 15.2 ✅ |
| Clang (Skia) | any | 21.1.6 ✅ |
| libmpv | ≥ 0.35 | 0.41.0 ✅ |
| Qt 6 | 6.x | 6.10.2 ✅ |
| msgfmt (gettext) | any | 0.23.2 ✅ |
| Zig | 0.17.1 from ziglang.org | upstream's pinned release (Ubuntu's `zig` not used) |

### Package-name mapping, Debian 13 → Ubuntu 26.04

No differences. All 71 build dependencies and all 41 runtime dependencies named in upstream's control files resolve by their Debian names on AnduinOS 2.0.6, including the hardcoded runtime libraries `libjxl0.11` and `libmpv2`.

### Effect on the installed system

- Runtime deps, with Recommends, **remove or replace nothing**. Genuinely new on the laptop: appmenu-gtk3-module (+ common, parser), fonts-inter, systemd-coredump, va-driver-all (+ Intel drivers), libjxl-gdk-pixbuf and some PipeWire extras. The rest are normal updates.
- AnduinOS ships `power-profiles-daemon` 0.30, not tuned: no conflict.
- GDM 50; xdg-desktop-portal 1.21 with the -gnome and -gtk backends, only `gnome-portals.conf`; PipeWire 1.6.2 / WirePlumber 0.5.13 shared with GNOME and left unchanged.
- No `/etc/firefox/policies/policies.json` in AnduinOS, so the upstream meta-package's Firefox policy doesn't collide.
- `x-terminal-emulator` → ptyxis (priority 40). Phase 1 must check cutefish-terminal's alternative priority so GNOME's default terminal doesn't change.
- `appmenu-gtk3-module`: Phase 1 must check it doesn't change GTK apps in the GNOME session.
- Build container only: build deps swap `libjack-jackd2-0` for PipeWire's JACK. Not relevant to the laptop.

### Upstream packaging (new finding)

`github.com/cutefishos/packaging` holds the Debian source packaging for every component, plus `debian/build.sh` (dependency order, mk-build-deps, snapshot versions, minisign-checked tarballs). Plan: rebuild those recipes against AnduinOS instead of writing our own. Only the recipes are reused; every binary is built here (hard rule 1 is about binaries and repos).

Upstream's `cutefish-desktop` meta-package must be patched for this laptop:
- Depends on `cutefish-dm` (would replace GDM) → drop.
- Depends on `cutefish-plymouth-theme` (changes AnduinOS's boot splash) → drop.
- Recommends `cutefish-computer-use` (apt installs Recommends by default) → drop.
- Installs `/etc/apt/sources.list.d/cutefish-reef.sources` + key, which adds Cutefish's **Debian 13 trixie-nightly** Reef repo to the system → drop (hard rule 1; Reef stays out). Consequence: the Files app's "install Reef" offer won't work.
- `/etc/firefox/policies/policies.json` (global-menu prefs, as defaults only) → keep; harmless outside Cutefish.
- `/etc/modprobe.d/cutefish-nouveau-atomic.conf` (nouveau `atomic=1`; only affects NVIDIA GPUs on nouveau) → keep; revisit once the laptop's GPU is known.
- `cutefish-webkit` (hours to build) is in packaging, but nothing we ship depends on it → skipped.

### Source integrity

- Components: pinned git SHAs (`sources.lock`).
- Skia, PDFium: pinned git revisions in upstream's fetch scripts. Skia is **compiled from source** in the toolkit build, using Ubuntu's `generate-ninja`.
- PDFium's helper headers are fetched over HTTPS from revision-pinned URLs, with no separate checksum. Noted, not changed.
- libghostty-vt 1.0.1 and Zig 0.17.1: SHA-256 **and** minisign, enforced by upstream's build.sh and fetch-zig.sh.

### Time and memory estimate (build VM: 16 cores, 32 GB)

- Build deps install: ~5 min (372 packages).
- Skia + toolkit: ~40–60 min at `-j8` (several GB per C++ job, so not `-j16`).
- The other 18 components, the meta-package and ghostty-vt: ~45–75 min.
- lintian, collision checks, tests: ~30 min.
- **First full build ≈ 2–3 hours**, peak memory ≈ 12–16 GB. Fits in 32 GB.

## Patches

| Patch | Reason |
|---|---|
| `packaging/0001` cutefish-desktop for AnduinOS | Keep GDM and AnduinOS's boot splash; don't pull in computer-use; don't add the Debian 13 Reef APT repo; drop the nouveau modprobe option (laptop is Intel); drop the Firefox policy file (`/etc/firefox/policies/policies.json` belongs to other archive packages, and it would change Firefox in GNOME too; cost: Firefox doesn't put its menus in Cutefish's global menu bar). |
| `packaging/0002` terminal priority 30 | Upstream registers x-terminal-emulator at 40, tying with AnduinOS's Ptyxis; 30 keeps GNOME's default terminal. |
| `packaging/0003` cutefish-core | x-session-manager 60 → 40 (GNOME stays the default); leave out the user-wide xdg-document-portal stop-timeout drop-in (works around a bug fixed in 1.21.1, which AnduinOS ships, and would also apply to GNOME); remove empty /Applications and /Volumes on purge. |
| `packaging/0004` build.sh `--revision` | Our Debian revision `-0anduin1` on every package. |
| `packaging/0005` lintian errors | Long descriptions for 13 packages and a real short description for settings; ldconfig trigger for qt-plugins' shared libraries; GPL-3 common-licenses pointer in icons' copyright; override `no-code-sections` on libghostty-vt.a (Zig's archive member names; the library links fine). All upstream metadata, worth sending upstream. |
| `qt-plugins/0001` Qt 6.10 | `QWindowSystemInterface::handleThemeChange(QWindow*)` lost its window argument in Qt 6.10 (AnduinOS ships 6.10.2; upstream targets Debian 13's 6.8). The no-argument call reaches every window, which is what upstream's loop did. Written in the form the Cutefish maintainer asked for on cutefishos/qt-plugins#8 (a single call, no version check); that PR was closed without the change, so the fix isn't upstream yet. |
| `cutefish-core/0001` session environment | The session syncs `GSETTINGS_BACKEND=keyfile`, `QT_QPA_PLATFORMTHEME=cutefish` and its desktop names into the user's systemd manager, which outlives the login. GNOME started after a Cutefish logout (same boot) read Cutefish's keyfile and lost AnduinOS's look (seen on the laptop, 2026-12-05). The session now unsets them when it ends. |
| `cutefish-dm/0001` session wrapper | Clears the same variables before any session starts, for a Cutefish session that crashed before its cleanup. |
| `cutefish-compositor/0001` genie minimize | A macOS-style Genie effect for minimize and restore: the window bends into a funnel and pours into its dock slot. `Dock/MinimizeEffect=genie` (default) or `scale` (upstream's straight shrink) in `shell.conf`, applied without a restart. A feature, not AnduinOS-specific: to be offered to Cutefish upstream. |
| `cutefish-compositor/0002` dock window previews | Resting on the dock icon of an app with two or more windows shows a picture and title of each; clicking one brings it forward. The icon's menu gets "Show All Windows", the overview with only that app's windows (macOS's App Exposé). Not AnduinOS-specific: to be offered upstream. |

## Build runs

| Run | Result |
|---|---|
| build-1 (2026-12-04) | toolkit (incl. Skia, ~5 min) and framework OK; qt-plugins failed on the Qt 6.10 API change above. |
| build-2 | Results lost: the build VM was deleted before they were copied off. Results are now copied off as soon as a build ends. |
| build-3 (keep-going) | 1–8 OK (toolkit … filemanager); cutefish-ghostty-vt failed in our patch 0004: `dch` refuses `1.0.1-0anduin1`, which sorts before upstream's `1.0.1-1`, without `--force-bad-version` (now passed, as upstream's snapshot code does); terminal failed as a result. |
| build-4 | All 21 packages built (about 37 min). check-debs: install removes nothing, ldd OK, GNOME's terminal and session defaults unchanged, no Reef source; failed on 17 lintian errors and 2 archive collisions on `/etc/firefox/policies/policies.json` (phoenix, ubuntu-mate-default-settings) → patches 0001 (amended) and 0005. The check script itself stopped in the smoke step (pipefail on a grep with no match); fixed. |
| build-5 | All 21 packages built. check-debs: **all hard checks pass** (lintian 0 errors / 63 warnings, no collisions in 3229 files, removes nothing, ldd OK, GNOME defaults unchanged, purge clean). Open point: `/etc/fonts/conf.d/56-cutefish-sans.conf` makes Inter the system-wide sans-serif, so GNOME apps that ask for generic sans-serif get Inter; drop it in the next build. GUI smoke (`gui-smoke.sh`, DRM path on the VM's bochs-drm with seatd, llvmpipe): desktop plus all 11 apps start, no crash, 12 screenshots in `out/shots/build-5-drm/`. `--no-drm` can't be used for screenshots: in that mode the compositor registers no shell D-Bus services and turns capture off (`captureEnabled = !noDrm`). |
| build-6 | 22 packages: adds `cutefish-dm` (Cutefish's login screen; built, not in the meta-package; `laptop/use-cutefish-login.sh` switches to it). check-debs: all hard checks pass, and installing doesn't change the display manager. |
| build-7 | build-6 plus `cutefish-core/0001` and `cutefish-dm/0001`. check-debs: all hard checks pass (lintian 0 errors / 65 warnings, no collisions in 3264 files). GUI smoke passed (`out/shots/build-7/`). |
| build-8 (2026-12-18) | build-7 plus `cutefish-compositor/0001` (genie minimise) and `0002` (dock window previews, Show All Windows), first build with them. Revision `0anduin2`, so every package is an upgrade over build-7 (checked with `dpkg --compare-versions`: 22 up, none down). check-debs: all hard checks pass (lintian 0 errors / 65 warnings, no collisions in 3264 files). GUI smoke passed (`docs/screenshots/build-8/`). Upgrade test: build-7's release installed in a clean AnduinOS container, then build-8's packages over it: 21 upgraded, nothing removed, nothing broken. |

## ISO (remaster of AnduinOS 2.0.6)

`scripts/make-iso.sh <build-id>` (as root on the build machine) with `scripts/iso-customize.sh` (in a privileged throwaway container, chroot). Boot test: `scripts/iso-boot-test.sh` (QEMU/KVM, OVMF UEFI, std VGA, empty 25 GB disk, a screenshot every 30 s).

What it does:
- Unpacks the official image, installs the 20 tested packages (no `-dev`) with kernel and dracut held, and stops if apt would remove anything or change the kernel. The ISO's own vmlinuz/initrd must keep matching the modules in the image.
- Repacks with AnduinOS's settings (zstd-19, 1 MiB blocks, xattrs, `-no-duplicates`).
- Replaces filesystem.manifest, filesystem.size, .disk/info and the matching md5sum.txt lines, then writes the ISO with xorriso, replaying the original boot records (volume label `AOS_LIVE` kept), and embeds a fresh checksum (`implantisomd5`; `checkisomd5` PASS). The initrd's `anduinos-media-check` verifies md5sum.txt at boot.
- Cutefish is the default session. GDM 49 has no default-session setting (the `DefaultSession=` tried in iso-1 was ignored, and iso-1 booted into GNOME): it uses the user's AccountsService `Session=` and falls back to GNOME. `anduish-default-session.service` runs after `anduinos-live-session.service` and before the display manager, and gives every login user without a saved session `Session=cutefish-wayland`. A user who picks GNOME keeps it.
- AnduinOS's live installer autostart is `OnlyShowIn=GNOME`; `/etc/xdg/autostart/anduish-installer-live-shortcut.desktop` runs the same script under Cutefish.
- From iso-3: cutefish-dm is the login screen (lists every session, GNOME included; GDM stays installed). AnduinOS turns on automatic login by writing GDM's `[daemon]` section (the live session always, the installer when chosen), so `anduish-dm-autologin.service` copies that into `/etc/cutefish-dm.conf` at each boot (a config without its marker line is left alone). The installer unsquashes the image, so the live session's runtime config never reaches the installed system.
- From iso-3: `/etc/skel/.config/cutefish/compositor.conf` sets `shortcutConvention=pc`, so the Windows key opens the app list for new accounts (Cutefish's own default is the Mac-style "Command", where Super alone does nothing). The setting is per user only; there is no system-wide default.
- Login-screen test: `BOOT_KEYS` in iso-boot-test.sh types `systemd.mask=anduish-dm-autologin` at the GRUB menu, so the boot stops at the login screen.
- Squashfs can't store POSIX ACLs (mksquashfs: "Unrecognised xattr prefix system.posix_acl_*"). cutefish-core's postinst sets one on /Applications, so `/etc/tmpfiles.d/anduish-applications-acl.conf` restores it at boot.

| Run | Result |
|---|---|
| iso-1 | Built and the checksum passes, but it boots into GNOME (the ignored DefaultSession). Not kept: the rebuild replaced it on the VM. |
| iso-2 | `anduish-2.0.6-cutefish-20261204200056-amd64.iso`, 2471297024 bytes, sha256 `0ffad2408241de4ee3b0583413aa6e1025ce6058e2f3a4566f0157a0f1d67379`. UEFI boot, media check, autologin into Cutefish, installer opens; steady for 7 min (`out/shots/iso-2/`). Not yet tested: a full install to disk and booting the installed system. |
| iso-3 | `anduish-2.0.6-cutefish-20261205055710-amd64.iso` (build-6), 2471428096 bytes, sha256 `644cb86e8b349cff0cfd9c436bccf206db0173b18f6f9a09261818dc6a186d3d`. Automatic login into Cutefish through cutefish-dm, installer opens, Windows key opens the app list; login screen shown with autologin masked (`out/shots/iso-3*`). Has the GNOME-look bug fixed in build-7. |
| iso-4 | `anduish-2.0.6-cutefish-20261205072825-amd64.iso` (build-7), 2471428096 bytes, sha256 `d3b92ebb9334d3aecaa73c10db80c3b7878df736ab8fca87b10d25c5749c413a`. Same results as iso-3 (`out/shots/iso-4*`). The GNOME-after-Cutefish fix is not covered by the VM tests. |
| iso-5 (2026-12-18) | `anduish-2.0.6-cutefish-20261218095044-amd64.iso` (build-8), 2471493632 bytes, sha256 `c1dedfefbae2d0dca0b64bb409307f708e82b763b5691e206db549c73a437c1b`. Adds the autologin fix (`1efbdaa`): automatic login uses the account's saved desktop, so an account that picked GNOME gets GNOME. ISO test 15/15 (`20261218-113202`): media check, live autologin into Cutefish, compositor up, Windows key opens the app list, login-screen boot with nobody logged in, nothing crashed. Not covered by the VM test: a full install to disk. |

## Test suite (`tests/`, 2026-12-05)

`tests/run.sh [--debs DIR] [--iso FILE]`: lint, unit, packages, GUI and ISO tests with PASS/FAIL output. Needs only Linux and Docker, plus KVM for the ISO test and a free DRM device for the GUI test (see `tests/README.md`). The files the ISO adds moved from heredocs in `iso-customize.sh` to `iso/overlay/`, so the unit tests use the same files. They are byte-identical to iso-4's.

The ISO test types `console=ttyS0 systemd.journald.forward_to_console=1` at the GRUB menu, so the system log reaches the serial port, and checks it. A baseline boot of the stock AnduinOS 2.0.6 ISO fails the same six sssd sockets as anduish, so those are listed in `tests/iso/known-failures.txt`.

| Run | Result |
|---|---|
| 20261205-094542 | build-7 + iso-4: lint 25/25, unit 21/21, packages and GUI pass; ISO 13/15. The 2 failures were the test's crash pattern matching systemd's normal "Listening on systemd-coredump.socket" line (fixed). |
| 20261205-100706 | iso-4 again with the fixed pattern: lint 25/25, ISO 15/15. |
| 20261205-release | First run of the release test, build-7: 22/22, but the run showed that the fingerprint printed blank (the test's keyring setting reached `install.sh`) and the download was named after the mount point. Both fixed, each with a new check. |
| 20261205-release-2 | build-7: lint 27/27, unit 21/21, release 24/24. |
| 20261218-103250 | build-8: package, release and GUI tests failed before reaching our packages. AnduinOS's new `anduinos-boot-tools` and `anduinos-btrfs-snapshots-manager` run grub-probe, which fails in a container. Test containers now hold those two back (`fed6b00`). |
| 20261218-110358 | build-8 with that fix: lint 27/27, unit 26/26 (5 new autologin cases), packages pass, release 24/24, GUI pass. |

Evidence is in `out/test-results/`, along with the stock-ISO baseline boot.

## Release download (`scripts/make-release.sh`, 2026-12-05)

`laptop/` became `install/`. A build is released as one `anduish-cutefish-<build>-amd64.tar.gz` holding the packages (not `cutefish-ghostty-vt-dev`), `install.sh`, `uninstall.sh`, the two login-screen scripts, `INSTALL.md`, `LICENSE` and `SHA256SUMS`. With `--sign <key>` it adds `SHA256SUMS.asc` and the public key `anduish.gpg`. `install.sh` checks the signature in a throwaway GPG home and prints the fingerprint. It also asks whether the Windows key should open the app list. Yes adds `shortcutConvention=pc` for every login account that hasn't chosen (written as that user), and an `/etc/skel` file for later accounts; `uninstall.sh` removes the skel file while it's unchanged.

Release key: ed25519 `4365 904A 0DA6 F75A 4F3E  C4D1 C7D3 1958 15E1 325B` (2026-12-05, no expiry), public part in `keys/anduish.gpg`. The release download is also signed on its own (`.tar.gz.asc`), so it can be checked before unpacking.

| Release | Contents | Download SHA-256 |
|---|---|---|
| build-7 (pre-release) | build-7 packages (21, without -dev), install scripts at the commit tagged `build-7`, signed | `8cf3f7ab8300cb39e5ec835e4d6211cb63100d6f10590cbeee00a79fe9e71211` |
| build-8 (update) | build-8 packages (21, without -dev), install scripts and guide (with the new Updating section) at `21dd312`, signed; download also signed on its own | `2bd6e194fda7b764e37a8243a941e4ddc41906dfdb8ef26c9b393d02356c5d4e` |
